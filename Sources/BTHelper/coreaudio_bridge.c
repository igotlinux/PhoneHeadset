// coreaudio_bridge.c — Full-duplex macOS AudioUnit (VoiceProcessingIO with built-in AEC)
// Automatically uses the Mac's default speaker/mic OR wired headphones when plugged in.

#include "coreaudio_bridge.h"

#include <AudioToolbox/AudioToolbox.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define RING_CAP 32768 // ~2 seconds at 16 kHz

typedef struct {
    int16_t buf[RING_CAP];
    uint32_t r;
    uint32_t w;
    uint32_t count;
    pthread_mutex_t lock;
} pcm_ring_t;

static void ring_init(pcm_ring_t *q) {
    q->r = q->w = q->count = 0;
    pthread_mutex_init(&q->lock, NULL);
}

static void ring_reset(pcm_ring_t *q) {
    pthread_mutex_lock(&q->lock);
    q->r = q->w = q->count = 0;
    pthread_mutex_unlock(&q->lock);
}

static void ring_push(pcm_ring_t *q, const int16_t *src, int n, uint32_t max_keep) {
    pthread_mutex_lock(&q->lock);
    for (int i = 0; i < n; i++) {
        q->buf[q->w] = src[i];
        q->w = (q->w + 1) % RING_CAP;
        if (q->count == RING_CAP) {
            q->r = (q->r + 1) % RING_CAP;
        } else {
            q->count++;
        }
    }
    // Keep latency tight
    if (q->count > max_keep) {
        uint32_t drop = q->count - max_keep;
        q->r = (q->r + drop) % RING_CAP;
        q->count -= drop;
    }
    pthread_mutex_unlock(&q->lock);
}

static int ring_pop(pcm_ring_t *q, int16_t *dst, int n) {
    pthread_mutex_lock(&q->lock);
    int got = 0;
    for (int i = 0; i < n; i++) {
        if (q->count > 0) {
            dst[i] = q->buf[q->r];
            q->r = (q->r + 1) % RING_CAP;
            q->count--;
            got++;
        } else {
            dst[i] = 0;
        }
    }
    pthread_mutex_unlock(&q->lock);
    return got;
}

static AudioUnit vpio_unit = NULL;
static int running = 0;
static int current_rate = 16000;
static pcm_ring_t spk_ring; // phone -> Mac speaker
static pcm_ring_t mic_ring; // Mac mic -> phone
static int rings_inited = 0;
static int16_t mic_scratch[4096];
static volatile uint32_t stat_mic_cbs = 0;
static volatile uint32_t stat_spk_cbs = 0;
static volatile int32_t stat_mic_peak = 0;

// Render callback: Mac speaker pulls audio from spk_ring
static OSStatus speaker_render_cb(void *inRefCon,
                                  AudioUnitRenderActionFlags *ioActionFlags,
                                  const AudioTimeStamp *inTimeStamp,
                                  UInt32 inBusNumber,
                                  UInt32 inNumberFrames,
                                  AudioBufferList *ioData) {
    (void)inRefCon; (void)ioActionFlags; (void)inTimeStamp; (void)inBusNumber;
    stat_spk_cbs++;
    if (!ioData || ioData->mNumberBuffers < 1) return noErr;
    int16_t *out = (int16_t *)ioData->mBuffers[0].mData;
    if (out) {
        ring_pop(&spk_ring, out, (int)inNumberFrames);
    }
    return noErr;
}

// Input callback: Mac mic pushes captured audio into mic_ring
static OSStatus mic_input_cb(void *inRefCon,
                             AudioUnitRenderActionFlags *ioActionFlags,
                             const AudioTimeStamp *inTimeStamp,
                             UInt32 inBusNumber,
                             UInt32 inNumberFrames,
                             AudioBufferList *ioData) {
    (void)inRefCon; (void)ioData;
    stat_mic_cbs++;
    if (!vpio_unit || inNumberFrames > 4096) return noErr;

    AudioBufferList abl;
    abl.mNumberBuffers = 1;
    abl.mBuffers[0].mNumberChannels = 1;
    abl.mBuffers[0].mDataByteSize = inNumberFrames * sizeof(int16_t);
    abl.mBuffers[0].mData = mic_scratch;

    OSStatus st = AudioUnitRender(vpio_unit, ioActionFlags, inTimeStamp, 1, inNumberFrames, &abl);
    if (st == noErr) {
        for (UInt32 i = 0; i < inNumberFrames; i++) {
            int32_t v = abs((int)mic_scratch[i]);
            if (v > stat_mic_peak) stat_mic_peak = v;
        }
        uint32_t max_keep = (uint32_t)(current_rate / 5); // <= 200ms latency
        ring_push(&mic_ring, mic_scratch, (int)inNumberFrames, max_keep);
    } else if (stat_mic_cbs <= 5) {
        fprintf(stderr, "[audio] AudioUnitRender(bus 1) failed: %d\n", (int)st);
    }
    return noErr;
}

int coreaudio_bridge_start(int sample_rate_hz) {
    if (!rings_inited) {
        ring_init(&spk_ring);
        ring_init(&mic_ring);
        rings_inited = 1;
    }
    if (running) coreaudio_bridge_stop();

    current_rate = (sample_rate_hz == 8000) ? 8000 : 16000;
    ring_reset(&spk_ring);
    ring_reset(&mic_ring);

    AudioComponentDescription desc;
    memset(&desc, 0, sizeof(desc));
    desc.componentType = kAudioUnitType_Output;
    desc.componentSubType = kAudioUnitSubType_VoiceProcessingIO; // Built-in Apple AEC!
    desc.componentManufacturer = kAudioUnitManufacturer_Apple;

    AudioComponent comp = AudioComponentFindNext(NULL, &desc);
    if (!comp) {
        fprintf(stderr, "[audio] VoiceProcessingIO not found\n");
        return -1;
    }

    OSStatus st = AudioComponentInstanceNew(comp, &vpio_unit);
    if (st != noErr) {
        fprintf(stderr, "[audio] AudioComponentInstanceNew failed (%d)\n", (int)st);
        return -1;
    }

    UInt32 enable = 1;
    // Enable input on bus 1 (mic) and output on bus 0 (speaker)
    st = AudioUnitSetProperty(vpio_unit, kAudioOutputUnitProperty_EnableIO, kAudioUnitScope_Input, 1, &enable, sizeof(enable));
    if (st != noErr) fprintf(stderr, "[audio] enable input status %d\n", (int)st);
    st = AudioUnitSetProperty(vpio_unit, kAudioOutputUnitProperty_EnableIO, kAudioUnitScope_Output, 0, &enable, sizeof(enable));
    if (st != noErr) fprintf(stderr, "[audio] enable output status %d\n", (int)st);

    // Int16 mono format at 16 kHz (mSBC) or 8 kHz (CVSD)
    AudioStreamBasicDescription fmt;
    memset(&fmt, 0, sizeof(fmt));
    fmt.mSampleRate = (Float64)current_rate;
    fmt.mFormatID = kAudioFormatLinearPCM;
    fmt.mFormatFlags = kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked;
    fmt.mBitsPerChannel = 16;
    fmt.mChannelsPerFrame = 1;
    fmt.mFramesPerPacket = 1;
    fmt.mBytesPerFrame = 2;
    fmt.mBytesPerPacket = 2;

    // Output scope of bus 1 = mic capture format; Input scope of bus 0 = speaker playback format
    st = AudioUnitSetProperty(vpio_unit, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Output, 1, &fmt, sizeof(fmt));
    if (st != noErr) fprintf(stderr, "[audio] set mic format status %d\n", (int)st);
    st = AudioUnitSetProperty(vpio_unit, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Input, 0, &fmt, sizeof(fmt));
    if (st != noErr) fprintf(stderr, "[audio] set speaker format status %d\n", (int)st);

    stat_mic_cbs = 0;
    stat_spk_cbs = 0;
    stat_mic_peak = 0;

    AURenderCallbackStruct spk_cb = { speaker_render_cb, NULL };
    st = AudioUnitSetProperty(vpio_unit, kAudioUnitProperty_SetRenderCallback, kAudioUnitScope_Input, 0, &spk_cb, sizeof(spk_cb));
    if (st != noErr) fprintf(stderr, "[audio] set speaker cb status %d\n", (int)st);

    // On macOS VoiceProcessingIO / AUHAL, SetInputCallback is registered on Scope_Global, element 0!
    AURenderCallbackStruct mic_cb = { mic_input_cb, NULL };
    st = AudioUnitSetProperty(vpio_unit, kAudioOutputUnitProperty_SetInputCallback, kAudioUnitScope_Global, 0, &mic_cb, sizeof(mic_cb));
    if (st != noErr) fprintf(stderr, "[audio] set mic cb status %d\n", (int)st);

    st = AudioUnitInitialize(vpio_unit);
    if (st != noErr) {
        fprintf(stderr, "[audio] AudioUnitInitialize failed (%d)\n", (int)st);
        AudioComponentInstanceDispose(vpio_unit);
        vpio_unit = NULL;
        return -1;
    }

    st = AudioOutputUnitStart(vpio_unit);
    if (st != noErr) {
        fprintf(stderr, "[audio] AudioOutputUnitStart failed (%d)\n", (int)st);
        AudioUnitUninitialize(vpio_unit);
        AudioComponentInstanceDispose(vpio_unit);
        vpio_unit = NULL;
        return -1;
    }

    running = 1;
    fprintf(stderr, "[audio] VoiceProcessingIO started (%d Hz mono, AEC enabled)\n", current_rate);
    return 0;
}

void coreaudio_bridge_stop(void) {
    if (!running || !vpio_unit) return;
    running = 0;
    AudioOutputUnitStop(vpio_unit);
    AudioUnitUninitialize(vpio_unit);
    AudioComponentInstanceDispose(vpio_unit);
    vpio_unit = NULL;
    fprintf(stderr, "[audio] VoiceProcessingIO stopped (mic_cbs=%u, mic_peak=%d, spk_cbs=%u)\n",
            stat_mic_cbs, stat_mic_peak, stat_spk_cbs);
}

void coreaudio_bridge_push_speaker(const int16_t *samples, int num_samples) {
    if (!running || num_samples <= 0) return;
    uint32_t max_keep = (uint32_t)(current_rate / 5); // <= 200ms latency
    ring_push(&spk_ring, samples, num_samples, max_keep);
}

int coreaudio_bridge_pop_mic(int16_t *out_samples, int num_samples) {
    if (!running || num_samples <= 0) {
        if (out_samples && num_samples > 0) memset(out_samples, 0, (size_t)num_samples * sizeof(int16_t));
        return 0;
    }
    return ring_pop(&mic_ring, out_samples, num_samples);
}
