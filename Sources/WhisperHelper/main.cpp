// main.cpp — PhoneHeadset Local Whisper Helper (whisper.cpp + Apple Metal GPU)
// Transcribes dual-track call recordings (--local = You, --remote = Caller) or single mic clip,
// splits each speaker into utterances with adaptive energy VAD, and detects language per utterance
// so Marathi, Hindi, and English code-switching works inside a single call.
//
// Emits line-delimited JSON events on stdout:
//   {"event":"loaded","gpu":true}
//   {"event":"plan","total":N,"duration_ms":D}
//   {"event":"progress","done":I,"total":N}
//   {"event":"segment","speaker":"you"|"remote","start_ms":S,"end_ms":E,"lang":"mr","text":"..."}
//   {"event":"done","segments":K,"duration_ms":D,"elapsed_ms":T}
//   {"event":"error","message":"..."}

#include "whisper.h"
#include "ggml.h"

#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <string>
#include <thread>
#include <vector>

namespace {

constexpr int kTargetRate = 16000;

static void quiet_log_cb(enum ggml_log_level level, const char *text, void *user_data) {
    (void)user_data;
    if (level == GGML_LOG_LEVEL_ERROR || level == GGML_LOG_LEVEL_WARN) {
        if (text && text[0]) {
            fprintf(stderr, "[whisper] %s", text);
        }
    }
}

static void print_json_escaped(const std::string &s) {
    for (unsigned char c : s) {
        switch (c) {
            case '"':  fputs("\\\"", stdout); break;
            case '\\': fputs("\\\\", stdout); break;
            case '\b': fputs("\\b", stdout);  break;
            case '\f': fputs("\\f", stdout);  break;
            case '\n': fputs("\\n", stdout);  break;
            case '\r': fputs("\\r", stdout);  break;
            case '\t': fputs("\\t", stdout);  break;
            default:
                if (c < 0x20) {
                    fprintf(stdout, "\\u%04x", (unsigned)c);
                } else {
                    putchar((int)c);
                }
                break;
        }
    }
}

static void emit_error(const std::string &msg) {
    fputs("{\"event\":\"error\",\"message\":\"", stdout);
    print_json_escaped(msg);
    fputs("\"}\n", stdout);
    fflush(stdout);
}

static uint16_t rd_u16(const uint8_t *p) {
    return (uint16_t)p[0] | ((uint16_t)p[1] << 8);
}

static uint32_t rd_u32(const uint8_t *p) {
    return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}

// Reads a WAV file (16-bit PCM or 32-bit float, mono or stereo, any sample rate)
// and returns 16 kHz mono float32 samples in [-1, 1].
static bool load_wav_16k(const std::string &path, std::vector<float> &out, std::string &err) {
    std::ifstream f(path, std::ios::binary | std::ios::ate);
    if (!f.is_open()) {
        err = "Failed to open audio file: " + path;
        return false;
    }
    std::streamsize sz = f.tellg();
    if (sz < 44) {
        out.clear();
        return true; // empty/too-short recording
    }
    f.seekg(0, std::ios::beg);
    std::vector<uint8_t> raw((size_t)sz);
    if (!f.read(reinterpret_cast<char *>(raw.data()), sz)) {
        err = "Failed to read audio file: " + path;
        return false;
    }

    if (memcmp(raw.data(), "RIFF", 4) != 0 || memcmp(raw.data() + 8, "WAVE", 4) != 0) {
        err = "Invalid WAV header: " + path;
        return false;
    }

    uint16_t audio_fmt = 0;
    uint16_t channels = 0;
    uint32_t sample_rate = 0;
    uint16_t bits_per_sample = 0;
    const uint8_t *data_ptr = nullptr;
    uint32_t data_size = 0;

    size_t pos = 12;
    while (pos + 8 <= raw.size()) {
        const uint8_t *hdr = raw.data() + pos;
        uint32_t csize = rd_u32(hdr + 4);
        pos += 8;
        if (pos + csize > raw.size()) {
            // Handle partially finalized WAV data chunk gracefully
            if (memcmp(hdr, "data", 4) == 0) {
                csize = (uint32_t)(raw.size() - pos);
            } else {
                break;
            }
        }
        if (memcmp(hdr, "fmt ", 4) == 0 && csize >= 16) {
            audio_fmt       = rd_u16(raw.data() + pos);
            channels        = rd_u16(raw.data() + pos + 2);
            sample_rate     = rd_u32(raw.data() + pos + 4);
            bits_per_sample = rd_u16(raw.data() + pos + 14);
        } else if (memcmp(hdr, "data", 4) == 0) {
            data_ptr  = raw.data() + pos;
            data_size = csize;
            break;
        }
        pos += csize + (csize & 1u); // WAV chunks are word-aligned
    }

    if (!data_ptr || data_size == 0 || channels == 0 || sample_rate == 0) {
        out.clear();
        return true;
    }

    std::vector<float> mono;
    if (audio_fmt == 1 && bits_per_sample == 16) {
        size_t frames = data_size / (2u * channels);
        mono.resize(frames);
        const int16_t *pcm = reinterpret_cast<const int16_t *>(data_ptr);
        for (size_t i = 0; i < frames; ++i) {
            float acc = 0.0f;
            for (uint16_t ch = 0; ch < channels; ++ch) {
                acc += (float)pcm[i * channels + ch] / 32768.0f;
            }
            mono[i] = acc / (float)channels;
        }
    } else if (audio_fmt == 3 && bits_per_sample == 32) {
        size_t frames = data_size / (4u * channels);
        mono.resize(frames);
        const float *pcm = reinterpret_cast<const float *>(data_ptr);
        for (size_t i = 0; i < frames; ++i) {
            float acc = 0.0f;
            for (uint16_t ch = 0; ch < channels; ++ch) {
                acc += pcm[i * channels + ch];
            }
            mono[i] = std::clamp(acc / (float)channels, -1.0f, 1.0f);
        }
    } else {
        err = "Unsupported WAV format (need 16-bit PCM or 32-bit float)";
        return false;
    }

    if (sample_rate == kTargetRate) {
        out = std::move(mono);
        return true;
    }

    // Linear resampling to 16 kHz (clean for 8 kHz -> 16 kHz CVSD and 44.1/48 kHz -> 16 kHz mic)
    double ratio = (double)sample_rate / (double)kTargetRate;
    size_t out_len = (size_t)std::llround((double)mono.size() / ratio);
    if (out_len == 0) {
        out.clear();
        return true;
    }
    out.resize(out_len);
    for (size_t i = 0; i < out_len; ++i) {
        double src_pos = (double)i * ratio;
        size_t idx = (size_t)src_pos;
        double frac = src_pos - (double)idx;
        if (idx + 1 < mono.size()) {
            out[i] = (float)((1.0 - frac) * mono[idx] + frac * mono[idx + 1]);
        } else {
            out[i] = mono.back();
        }
    }
    return true;
}

struct Utterance {
    std::string speaker; // "you" or "remote"
    size_t start_sample = 0;
    size_t end_sample = 0;
    const std::vector<float> *track = nullptr;
};

// Adaptive energy-based VAD that splits a speaker track into 0.4s..16s utterances.
static std::vector<Utterance> segment_track_vad(const std::vector<float> &pcm, const std::string &speaker) {
    std::vector<Utterance> result;
    if (pcm.size() < (size_t)(kTargetRate * 0.25)) return result;

    constexpr size_t frame_len = 320; // 20 ms at 16 kHz
    const size_t n_frames = pcm.size() / frame_len;
    if (n_frames == 0) return result;

    std::vector<float> rms(n_frames, 0.0f);
    float max_rms = 0.0f;
    for (size_t f = 0; f < n_frames; ++f) {
        double sum = 0.0;
        const float *p = pcm.data() + f * frame_len;
        for (size_t i = 0; i < frame_len; ++i) sum += (double)p[i] * (double)p[i];
        rms[f] = (float)std::sqrt(sum / (double)frame_len);
        if (rms[f] > max_rms) max_rms = rms[f];
    }

    // Track is effectively silent
    if (max_rms < 0.004f) return result;

    std::vector<float> sorted_rms = rms;
    std::sort(sorted_rms.begin(), sorted_rms.end());
    float noise_floor = sorted_rms[std::min(sorted_rms.size() - 1, (size_t)(sorted_rms.size() * 0.15))];
    noise_floor = std::clamp(noise_floor, 0.002f, 0.030f);

    float speech_th = std::max(0.011f, std::min(noise_floor * 2.8f, max_rms * 0.35f));

    constexpr size_t min_speech_frames  = 16;  // 320 ms
    constexpr size_t merge_gap_frames   = 32;  // 640 ms
    constexpr size_t pad_frames         = 11;  // 220 ms
    constexpr size_t max_utt_frames     = 800; // 16 s
    constexpr size_t split_search_start = 480; // 9.6 s

    struct Span { size_t s; size_t e; };
    std::vector<Span> raw_spans;
    bool in_speech = false;
    size_t start_f = 0;
    size_t quiet_run = 0;

    for (size_t f = 0; f < n_frames; ++f) {
        bool active = rms[f] >= speech_th;
        if (!in_speech) {
            if (active) {
                in_speech = true;
                start_f = f;
                quiet_run = 0;
            }
        } else {
            if (active) {
                quiet_run = 0;
            } else {
                quiet_run++;
                if (quiet_run >= merge_gap_frames) {
                    size_t end_f = f - quiet_run + 1;
                    if (end_f > start_f && (end_f - start_f) >= min_speech_frames) {
                        raw_spans.push_back({start_f, end_f});
                    }
                    in_speech = false;
                    quiet_run = 0;
                }
            }
        }
    }
    if (in_speech) {
        size_t end_f = n_frames - quiet_run;
        if (end_f > start_f && (end_f - start_f) >= min_speech_frames) {
            raw_spans.push_back({start_f, end_f});
        }
    }

    // Fallback for short clips (< 15s) where speech is very soft
    if (raw_spans.empty() && pcm.size() <= (size_t)(kTargetRate * 15) && max_rms >= 0.005f) {
        raw_spans.push_back({0, n_frames});
    }

    // Split overly long monologues (>16s) at their quietest dip so language switching stays responsive
    std::vector<Span> split_spans;
    for (const auto &sp : raw_spans) {
        size_t cur = sp.s;
        while (sp.e - cur > max_utt_frames) {
            size_t search_lo = cur + split_search_start;
            size_t search_hi = std::min(sp.e, cur + max_utt_frames);
            size_t best_f = search_hi;
            float best_val = 1e9f;
            for (size_t f = search_lo; f < search_hi; ++f) {
                if (rms[f] < best_val) {
                    best_val = rms[f];
                    best_f = f;
                }
            }
            split_spans.push_back({cur, best_f});
            cur = best_f;
        }
        if (sp.e > cur) split_spans.push_back({cur, sp.e});
    }

    for (const auto &sp : split_spans) {
        size_t ps = (sp.s > pad_frames) ? (sp.s - pad_frames) : 0;
        size_t pe = std::min(n_frames, sp.e + pad_frames);
        Utterance u;
        u.speaker = speaker;
        u.start_sample = ps * frame_len;
        u.end_sample = std::min(pcm.size(), pe * frame_len);
        u.track = &pcm;
        result.push_back(u);
    }
    return result;
}

static std::string trim_whitespace(const std::string &s) {
    size_t b = 0;
    while (b < s.size() && (s[b] == ' ' || s[b] == '\t' || s[b] == '\n' || s[b] == '\r')) b++;
    size_t e = s.size();
    while (e > b && (s[e - 1] == ' ' || s[e - 1] == '\t' || s[e - 1] == '\n' || s[e - 1] == '\r')) e--;
    return s.substr(b, e - b);
}

static bool is_artifact_text(const std::string &t) {
    if (t.empty()) return true;
    if (t == "[BLANK_AUDIO]" || t == "(blank audio)" || t == "[Silence]" || t == "(silence)" ||
        t == "[Music]" || t == "(music)" || t == "..." || t == ".") {
        return true;
    }
    return false;
}

} // namespace

int main(int argc, char **argv) {
    std::string model_path;
    std::string local_wav;
    std::string remote_wav;
    std::string lang = "auto";
    std::string prompt;
    int threads = 0;

    for (int i = 1; i < argc; ++i) {
        std::string a = argv[i];
        if (a == "--model" && i + 1 < argc) {
            model_path = argv[++i];
        } else if (a == "--local" && i + 1 < argc) {
            local_wav = argv[++i];
        } else if (a == "--remote" && i + 1 < argc) {
            remote_wav = argv[++i];
        } else if (a == "--lang" && i + 1 < argc) {
            lang = argv[++i];
        } else if (a == "--prompt" && i + 1 < argc) {
            prompt = argv[++i];
        } else if (a == "--threads" && i + 1 < argc) {
            threads = std::atoi(argv[++i]);
        }
    }

    if (model_path.empty()) {
        emit_error("Missing --model path");
        return 1;
    }
    if (local_wav.empty() && remote_wav.empty()) {
        emit_error("Provide at least one audio track (--local or --remote)");
        return 1;
    }

    if (threads <= 0) {
        unsigned hw = std::thread::hardware_concurrency();
        threads = (hw > 0) ? (int)std::min(8u, std::max(2u, hw / 2u)) : 4;
    }

    auto t_start = std::chrono::steady_clock::now();
    whisper_log_set(quiet_log_cb, nullptr);

    std::vector<float> local_pcm;
    std::vector<float> remote_pcm;
    std::string io_err;

    if (!local_wav.empty()) {
        if (!load_wav_16k(local_wav, local_pcm, io_err)) {
            emit_error(io_err);
            return 2;
        }
    }
    if (!remote_wav.empty()) {
        if (!load_wav_16k(remote_wav, remote_pcm, io_err)) {
            emit_error(io_err);
            return 2;
        }
    }

    size_t max_samples = std::max(local_pcm.size(), remote_pcm.size());
    int64_t duration_ms = (int64_t)((max_samples * 1000ull) / kTargetRate);

    std::vector<Utterance> plan;
    auto local_utts  = segment_track_vad(local_pcm, "you");
    auto remote_utts = segment_track_vad(remote_pcm, "remote");
    plan.insert(plan.end(), local_utts.begin(), local_utts.end());
    plan.insert(plan.end(), remote_utts.begin(), remote_utts.end());

    std::stable_sort(plan.begin(), plan.end(), [](const Utterance &a, const Utterance &b) {
        return a.start_sample < b.start_sample;
    });

    if (plan.empty()) {
        printf("{\"event\":\"plan\",\"total\":0,\"duration_ms\":%lld}\n", (long long)duration_ms);
        printf("{\"event\":\"done\",\"segments\":0,\"duration_ms\":%lld,\"elapsed_ms\":0}\n", (long long)duration_ms);
        fflush(stdout);
        return 0;
    }

    whisper_context_params cparams = whisper_context_default_params();
    cparams.use_gpu = true;
    cparams.flash_attn = true;

    struct whisper_context *ctx = whisper_init_from_file_with_params(model_path.c_str(), cparams);
    if (!ctx) {
        emit_error("Failed to load Whisper model at: " + model_path);
        return 3;
    }

    printf("{\"event\":\"loaded\",\"gpu\":%s}\n", cparams.use_gpu ? "true" : "false");
    printf("{\"event\":\"plan\",\"total\":%zu,\"duration_ms\":%lld}\n", plan.size(), (long long)duration_ms);
    fflush(stdout);

    int emitted_segments = 0;
    bool auto_lang = (lang.empty() || lang == "auto");

    for (size_t idx = 0; idx < plan.size(); ++idx) {
        const Utterance &u = plan[idx];
        size_t len = u.end_sample - u.start_sample;
        std::vector<float> clip(u.track->begin() + (ptrdiff_t)u.start_sample,
                                u.track->begin() + (ptrdiff_t)u.end_sample);

        // Gently boost very quiet telephone/BT audio (capped at 4x / +12 dB)
        float peak = 0.0f;
        for (float s : clip) {
            float a = std::fabs(s);
            if (a > peak) peak = a;
        }
        if (peak > 0.01f && peak < 0.25f) {
            float gain = std::min(4.0f, 0.55f / peak);
            for (float &s : clip) s = std::clamp(s * gain, -1.0f, 1.0f);
        }

        // Pad short clips to >= 1.1s so Whisper encoder frames cleanly
        constexpr size_t min_whisper_samples = (size_t)(kTargetRate * 1.1);
        if (clip.size() < min_whisper_samples) {
            clip.resize(min_whisper_samples, 0.0f);
        }

        whisper_full_params wparams = whisper_full_default_params(WHISPER_SAMPLING_GREEDY);
        wparams.n_threads         = threads;
        wparams.translate         = false;
        wparams.no_context        = true; // Independent per utterance for Marathi/Hindi/English switching
        wparams.no_timestamps     = false;
        wparams.single_segment    = false;
        wparams.print_special     = false;
        wparams.print_progress    = false;
        wparams.print_realtime    = false;
        wparams.print_timestamps  = false;
        wparams.suppress_blank    = true;
        wparams.suppress_nst      = true;
        wparams.temperature       = 0.0f;
        wparams.temperature_inc   = 0.2f;
        wparams.no_speech_thold   = 0.65f;
        wparams.entropy_thold     = 2.4f;
        wparams.logprob_thold     = -1.0f;
        wparams.greedy.best_of    = 2;
        wparams.language          = auto_lang ? "auto" : lang.c_str();
        wparams.detect_language   = false;
        if (!prompt.empty()) {
            wparams.initial_prompt = prompt.c_str();
        }

        int rc = whisper_full(ctx, wparams, clip.data(), (int)clip.size());
        if (rc == 0) {
            int lang_id = whisper_full_lang_id(ctx);
            const char *lang_code = (lang_id >= 0) ? whisper_lang_str(lang_id) : (auto_lang ? "unknown" : lang.c_str());
            if (!lang_code) lang_code = "unknown";

            int64_t utt_start_ms = (int64_t)((u.start_sample * 1000ull) / kTargetRate);
            int64_t utt_dur_ms   = (int64_t)((len * 1000ull) / kTargetRate);

            int n_seg = whisper_full_n_segments(ctx);
            for (int s = 0; s < n_seg; ++s) {
                float no_speech = whisper_full_get_segment_no_speech_prob(ctx, s);
                if (no_speech > 0.78f) continue;

                const char *raw_txt = whisper_full_get_segment_text(ctx, s);
                if (!raw_txt) continue;
                std::string text = trim_whitespace(raw_txt);
                if (is_artifact_text(text)) continue;

                int64_t seg_t0 = whisper_full_get_segment_t0(ctx, s) * 10; // centiseconds -> ms
                int64_t seg_t1 = whisper_full_get_segment_t1(ctx, s) * 10;
                int64_t abs_t0 = utt_start_ms + std::min(seg_t0, utt_dur_ms);
                int64_t abs_t1 = utt_start_ms + std::min(std::max(seg_t1, seg_t0 + 100), utt_dur_ms);

                fputs("{\"event\":\"segment\",\"speaker\":\"", stdout);
                print_json_escaped(u.speaker);
                printf("\",\"start_ms\":%lld,\"end_ms\":%lld,\"lang\":\"",
                       (long long)abs_t0, (long long)abs_t1);
                print_json_escaped(lang_code);
                fputs("\",\"text\":\"", stdout);
                print_json_escaped(text);
                fputs("\"}\n", stdout);
                fflush(stdout);
                emitted_segments++;
            }
        } else {
            fprintf(stderr, "[whisper] utterance %zu failed (rc=%d)\n", idx, rc);
        }

        printf("{\"event\":\"progress\",\"done\":%zu,\"total\":%zu}\n", idx + 1, plan.size());
        fflush(stdout);
    }

    whisper_free(ctx);

    auto elapsed_ms = std::chrono::duration_cast<std::chrono::milliseconds>(
        std::chrono::steady_clock::now() - t_start).count();
    printf("{\"event\":\"done\",\"segments\":%d,\"duration_ms\":%lld,\"elapsed_ms\":%lld}\n",
           emitted_segments, (long long)duration_ms, (long long)elapsed_ms);
    fflush(stdout);
    return 0;
}
