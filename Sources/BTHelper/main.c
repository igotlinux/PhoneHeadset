// main.c — PhoneHeadset Pure-Bluetooth Helper (BTstack HFP HF + PBAP Client + Skywalk + CoreAudio AEC)
// Speaks line-delimited JSON on stdout and accepts line commands on stdin:
//   PAIR | CONNECT <AA:BB:CC:DD:EE:FF> | DISCONNECT | FORGET <AA:BB:CC:DD:EE:FF>
//   SYNC_PBAP | ANSWER | HANGUP | DIAL <number> | DTMF <char> | QUIT

#include <fcntl.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#include "btstack.h"
#include "btstack_cvsd_plc.h"
#include "btstack_link_key_db_tlv.h"
#include "btstack_run_loop_posix.h"
#include "btstack_sbc.h"
#include "btstack_tlv_posix.h"
#include "classic/goep_client.h"
#include "classic/hfp_hf.h"
#include "classic/hfp_msbc.h"
#include "classic/pbap.h"
#include "classic/pbap_client.h"

#include "coreaudio_bridge.h"
#include "skywalk_transport.h"

#define RFCOMM_CHANNEL_HFP 1

static uint8_t hfp_service_buffer[256];
static uint8_t pbap_service_buffer[256];
static btstack_packet_callback_registration_t hci_cb_reg;
static btstack_tlv_posix_t tlv_ctx;

static hci_con_handle_t acl_handle = HCI_CON_HANDLE_INVALID;
static hci_con_handle_t sco_handle = HCI_CON_HANDLE_INVALID;
static bd_addr_t remote_addr;
static int has_remote_addr = 0;
static bd_addr_t allowed_addr;
static int has_allowed_addr = 0;
static bd_addr_t pending_pair_addr;
static int has_pending_pair = 0;
static int allow_new_pairing = 0;
static btstack_timer_source_t pair_window_timer;
static uint8_t negotiated_codec = HFP_CODEC_CVSD;
static int is_ringing_now = 0;

// SCO codecs & stats
static btstack_sbc_decoder_state_t msbc_dec;
static btstack_cvsd_plc_state_t cvsd_plc;
static int16_t mic_frame_buf[256];
static int16_t cvsd_out_buf[256];
static uint32_t stat_sco_tx = 0;
static uint32_t stat_sco_rx = 0;
static uint32_t stat_sco_tx_err = 0;

// Optional opt-in dual-track call capture (local AEC mic + remote caller) for local Whisper transcription.
// OFF by default; files are created with 0600 permissions inside a 0700 private tmp folder and unlinked
// immediately after transcription completes (or if cancelled/aborted).
static int capture_enabled = 0;
static int capture_active = 0;
static int capture_rate = 16000;
static uint32_t capture_seq = 0;
static char capture_dir[544];
static char capture_local_path[600];
static char capture_remote_path[600];
static FILE *capture_local_fp = NULL;
static FILE *capture_remote_fp = NULL;
static uint32_t capture_local_bytes = 0;
static uint32_t capture_remote_bytes = 0;

// PBAP sync state machine
typedef enum {
    PBAP_STAGE_IDLE = 0,
    PBAP_STAGE_CONNECTING,
    PBAP_STAGE_PULL_CONTACTS,
    PBAP_STAGE_PULL_RECENTS,
    PBAP_STAGE_DISCONNECTING
} pbap_stage_t;

static pbap_stage_t pbap_stage = PBAP_STAGE_IDLE;
static uint16_t pbap_cid = 0;
static FILE *pbap_fp = NULL;
static size_t pbap_bytes_contacts = 0;
static size_t pbap_bytes_recents = 0;
static char cache_dir[512];
static char contacts_vcf_path[560];
static char contacts_tmp_path[568];
static char recents_vcf_path[560];
static char recents_tmp_path[568];
static btstack_timer_source_t pbap_auto_timer;

// Stdin command reader
static btstack_data_source_t stdin_ds;
static char stdin_line[512];
static size_t stdin_pos = 0;

// MARK: - JSON stdout emitters

static void print_json_escaped(const char *s) {
    if (!s) return;
    for (const unsigned char *p = (const unsigned char *)s; *p; p++) {
        if (*p == '"' || *p == '\\') {
            putchar('\\');
            putchar((int)*p);
        } else if (*p >= 0x20) {
            putchar((int)*p);
        }
    }
}

static void emit_json_str(const char *event, const char *key, const char *val) {
    printf("{\"event\":\"%s\"", event);
    if (key && val) {
        printf(",\"%s\":\"", key);
        print_json_escaped(val);
        putchar('"');
    }
    printf("}\n");
    fflush(stdout);
}

static void emit_json_str2(const char *event, const char *k1, const char *v1, const char *k2, const char *v2) {
    printf("{\"event\":\"%s\",\"%s\":\"", event, k1);
    print_json_escaped(v1);
    printf("\",\"%s\":\"", k2);
    print_json_escaped(v2);
    printf("\"}\n");
    fflush(stdout);
}

// MARK: - Dual-Track WAV Capture (Opt-In for Local Transcription)

static void wav_write_header(FILE *fp, uint32_t sample_rate, uint32_t data_bytes) {
    uint8_t h[44];
    uint32_t riff_size = 36u + data_bytes;
    uint32_t byte_rate = sample_rate * 2u; // 16-bit mono
    memcpy(h + 0, "RIFF", 4);
    little_endian_store_32(h, 4, riff_size);
    memcpy(h + 8, "WAVE", 4);
    memcpy(h + 12, "fmt ", 4);
    little_endian_store_32(h, 16, 16);
    little_endian_store_16(h, 20, 1); // PCM
    little_endian_store_16(h, 22, 1); // mono
    little_endian_store_32(h, 24, sample_rate);
    little_endian_store_32(h, 28, byte_rate);
    little_endian_store_16(h, 32, 2); // block align
    little_endian_store_16(h, 34, 16); // bits per sample
    memcpy(h + 36, "data", 4);
    little_endian_store_32(h, 40, data_bytes);
    fseek(fp, 0, SEEK_SET);
    fwrite(h, 1, sizeof(h), fp);
}

static FILE *open_private_wav(const char *path, uint32_t sample_rate) {
    int fd = open(path, O_CREAT | O_WRONLY | O_TRUNC, 0600);
    if (fd < 0) return NULL;
    FILE *fp = fdopen(fd, "wb");
    if (!fp) {
        close(fd);
        unlink(path);
        return NULL;
    }
    wav_write_header(fp, sample_rate, 0);
    return fp;
}

static void capture_begin_session(int sample_rate) {
    if (!capture_enabled || capture_active || capture_dir[0] == '\0') return;
    mkdir(capture_dir, 0700);
    capture_rate = (sample_rate == 8000) ? 8000 : 16000;
    capture_seq++;
    long long ts = (long long)time(NULL);
    snprintf(capture_local_path, sizeof(capture_local_path), "%s/call_%lld_%u_local.wav", capture_dir, ts, capture_seq);
    snprintf(capture_remote_path, sizeof(capture_remote_path), "%s/call_%lld_%u_remote.wav", capture_dir, ts, capture_seq);
    capture_local_fp = open_private_wav(capture_local_path, (uint32_t)capture_rate);
    capture_remote_fp = open_private_wav(capture_remote_path, (uint32_t)capture_rate);
    capture_local_bytes = 0;
    capture_remote_bytes = 0;
    if (capture_local_fp && capture_remote_fp) {
        capture_active = 1;
        fprintf(stderr, "[capture] started dual-track %dHz WAV capture\n", capture_rate);
    } else {
        if (capture_local_fp) { fclose(capture_local_fp); capture_local_fp = NULL; }
        if (capture_remote_fp) { fclose(capture_remote_fp); capture_remote_fp = NULL; }
        unlink(capture_local_path);
        unlink(capture_remote_path);
        fprintf(stderr, "[capture] failed to open private capture files\n");
    }
}

static void capture_write_pcm(FILE *fp, uint32_t *counter, const int16_t *samples, int count) {
    if (!fp || !samples || count <= 0) return;
    // Cap individual call capture at ~2 hours of 16 kHz mono (~230 MB) to guard disk space
    if (*counter > 230000000u) return;
    size_t bytes = (size_t)count * sizeof(int16_t);
    if (fwrite(samples, 1, bytes, fp) == bytes) {
        *counter += (uint32_t)bytes;
    }
}

static void capture_finish_session(int emit_ready) {
    if (!capture_active) return;
    capture_active = 0;
    if (capture_local_fp) {
        wav_write_header(capture_local_fp, (uint32_t)capture_rate, capture_local_bytes);
        fclose(capture_local_fp);
        capture_local_fp = NULL;
    }
    if (capture_remote_fp) {
        wav_write_header(capture_remote_fp, (uint32_t)capture_rate, capture_remote_bytes);
        fclose(capture_remote_fp);
        capture_remote_fp = NULL;
    }
    uint32_t min_bytes = (uint32_t)capture_rate; // >= 0.5s of 16-bit mono PCM
    if (emit_ready && (capture_local_bytes >= min_bytes || capture_remote_bytes >= min_bytes)) {
        const char *codec_name = (negotiated_codec == HFP_CODEC_MSBC) ? "mSBC 16kHz" : "CVSD 8kHz";
        printf("{\"event\":\"capture_ready\",\"local_path\":\"");
        print_json_escaped(capture_local_path);
        printf("\",\"remote_path\":\"");
        print_json_escaped(capture_remote_path);
        printf("\",\"rate\":\"%d\",\"codec\":\"%s\"}\n", capture_rate, codec_name);
        fflush(stdout);
        fprintf(stderr, "[capture] finalized local=%uB remote=%uB (%dHz)\n",
                capture_local_bytes, capture_remote_bytes, capture_rate);
    } else {
        unlink(capture_local_path);
        unlink(capture_remote_path);
        fprintf(stderr, "[capture] discarded short/cancelled capture\n");
    }
}

// MARK: - SCO Audio Pipeline

static void on_msbc_decoded(int16_t *data, int num_samples, int num_channels, int sample_rate, void *ctx) {
    (void)num_channels; (void)sample_rate; (void)ctx;
    coreaudio_bridge_push_speaker(data, num_samples);
    if (capture_active) capture_write_pcm(capture_remote_fp, &capture_remote_bytes, data, num_samples);
}

static void sco_start_audio(uint8_t codec) {
    negotiated_codec = codec;
    stat_sco_tx = 0;
    stat_sco_rx = 0;
    stat_sco_tx_err = 0;
    if (codec == HFP_CODEC_MSBC) {
        hfp_msbc_init();
        btstack_sbc_decoder_init(&msbc_dec, SBC_MODE_mSBC, on_msbc_decoded, NULL);
        coreaudio_bridge_start(16000);
        capture_begin_session(16000);
        emit_json_str("sco_open", "codec", "mSBC 16kHz");
    } else {
        btstack_cvsd_plc_init(&cvsd_plc);
        coreaudio_bridge_start(8000);
        capture_begin_session(8000);
        emit_json_str("sco_open", "codec", "CVSD 8kHz");
    }
    fprintf(stderr, "[sco] started codec=%u handle=0x%04x pkt_len=%u\n",
            codec, sco_handle, hci_get_sco_packet_length_for_connection(sco_handle));
    hci_request_sco_can_send_now_event_for_con_handle(sco_handle);
}

static void sco_stop_audio(void) {
    fprintf(stderr, "[sco] stopping (tx=%u rx=%u tx_err=%u)\n", stat_sco_tx, stat_sco_rx, stat_sco_tx_err);
    coreaudio_bridge_stop();
    if (negotiated_codec == HFP_CODEC_MSBC) {
        hfp_msbc_deinit();
    }
    capture_finish_session(1);
    emit_json_str("sco_closed", NULL, NULL);
}

static void sco_send_next_packet(void) {
    if (sco_handle == HCI_CON_HANDLE_INVALID) return;
    if (!hci_can_send_sco_packet_now_for_con_handle(sco_handle)) {
        hci_request_sco_can_send_now_event_for_con_handle(sco_handle);
        return;
    }

    int sco_pkt_len = (int)hci_get_sco_packet_length_for_connection(sco_handle);
    int sco_payload_len = (sco_pkt_len > 3) ? (sco_pkt_len - 3) : 60;
    if (sco_payload_len > 240) sco_payload_len = 240;

    hci_reserve_packet_buffer();
    uint8_t *pkt = hci_get_outgoing_packet_buffer();
    uint8_t *dst = &pkt[3];

    if (negotiated_codec == HFP_CODEC_MSBC) {
        int remaining = sco_payload_len;
        while (remaining > 0) {
            if (hfp_msbc_can_encode_audio_frame_now()) {
                int n = hfp_msbc_num_audio_samples_per_frame(); // 120 samples = 7.5ms at 16kHz
                if (n > 256) n = 256;
                coreaudio_bridge_pop_mic(mic_frame_buf, n);
                if (capture_active) capture_write_pcm(capture_local_fp, &capture_local_bytes, mic_frame_buf, n);
                hfp_msbc_encode_audio_frame(mic_frame_buf);
            }
            int avail = hfp_msbc_num_bytes_in_stream();
            if (avail <= 0) break;
            int chunk = (avail < remaining) ? avail : remaining;
            hfp_msbc_read_from_stream(dst, chunk);
            dst += chunk;
            remaining -= chunk;
        }
        if (remaining > 0) memset(dst, 0, (size_t)remaining);
    } else {
        int samples = sco_payload_len / 2;
        if (samples > 256) samples = 256;
        coreaudio_bridge_pop_mic(mic_frame_buf, samples);
        if (capture_active) capture_write_pcm(capture_local_fp, &capture_local_bytes, mic_frame_buf, samples);
        for (int i = 0; i < samples; i++) {
            little_endian_store_16(dst, i * 2, (uint16_t)mic_frame_buf[i]);
        }
    }

    little_endian_store_16(pkt, 0, sco_handle);
    pkt[2] = (uint8_t)sco_payload_len;
    uint8_t err = hci_send_sco_packet_buffer(sco_payload_len + 3);
    if (err != ERROR_CODE_SUCCESS) {
        stat_sco_tx_err++;
        if (stat_sco_tx_err <= 5) {
            fprintf(stderr, "[sco] hci_send_sco_packet_buffer err=0x%02x len=%d\n", err, sco_payload_len + 3);
        }
    } else {
        stat_sco_tx++;
    }

    hci_request_sco_can_send_now_event_for_con_handle(sco_handle);
}

static void sco_receive_packet(uint8_t *packet, uint16_t size) {
    stat_sco_rx++;
    if (size <= 3) return;
    uint8_t status_flags = (packet[1] >> 4) & 0x03;
    uint8_t payload_len = packet[2];
    if (3 + payload_len > size) return;
    const uint8_t *payload = &packet[3];

    if (negotiated_codec == HFP_CODEC_MSBC) {
        btstack_sbc_decoder_process_data(&msbc_dec, status_flags != 0, payload, payload_len);
    } else {
        int num_samples = payload_len / 2;
        if (num_samples > 256) num_samples = 256;
        int16_t in_pcm[256];
        for (int i = 0; i < num_samples; i++) {
            in_pcm[i] = (int16_t)little_endian_read_16(payload, i * 2);
        }
        btstack_cvsd_plc_process_data(&cvsd_plc, status_flags != 0, in_pcm, (uint16_t)num_samples, cvsd_out_buf);
        coreaudio_bridge_push_speaker(cvsd_out_buf, num_samples);
        if (capture_active) capture_write_pcm(capture_remote_fp, &capture_remote_bytes, cvsd_out_buf, num_samples);
    }
}

// MARK: - PBAP Client (Bluetooth Contacts & Call History Sync)

static void pbap_close_file(void) {
    if (pbap_fp) {
        fclose(pbap_fp);
        pbap_fp = NULL;
    }
}

static void pbap_start_pull_contacts(void) {
    pbap_close_file();
    pbap_bytes_contacts = 0;
    pbap_fp = fopen(contacts_tmp_path, "wb");
    if (!pbap_fp) {
        fprintf(stderr, "[pbap] cannot open %s for writing\n", contacts_tmp_path);
        pbap_stage = PBAP_STAGE_DISCONNECTING;
        pbap_disconnect(pbap_cid);
        return;
    }
    pbap_stage = PBAP_STAGE_PULL_CONTACTS;
    pbap_set_property_selector(pbap_cid, PBAP_PROPERTY_MASK_FN | PBAP_PROPERTY_MASK_N | PBAP_PROPERTY_MASK_TEL);
    pbap_set_max_list_count(pbap_cid, 65535);
    uint8_t st = pbap_pull_phonebook(pbap_cid, "telecom/pb.vcf");
    if (st != ERROR_CODE_SUCCESS) {
        fprintf(stderr, "[pbap] pull telecom/pb.vcf failed: 0x%02x\n", st);
        pbap_close_file();
        pbap_stage = PBAP_STAGE_DISCONNECTING;
        pbap_disconnect(pbap_cid);
    }
}

static void pbap_start_pull_recents(void) {
    pbap_close_file();
    pbap_bytes_recents = 0;
    pbap_fp = fopen(recents_tmp_path, "wb");
    if (!pbap_fp) {
        pbap_stage = PBAP_STAGE_DISCONNECTING;
        pbap_disconnect(pbap_cid);
        return;
    }
    pbap_stage = PBAP_STAGE_PULL_RECENTS;
    pbap_set_property_selector(
        pbap_cid,
        PBAP_PROPERTY_MASK_FN | PBAP_PROPERTY_MASK_N | PBAP_PROPERTY_MASK_TEL | PBAP_PROPERTY_MASK_X_IRMC_CALL_DATETIME
    );
    pbap_set_max_list_count(pbap_cid, 60);
    uint8_t st = pbap_pull_phonebook(pbap_cid, "telecom/cch.vcf");
    if (st != ERROR_CODE_SUCCESS) {
        fprintf(stderr, "[pbap] pull telecom/cch.vcf failed: 0x%02x\n", st);
        pbap_close_file();
        pbap_stage = PBAP_STAGE_DISCONNECTING;
        pbap_disconnect(pbap_cid);
    }
}

static void pbap_packet_handler(uint8_t packet_type, uint16_t channel, uint8_t *packet, uint16_t size) {
    (void)channel;
    if (packet_type == PBAP_DATA_PACKET) {
        if (pbap_fp && size > 0) {
            fwrite(packet, 1, size, pbap_fp);
            if (pbap_stage == PBAP_STAGE_PULL_CONTACTS) pbap_bytes_contacts += size;
            else if (pbap_stage == PBAP_STAGE_PULL_RECENTS) pbap_bytes_recents += size;
        }
        return;
    }
    if (packet_type != HCI_EVENT_PACKET || hci_event_packet_get_type(packet) != HCI_EVENT_PBAP_META) return;

    uint8_t sub = hci_event_pbap_meta_get_subevent_code(packet);
    switch (sub) {
        case PBAP_SUBEVENT_CONNECTION_OPENED: {
            uint8_t st = pbap_subevent_connection_opened_get_status(packet);
            if (st != ERROR_CODE_SUCCESS) {
                fprintf(stderr, "[pbap] connection failed status=0x%02x\n", st);
                pbap_stage = PBAP_STAGE_IDLE;
                pbap_cid = 0;
                emit_json_str("pbap_error", "message",
                              "Allow Contact Sharing for PhoneHeadset in your phone's Bluetooth settings");
                return;
            }
            fprintf(stderr, "[pbap] connected (cid=%u), pulling contacts...\n", pbap_cid);
            pbap_start_pull_contacts();
            break;
        }
        case PBAP_SUBEVENT_OPERATION_COMPLETED: {
            uint8_t st = pbap_subevent_operation_completed_get_status(packet);
            pbap_close_file();
            if (pbap_stage == PBAP_STAGE_PULL_CONTACTS) {
                fprintf(stderr, "[pbap] contacts pull complete (status=0x%02x, %zu bytes)\n", st, pbap_bytes_contacts);
                if (st == ERROR_CODE_SUCCESS && pbap_bytes_contacts > 0) {
                    rename(contacts_tmp_path, contacts_vcf_path);
                } else {
                    unlink(contacts_tmp_path);
                }
                pbap_start_pull_recents();
            } else if (pbap_stage == PBAP_STAGE_PULL_RECENTS) {
                fprintf(stderr, "[pbap] recents pull complete (status=0x%02x, %zu bytes)\n", st, pbap_bytes_recents);
                if (st == ERROR_CODE_SUCCESS && pbap_bytes_recents > 0) {
                    rename(recents_tmp_path, recents_vcf_path);
                } else {
                    unlink(recents_tmp_path);
                }
                pbap_stage = PBAP_STAGE_DISCONNECTING;
                pbap_disconnect(pbap_cid);
            }
            break;
        }
        case PBAP_SUBEVENT_CONNECTION_CLOSED: {
            pbap_close_file();
            int had_data = (pbap_bytes_contacts > 0 || pbap_bytes_recents > 0);
            pbap_stage = PBAP_STAGE_IDLE;
            pbap_cid = 0;
            fprintf(stderr, "[pbap] closed (contacts=%zuB recents=%zuB)\n", pbap_bytes_contacts, pbap_bytes_recents);
            if (had_data) {
                emit_json_str2("pbap_done",
                               "contacts_path", pbap_bytes_contacts > 0 ? contacts_vcf_path : "",
                               "recents_path", pbap_bytes_recents > 0 ? recents_vcf_path : "");
            } else {
                emit_json_str("pbap_error", "message",
                              "Phone returned 0 contacts — check Contact Sharing in Bluetooth settings");
            }
            break;
        }
        case PBAP_SUBEVENT_AUTHENTICATION_REQUEST:
            pbap_authentication_password(pbap_cid, "0000");
            break;
        default:
            break;
    }
}

static void start_pbap_sync(void) {
    if (!has_remote_addr || acl_handle == HCI_CON_HANDLE_INVALID) {
        emit_json_str("pbap_error", "message", "Connect your phone over Bluetooth first");
        return;
    }
    if (pbap_stage != PBAP_STAGE_IDLE) {
        fprintf(stderr, "[pbap] sync already in progress (stage=%d)\n", pbap_stage);
        return;
    }
    pbap_stage = PBAP_STAGE_CONNECTING;
    pbap_bytes_contacts = 0;
    pbap_bytes_recents = 0;
    emit_json_str("pbap_start", NULL, NULL);
    uint8_t st = pbap_connect(&pbap_packet_handler, remote_addr, &pbap_cid);
    if (st != ERROR_CODE_SUCCESS) {
        fprintf(stderr, "[pbap] pbap_connect failed immediately: 0x%02x\n", st);
        pbap_stage = PBAP_STAGE_IDLE;
        emit_json_str("pbap_error", "message", "Could not open Bluetooth Phonebook connection");
    }
}

static void pbap_auto_timer_cb(btstack_timer_source_t *ts) {
    (void)ts;
    if (acl_handle != HCI_CON_HANDLE_INVALID && sco_handle == HCI_CON_HANDLE_INVALID && pbap_stage == PBAP_STAGE_IDLE) {
        start_pbap_sync();
    }
}

static void pair_window_timeout_cb(btstack_timer_source_t *ts) {
    (void)ts;
    allow_new_pairing = 0;
    gap_discoverable_control(0);
    if (has_pending_pair) {
        gap_ssp_confirmation_negative(pending_pair_addr);
        has_pending_pair = 0;
        emit_json_str("pair_cancelled", NULL, NULL);
    }
    fprintf(stderr, "[bt] pairing window closed (non-discoverable)\n");
    emit_json_str("pair_window_closed", NULL, NULL);
}

static void open_pairing_window(uint32_t timeout_ms) {
    allow_new_pairing = 1;
    gap_discoverable_control(1);
    gap_connectable_control(1);
    btstack_run_loop_remove_timer(&pair_window_timer);
    btstack_run_loop_set_timer_handler(&pair_window_timer, pair_window_timeout_cb);
    btstack_run_loop_set_timer(&pair_window_timer, timeout_ms);
    btstack_run_loop_add_timer(&pair_window_timer);
    fprintf(stderr, "[bt] pairing window opened (%ums)\n", (unsigned)timeout_ms);
    emit_json_str("discoverable", NULL, NULL);
}

static void close_pairing_window(void) {
    btstack_run_loop_remove_timer(&pair_window_timer);
    allow_new_pairing = 0;
    gap_discoverable_control(0);
}

// MARK: - HFP Packet Handler

static void hfp_packet_handler(uint8_t packet_type, uint16_t channel, uint8_t *event, uint16_t size) {
    (void)channel; (void)size;
    if (packet_type != HCI_EVENT_PACKET || hci_event_packet_get_type(event) != HCI_EVENT_HFP_META) return;

    uint8_t sub = hci_event_hfp_meta_get_subevent_code(event);
    switch (sub) {
        case HFP_SUBEVENT_SERVICE_LEVEL_CONNECTION_ESTABLISHED: {
            uint8_t st = hfp_subevent_service_level_connection_established_get_status(event);
            if (st == ERROR_CODE_SUCCESS) {
                hci_con_handle_t h = hfp_subevent_service_level_connection_established_get_acl_handle(event);
                bd_addr_t addr;
                hfp_subevent_service_level_connection_established_get_bd_addr(event, addr);
                // Security guard: reject unexpected unapproved devices when locked to a paired phone
                if (!allow_new_pairing && has_allowed_addr && memcmp(addr, allowed_addr, 6) != 0) {
                    fprintf(stderr, "[bt] SECURITY: rejected unauthorized HFP connection from %s\n", bd_addr_to_str(addr));
                    gap_disconnect(h);
                    emit_json_str("security_blocked", "addr", bd_addr_to_str(addr));
                    break;
                }
                acl_handle = h;
                memcpy(remote_addr, addr, 6);
                has_remote_addr = 1;
                memcpy(allowed_addr, addr, 6);
                has_allowed_addr = 1;
                is_ringing_now = 0;
                close_pairing_window();
                hfp_hf_activate_calling_line_notification(acl_handle);
                // Disable phone/AG-side EC/NR (AT+NREC=0) so macOS VoiceProcessingIO AEC
                // runs without a second echo canceller fighting in series.
                uint8_t nrec_st = hfp_hf_deactivate_echo_canceling_and_noise_reduction(acl_handle);
                fprintf(stderr, "[hfp] requested AT+NREC=0 (disable AG EC/NR): status=0x%02x\n", nrec_st);
                gap_remote_name_request(remote_addr, 0x00, 0x0000);
                emit_json_str("connected", "addr", bd_addr_to_str(remote_addr));
                btstack_run_loop_remove_timer(&pbap_auto_timer);
                btstack_run_loop_set_timer_handler(&pbap_auto_timer, pbap_auto_timer_cb);
                btstack_run_loop_set_timer(&pbap_auto_timer, 1500);
                btstack_run_loop_add_timer(&pbap_auto_timer);
            } else {
                emit_json_str("error", "message", "HFP connection failed");
            }
            break;
        }
        case HFP_SUBEVENT_SERVICE_LEVEL_CONNECTION_RELEASED:
            btstack_run_loop_remove_timer(&pbap_auto_timer);
            acl_handle = HCI_CON_HANDLE_INVALID;
            is_ringing_now = 0;
            if (sco_handle != HCI_CON_HANDLE_INVALID) {
                sco_handle = HCI_CON_HANDLE_INVALID;
                sco_stop_audio();
            }
            // Stay non-discoverable if we already have an authorized paired phone!
            if (!has_allowed_addr) {
                open_pairing_window(120000);
            } else {
                gap_discoverable_control(0);
            }
            emit_json_str("disconnected", NULL, NULL);
            break;

        case HFP_SUBEVENT_AUDIO_CONNECTION_ESTABLISHED: {
            uint8_t st = hfp_subevent_audio_connection_established_get_status(event);
            if (st == ERROR_CODE_SUCCESS) {
                sco_handle = hfp_subevent_audio_connection_established_get_sco_handle(event);
                uint8_t codec = hfp_subevent_audio_connection_established_get_negotiated_codec(event);
                sco_start_audio(codec);
            }
            break;
        }
        case HFP_SUBEVENT_AUDIO_CONNECTION_RELEASED:
            sco_handle = HCI_CON_HANDLE_INVALID;
            sco_stop_audio();
            break;

        case HFP_SUBEVENT_ECHO_CANCELING_AND_NOISE_REDUCTION_DEACTIVATE: {
            uint8_t st = hfp_subevent_echo_canceling_and_noise_reduction_deactivate_get_status(event);
            fprintf(stderr, "[hfp] AG EC/NR deactivate (AT+NREC=0) result: status=0x%02x (%s)\n",
                    st, st == ERROR_CODE_SUCCESS ? "OK" : "unsupported/rejected");
            break;
        }

        case HFP_SUBEVENT_START_RINGING:
        case HFP_SUBEVENT_RING:
            is_ringing_now = 1;
            emit_json_str("ring", "ringing", "true");
            break;

        case HFP_SUBEVENT_STOP_RINGING:
            is_ringing_now = 0;
            emit_json_str("ring", "ringing", "false");
            break;

        case HFP_SUBEVENT_CALLING_LINE_IDENTIFICATION_NOTIFICATION: {
            const char *num = (const char *)hfp_subevent_calling_line_identification_notification_get_number(event);
            const char *alpha = (const char *)hfp_subevent_calling_line_identification_notification_get_alpha(event);
            emit_json_str2("caller_id", "number", num ? num : "", "alpha", alpha ? alpha : "");
            break;
        }
        case HFP_SUBEVENT_CALL_ANSWERED:
            is_ringing_now = 0;
            emit_json_str("call_active", "active", "true");
            if (acl_handle != HCI_CON_HANDLE_INVALID) hfp_hf_query_current_call_status(acl_handle);
            break;

        case HFP_SUBEVENT_CALL_TERMINATED:
            is_ringing_now = 0;
            emit_json_str("call_active", "active", "false");
            break;

        case HFP_SUBEVENT_AG_INDICATOR_STATUS_CHANGED: {
            const char *name = (const char *)hfp_subevent_ag_indicator_status_changed_get_indicator_name(event);
            uint8_t val = hfp_subevent_ag_indicator_status_changed_get_indicator_status(event);
            if (name && (strcmp(name, "call") == 0 || strcmp(name, "callsetup") == 0)) {
                char vbuf[8];
                snprintf(vbuf, sizeof(vbuf), "%u", val);
                emit_json_str2("call_indicator", "name", name, "value", vbuf);
                if (strcmp(name, "callsetup") == 0 && val == 1) {
                    is_ringing_now = 1;
                } else if (strcmp(name, "callsetup") == 0 && val == 0) {
                    is_ringing_now = 0;
                }
                if (val > 0 && acl_handle != HCI_CON_HANDLE_INVALID) {
                    hfp_hf_query_current_call_status(acl_handle);
                }
            }
            break;
        }
        case HFP_SUBEVENT_ENHANCED_CALL_STATUS: {
            const char *num = (const char *)hfp_subevent_enhanced_call_status_get_bnip_number(event);
            if (num && num[0]) {
                emit_json_str2("caller_id", "number", num, "alpha", "");
            }
            break;
        }
        case HFP_SUBEVENT_COMPLETE: {
            uint8_t st = hfp_subevent_complete_get_status(event);
            if (st != ERROR_CODE_SUCCESS) {
                fprintf(stderr, "[hfp] command complete error status=0x%02x\n", st);
            }
            break;
        }
        default:
            break;
    }
}

// MARK: - HCI Packet Handler

static void hci_packet_handler(uint8_t packet_type, uint16_t channel, uint8_t *packet, uint16_t size) {
    (void)channel;
    if (packet_type == HCI_SCO_DATA_PACKET) {
        sco_receive_packet(packet, size);
        return;
    }
    if (packet_type != HCI_EVENT_PACKET) return;

    switch (hci_event_packet_get_type(packet)) {
        case BTSTACK_EVENT_STATE:
            if (btstack_event_state_get_state(packet) == HCI_STATE_WORKING) {
                bd_addr_t local_addr;
                gap_local_bd_addr(local_addr);
                // Start non-discoverable by default; Swift sends PAIR only if unpaired or user taps Pair New
                gap_discoverable_control(0);
                gap_connectable_control(1);
                emit_json_str("ready", "addr", bd_addr_to_str(local_addr));
            }
            break;

        case HCI_EVENT_SCO_CAN_SEND_NOW:
            sco_send_next_packet();
            break;

        case HCI_EVENT_REMOTE_NAME_REQUEST_COMPLETE: {
            uint8_t st = hci_event_remote_name_request_complete_get_status(packet);
            if (st == ERROR_CODE_SUCCESS) {
                const char *rname = (const char *)hci_event_remote_name_request_complete_get_remote_name(packet);
                if (rname && rname[0]) {
                    fprintf(stderr, "[bt] remote phone name: %s\n", rname);
                    emit_json_str("remote_name", "name", rname);
                }
            }
            break;
        }
        case HCI_EVENT_CONNECTION_COMPLETE: {
            uint8_t st = hci_event_connection_complete_get_status(packet);
            bd_addr_t addr;
            hci_event_connection_complete_get_bd_addr(packet, addr);
            fprintf(stderr, "[bt] connection complete: status=0x%02x addr=%s\n", st, bd_addr_to_str(addr));
            break;
        }
        case HCI_EVENT_DISCONNECTION_COMPLETE: {
            uint8_t reason = hci_event_disconnection_complete_get_reason(packet);
            fprintf(stderr, "[bt] disconnection complete: reason=0x%02x\n", reason);
            break;
        }
        case HCI_EVENT_SIMPLE_PAIRING_COMPLETE: {
            uint8_t st = hci_event_simple_pairing_complete_get_status(packet);
            has_pending_pair = 0;
            fprintf(stderr, "[bt] simple pairing complete: status=0x%02x\n", st);
            if (st != ERROR_CODE_SUCCESS) {
                emit_json_str("pair_cancelled", NULL, NULL);
            }
            break;
        }
        case HCI_EVENT_PIN_CODE_REQUEST: {
            bd_addr_t addr;
            hci_event_pin_code_request_get_bd_addr(packet, addr);
            fprintf(stderr, "[bt] SECURITY: rejecting legacy PIN pairing from %s\n", bd_addr_to_str(addr));
            gap_pin_code_negative(addr);
            break;
        }
        case HCI_EVENT_USER_CONFIRMATION_REQUEST: {
            bd_addr_t addr;
            hci_event_user_confirmation_request_get_bd_addr(packet, addr);
            uint32_t num = hci_event_user_confirmation_request_get_numeric_value(packet);
            if (!allow_new_pairing) {
                fprintf(stderr, "[bt] SECURITY: blocked unsolicited pairing request from %s (not in pairing mode)\n",
                        bd_addr_to_str(addr));
                gap_ssp_confirmation_negative(addr);
                emit_json_str("security_blocked", "addr", bd_addr_to_str(addr));
                break;
            }
            memcpy(pending_pair_addr, addr, 6);
            has_pending_pair = 1;
            char code_buf[16];
            snprintf(code_buf, sizeof(code_buf), "%06u", (unsigned)num);
            fprintf(stderr, "[bt] pairing confirmation required for %s (passkey %s)\n", bd_addr_to_str(addr), code_buf);
            // Request remote device name so the Mac approval prompt shows the phone's name too
            gap_remote_name_request(addr, 0x00, 0x0000);
            emit_json_str2("pair_request", "addr", bd_addr_to_str(addr), "passkey", code_buf);
            break;
        }
        default:
            break;
    }
}

// MARK: - Stdin Command Dispatch

static void handle_command(const char *line) {
    if (strcmp(line, "QUIT") == 0) {
        pbap_close_file();
        if (capture_active) capture_finish_session(0);
        if (sco_handle != HCI_CON_HANDLE_INVALID) sco_stop_audio();
        hci_power_control(HCI_POWER_OFF);
        exit(0);
    } else if (strcmp(line, "PAIR") == 0) {
        open_pairing_window(90000);
    } else if (strncmp(line, "PAIR_ACCEPT ", 12) == 0) {
        bd_addr_t target;
        if (sscanf_bd_addr(line + 12, target)) {
            has_pending_pair = 0;
            memcpy(allowed_addr, target, 6);
            has_allowed_addr = 1;
            fprintf(stderr, "[bt] user ACCEPTED pairing from %s\n", bd_addr_to_str(target));
            gap_ssp_confirmation_response(target);
        }
    } else if (strncmp(line, "PAIR_REJECT ", 12) == 0) {
        bd_addr_t target;
        if (sscanf_bd_addr(line + 12, target)) {
            has_pending_pair = 0;
            fprintf(stderr, "[bt] user REJECTED pairing from %s\n", bd_addr_to_str(target));
            gap_ssp_confirmation_negative(target);
            emit_json_str("pair_cancelled", NULL, NULL);
        }
    } else if (strncmp(line, "CONNECT ", 8) == 0) {
        bd_addr_t target;
        if (sscanf_bd_addr(line + 8, target)) {
            close_pairing_window();
            memcpy(remote_addr, target, sizeof(bd_addr_t));
            has_remote_addr = 1;
            memcpy(allowed_addr, target, sizeof(bd_addr_t));
            has_allowed_addr = 1;
            hfp_hf_establish_service_level_connection(target);
        }
    } else if (strcmp(line, "DISCONNECT") == 0) {
        if (acl_handle != HCI_CON_HANDLE_INVALID) {
            gap_disconnect(acl_handle);
        }
    } else if (strncmp(line, "FORGET ", 7) == 0) {
        bd_addr_t target;
        if (sscanf_bd_addr(line + 7, target)) {
            gap_drop_link_key_for_bd_addr(target);
        }
        if (acl_handle != HCI_CON_HANDLE_INVALID) {
            gap_disconnect(acl_handle);
        }
        has_remote_addr = 0;
        has_allowed_addr = 0;
        open_pairing_window(90000);
    } else if (strcmp(line, "SYNC_PBAP") == 0) {
        start_pbap_sync();
    } else if (strcmp(line, "ANSWER") == 0) {
        if (acl_handle != HCI_CON_HANDLE_INVALID) {
            uint8_t st = hfp_hf_answer_incoming_call(acl_handle);
            fprintf(stderr, "[hfp] ANSWER -> acl=0x%04x status=0x%02x\n", acl_handle, st);
        }
    } else if (strcmp(line, "HANGUP") == 0) {
        if (acl_handle != HCI_CON_HANDLE_INVALID) {
            is_ringing_now = 0;
            // AT+CHUP unconditionally declines incoming, cancels outgoing, and ends active calls
            uint8_t st = hfp_hf_terminate_call(acl_handle);
            fprintf(stderr, "[hfp] HANGUP -> AT+CHUP acl=0x%04x sco=0x%04x status=0x%02x\n",
                    acl_handle, sco_handle, st);
        } else {
            fprintf(stderr, "[hfp] HANGUP ignored: no active ACL handle\n");
        }
    } else if (strncmp(line, "DIAL ", 5) == 0) {
        if (acl_handle != HCI_CON_HANDLE_INVALID) {
            char num[64];
            strncpy(num, line + 5, sizeof(num) - 1);
            num[sizeof(num) - 1] = 0;
            uint8_t st = hfp_hf_dial_number(acl_handle, num);
            fprintf(stderr, "[hfp] DIAL %s -> acl=0x%04x status=0x%02x\n", num, acl_handle, st);
        }
    } else if (strncmp(line, "DTMF ", 5) == 0 && line[5] != '\0') {
        if (acl_handle != HCI_CON_HANDLE_INVALID) {
            hfp_hf_send_dtmf_code(acl_handle, line[5]);
        }
    } else if (strcmp(line, "CAPTURE_ON") == 0) {
        capture_enabled = 1;
        fprintf(stderr, "[capture] opt-in call capture enabled\n");
        if (sco_handle != HCI_CON_HANDLE_INVALID && !capture_active) {
            capture_begin_session(negotiated_codec == HFP_CODEC_MSBC ? 16000 : 8000);
        }
    } else if (strcmp(line, "CAPTURE_OFF") == 0) {
        capture_enabled = 0;
        fprintf(stderr, "[capture] opt-in call capture disabled\n");
        if (capture_active) {
            capture_finish_session(0);
        }
    }
}

static void stdin_handler(btstack_data_source_t *ds, btstack_data_source_callback_type_t type) {
    (void)ds; (void)type;
    char ch;
    while (read(STDIN_FILENO, &ch, 1) == 1) {
        if (ch == '\n' || ch == '\r') {
            stdin_line[stdin_pos] = '\0';
            if (stdin_pos > 0) handle_command(stdin_line);
            stdin_pos = 0;
        } else if (stdin_pos + 1 < sizeof(stdin_line)) {
            stdin_line[stdin_pos++] = ch;
        }
    }
}

static void on_signal(int sig) {
    (void)sig;
    pbap_close_file();
    if (capture_active) capture_finish_session(0);
    if (sco_handle != HCI_CON_HANDLE_INVALID) sco_stop_audio();
    hci_power_control(HCI_POWER_OFF);
    _exit(0);
}

int main(void) {
    signal(SIGINT, on_signal);
    signal(SIGTERM, on_signal);
    setvbuf(stdout, NULL, _IOLBF, 0);

    btstack_memory_init();
    btstack_run_loop_init(btstack_run_loop_posix_get_instance());

    const char *home = getenv("HOME");
    char db_dir[512], db_path[560];
    snprintf(db_dir, sizeof(db_dir), "%s/Library/Application Support/PhoneHeadset", home ? home : "/tmp");
    mkdir(db_dir, 0700);
    snprintf(db_path, sizeof(db_path), "%s/bt_keys.tlv", db_dir);
    snprintf(capture_dir, sizeof(capture_dir), "%s/.capture_tmp", db_dir);

    snprintf(cache_dir, sizeof(cache_dir), "%s/Library/Caches/PhoneHeadset", home ? home : "/tmp");
    mkdir(cache_dir, 0700);
    snprintf(contacts_vcf_path, sizeof(contacts_vcf_path), "%s/pb.vcf", cache_dir);
    snprintf(contacts_tmp_path, sizeof(contacts_tmp_path), "%s/pb.vcf.tmp", cache_dir);
    snprintf(recents_vcf_path, sizeof(recents_vcf_path), "%s/cch.vcf", cache_dir);
    snprintf(recents_tmp_path, sizeof(recents_tmp_path), "%s/cch.vcf.tmp", cache_dir);

    const btstack_tlv_t *tlv = btstack_tlv_posix_init_instance(&tlv_ctx, db_path);
    btstack_tlv_set_instance(tlv, &tlv_ctx);
    const btstack_link_key_db_t *lk_db = btstack_link_key_db_tlv_get_instance(tlv, &tlv_ctx);

    hci_init(skywalk_transport_instance(), NULL);
    hci_set_link_key_db(lk_db);
    hci_set_sco_voice_setting(0x0060); // Linear PCM / transparent air coding for mSBC & CVSD

    // Register HFP Hands-Free + PBAP Client with MITM-protected 6-digit Numeric Comparison
    gap_set_local_name("PhoneHeadset");
    gap_set_class_of_device(0x200408);
    gap_ssp_set_io_capability(SSP_IO_CAPABILITY_DISPLAY_YES_NO);
    gap_ssp_set_authentication_requirement(SSP_IO_AUTHREQ_MITM_PROTECTION_REQUIRED_GENERAL_BONDING);
    gap_ssp_set_auto_accept(0);
    gap_set_bondable_mode(1);

    l2cap_init();
    rfcomm_init();
    sdp_init();
    goep_client_init();
    pbap_client_init();

    static const uint8_t codecs[] = { HFP_CODEC_CVSD, HFP_CODEC_MSBC };
    uint32_t hf_features =
        (1 << HFP_HFSF_ESCO_S4) |
        (1 << HFP_HFSF_EC_NR_FUNCTION) |
        (1 << HFP_HFSF_CLI_PRESENTATION_CAPABILITY) |
        (1 << HFP_HFSF_REMOTE_VOLUME_CONTROL) |
        (1 << HFP_HFSF_ENHANCED_CALL_STATUS) |
        (1 << HFP_HFSF_CODEC_NEGOTIATION);

    hfp_hf_init(RFCOMM_CHANNEL_HFP);
    hfp_hf_init_codecs(sizeof(codecs), codecs);
    hfp_hf_init_supported_features(hf_features);
    hfp_hf_register_packet_handler(hfp_packet_handler);

    memset(hfp_service_buffer, 0, sizeof(hfp_service_buffer));
    hfp_hf_create_sdp_record_with_codecs(
        hfp_service_buffer, sdp_create_service_record_handle(),
        RFCOMM_CHANNEL_HFP, "PhoneHeadset", hf_features, sizeof(codecs), codecs
    );
    sdp_register_service(hfp_service_buffer);

    memset(pbap_service_buffer, 0, sizeof(pbap_service_buffer));
    pbap_client_create_sdp_record(
        pbap_service_buffer, sdp_create_service_record_handle(), "PhoneHeadset Contacts"
    );
    sdp_register_service(pbap_service_buffer);

    hci_cb_reg.callback = &hci_packet_handler;
    hci_add_event_handler(&hci_cb_reg);
    hci_register_sco_packet_handler(&hci_packet_handler);

    int flags = fcntl(STDIN_FILENO, F_GETFL, 0);
    fcntl(STDIN_FILENO, F_SETFL, flags | O_NONBLOCK);
    btstack_run_loop_set_data_source_fd(&stdin_ds, STDIN_FILENO);
    btstack_run_loop_enable_data_source_callbacks(&stdin_ds, DATA_SOURCE_CALLBACK_READ);
    btstack_run_loop_set_data_source_handler(&stdin_ds, stdin_handler);
    btstack_run_loop_add_data_source(&stdin_ds);

    hci_power_control(HCI_POWER_ON);
    btstack_run_loop_execute();
    return 0;
}
