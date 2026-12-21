#ifndef COREAUDIO_BRIDGE_H
#define COREAUDIO_BRIDGE_H

#include <stdint.h>

// Starts full-duplex Mac mic + speaker (or wired headphones) using Apple VoiceProcessingIO (AEC!)
int coreaudio_bridge_start(int sample_rate_hz);
void coreaudio_bridge_stop(void);

// Push decoded incoming phone audio (Int16 mono PCM) -> plays on Mac speaker/wired headphones
void coreaudio_bridge_push_speaker(const int16_t *samples, int num_samples);

// Pop captured Mac mic / wired headphone mic audio (Int16 mono PCM) -> returns count read (zero-padded if underrun)
int coreaudio_bridge_pop_mic(int16_t *out_samples, int num_samples);

#endif
