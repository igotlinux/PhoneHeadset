// skywalk_transport.c — Clean-room BTstack HCI transport over macOS Skywalk os_channel
// Uses public XNU os_channel ABI (bsd/skywalk/channel/os_channel.h) resolved from libSystem.
// Requires macOS system Bluetooth to be switched OFF so HCI/ACL/SCO channels are free.

#include "skywalk_transport.h"

#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOKitLib.h>
#include <dlfcn.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <uuid/uuid.h>

#include "btstack_run_loop.h"
#include "btstack_util.h"
#include "hci.h"

// Skywalk channel types & sync modes (from XNU bsd/skywalk/channel/os_channel.h)
typedef void *os_channel_t;
typedef void *os_ring_t;
typedef const void *os_slot_t;

typedef struct {
    uint16_t sp_flags;
    uint16_t sp_len;
    uint32_t sp_idx;
    uint64_t sp_ext_ptr;
    uint64_t sp_buf_ptr;
    uint64_t sp_mdata_ptr;
    uint32_t sp_reserved[8];
} os_slot_prop_t;

_Static_assert(sizeof(os_slot_prop_t) == 64, "os_slot_prop_t must be 64 bytes");

enum {
    SK_RING_FIRST_TX = 0,
    SK_RING_FIRST_RX = 2,
    SK_SYNC_TX = 0,
    SK_SYNC_RX = 1,
};

// Dynamically loaded libSystem Skywalk symbols
static os_channel_t (*fn_channel_create)(const uuid_t, uint32_t);
static void (*fn_channel_destroy)(os_channel_t);
static uint32_t (*fn_channel_ring_id)(os_channel_t, int);
static os_ring_t (*fn_channel_tx_ring)(os_channel_t, uint32_t);
static os_ring_t (*fn_channel_rx_ring)(os_channel_t, uint32_t);
static int (*fn_channel_sync)(os_channel_t, int);
static os_slot_t (*fn_channel_get_next_slot)(os_ring_t, os_slot_t, os_slot_prop_t *);
static int (*fn_channel_advance_slot)(os_ring_t, os_slot_t);
static void (*fn_channel_set_slot_properties)(os_ring_t, os_slot_t, const os_slot_prop_t *);
static uint32_t (*fn_channel_available_slot_count)(os_ring_t);
static uint64_t (*fn_channel_slot_get_packet)(os_ring_t, os_slot_t);
static void *(*fn_packet_get_next_buflet)(uint64_t, void *);
static void *(*fn_buflet_get_object_address)(void *);
static uint32_t (*fn_buflet_get_data_limit)(void *);
static int (*fn_buflet_set_data_length)(void *, uint32_t);
static int (*fn_packet_finalize)(uint64_t);

typedef struct {
    const char *proto;
    uint8_t hci_type;
    os_channel_t ch;
    os_ring_t rx;
    os_ring_t tx;
} sw_pipe_t;

static sw_pipe_t pipes[3] = {
    { "hci", HCI_EVENT_PACKET,    NULL, NULL, NULL },
    { "acl", HCI_ACL_DATA_PACKET, NULL, NULL, NULL },
    { "sco", HCI_SCO_DATA_PACKET, NULL, NULL, NULL },
};

static void (*rx_handler)(uint8_t packet_type, uint8_t *packet, uint16_t size);
static btstack_timer_source_t poll_timer;
static int is_open = 0;
static int pending_tx_sent = 0;
static uint8_t rx_buf[HCI_INCOMING_PRE_BUFFER_SIZE + 4096];

static int load_skywalk_symbols(void) {
    if (fn_channel_create) return 0;
#define LOAD_SYM(var, name) do { \
    var = dlsym(RTLD_DEFAULT, name); \
    if (!var) { fprintf(stderr, "[skywalk] missing symbol: %s\n", name); return -1; } \
} while (0)
    LOAD_SYM(fn_channel_create, "os_channel_create");
    LOAD_SYM(fn_channel_destroy, "os_channel_destroy");
    LOAD_SYM(fn_channel_ring_id, "os_channel_ring_id");
    LOAD_SYM(fn_channel_tx_ring, "os_channel_tx_ring");
    LOAD_SYM(fn_channel_rx_ring, "os_channel_rx_ring");
    LOAD_SYM(fn_channel_sync, "os_channel_sync");
    LOAD_SYM(fn_channel_get_next_slot, "os_channel_get_next_slot");
    LOAD_SYM(fn_channel_advance_slot, "os_channel_advance_slot");
    LOAD_SYM(fn_channel_set_slot_properties, "os_channel_set_slot_properties");
    LOAD_SYM(fn_channel_available_slot_count, "os_channel_available_slot_count");
    LOAD_SYM(fn_channel_slot_get_packet, "os_channel_slot_get_packet");
    LOAD_SYM(fn_packet_get_next_buflet, "os_packet_get_next_buflet");
    LOAD_SYM(fn_buflet_get_object_address, "os_buflet_get_object_address");
    LOAD_SYM(fn_buflet_get_data_limit, "os_buflet_get_data_limit");
    LOAD_SYM(fn_buflet_set_data_length, "os_buflet_set_data_length");
    LOAD_SYM(fn_packet_finalize, "os_packet_finalize");
#undef LOAD_SYM
    return 0;
}

static int find_nexus_uuid_for_protocol(const char *wanted_proto, uuid_t out_uuid) {
    io_iterator_t iter = 0;
    kern_return_t kr = IOServiceGetMatchingServices(
        kIOMainPortDefault,
        IOServiceMatching("AppleConvergedIPCRTIInterface"),
        &iter
    );
    if (kr != KERN_SUCCESS) return -1;

    int found = -1;
    io_object_t obj;
    while ((obj = IOIteratorNext(iter)) != 0) {
        CFTypeRef protoRef = IORegistryEntryCreateCFProperty(obj, CFSTR("ACIPCInterfaceProtocol"), kCFAllocatorDefault, 0);
        int match = 0;
        if (protoRef && CFGetTypeID(protoRef) == CFStringGetTypeID()) {
            char buf[32] = {0};
            if (CFStringGetCString((CFStringRef)protoRef, buf, sizeof(buf), kCFStringEncodingUTF8)) {
                match = (strcmp(buf, wanted_proto) == 0);
            }
        }
        if (protoRef) CFRelease(protoRef);

        if (match) {
            // Walk children down to IOSkywalkKernelPipeBSDClient and read IOSkywalkNexusUUID
            io_iterator_t childIter = 0;
            if (IORegistryEntryCreateIterator(obj, kIOServicePlane, kIORegistryIterateRecursively, &childIter) == KERN_SUCCESS) {
                io_object_t child;
                while ((child = IOIteratorNext(childIter)) != 0) {
                    CFTypeRef uuidRef = IORegistryEntryCreateCFProperty(child, CFSTR("IOSkywalkNexusUUID"), kCFAllocatorDefault, 0);
                    if (uuidRef && CFGetTypeID(uuidRef) == CFStringGetTypeID()) {
                        char ustr[64] = {0};
                        if (CFStringGetCString((CFStringRef)uuidRef, ustr, sizeof(ustr), kCFStringEncodingUTF8)) {
                            if (uuid_parse(ustr, out_uuid) == 0) {
                                found = 0;
                            }
                        }
                    }
                    if (uuidRef) CFRelease(uuidRef);
                    IOObjectRelease(child);
                    if (found == 0) break;
                }
                IOObjectRelease(childIter);
            }
        }
        IOObjectRelease(obj);
        if (found == 0) break;
    }
    IOObjectRelease(iter);
    return found;
}

static void deliver_rx_packet(uint8_t hci_type, uint8_t *buf, uint16_t len) {
    // Apple/Broadcom controllers over Skywalk report sco_num=1 and do not emit
    // HCI_EVENT_NUMBER_OF_COMPLETED_PACKETS for SCO handles. Masking
    // Write_Synchronous_Flow_Control_Enable (octet 10, bit 4) in Read_Local_Supported_Commands
    // keeps BTstack in implicit RX-paced SCO flow control so SCO TX never stalls at tx=1.
    if (hci_type == HCI_EVENT_PACKET && len >= 17 &&
        buf[0] == 0x0E && buf[3] == 0x02 && buf[4] == 0x10 && buf[5] == 0x00) {
        buf[6 + 10] &= (uint8_t)~(1u << 4);
    }
    if (rx_handler) {
        rx_handler(hci_type, buf, len);
    }
}

static void drain_rx_pipe(int idx) {
    sw_pipe_t *p = &pipes[idx];
    if (!p->ch || !p->rx) return;

    fn_channel_sync(p->ch, SK_SYNC_RX);
    uint32_t avail = fn_channel_available_slot_count(p->rx);
    if (avail == 0) return;

    os_slot_t slot = NULL;
    os_slot_t last_slot = NULL;
    os_slot_prop_t prop;
    memset(&prop, 0, sizeof(prop));

    while ((slot = fn_channel_get_next_slot(p->rx, slot, &prop)) != NULL) {
        last_slot = slot;
        uint64_t pkt = fn_channel_slot_get_packet(p->rx, slot);
        if (pkt) {
            void *buflet = fn_packet_get_next_buflet(pkt, NULL);
            if (buflet) {
                void *addr = fn_buflet_get_object_address(buflet);
                uint16_t len = prop.sp_len;
                if (addr && len > 0 && len <= 4096) {
                    memcpy(rx_buf + HCI_INCOMING_PRE_BUFFER_SIZE, addr, len);
                    deliver_rx_packet(p->hci_type, rx_buf + HCI_INCOMING_PRE_BUFFER_SIZE, len);
                }
            }
        } else if (prop.sp_buf_ptr && prop.sp_len > 0 && prop.sp_len <= 4096) {
            memcpy(rx_buf + HCI_INCOMING_PRE_BUFFER_SIZE, (void *)(uintptr_t)prop.sp_buf_ptr, prop.sp_len);
            deliver_rx_packet(p->hci_type, rx_buf + HCI_INCOMING_PRE_BUFFER_SIZE, prop.sp_len);
        }
    }

    if (last_slot) {
        fn_channel_advance_slot(p->rx, last_slot);
        fn_channel_sync(p->ch, SK_SYNC_RX);
    }
}

static void poll_callback(btstack_timer_source_t *ts) {
    if (!is_open) return;
    if (pending_tx_sent) {
        pending_tx_sent = 0;
        static uint8_t sent_event[2] = { HCI_EVENT_TRANSPORT_PACKET_SENT, 0 };
        if (rx_handler) {
            rx_handler(HCI_EVENT_PACKET, sent_event, sizeof(sent_event));
        }
    }
    for (int i = 0; i < 3; i++) {
        drain_rx_pipe(i);
    }
    btstack_run_loop_set_timer(ts, 2); // 2ms poll for smooth low-latency SCO audio
    btstack_run_loop_add_timer(ts);
}

static int sw_open(void) {
    if (is_open) return 0;
    if (load_skywalk_symbols() != 0) return -1;

    for (int i = 0; i < 3; i++) {
        uuid_t u;
        if (find_nexus_uuid_for_protocol(pipes[i].proto, u) != 0) {
            fprintf(stderr, "[skywalk] could not find nexus UUID for protocol '%s'\n", pipes[i].proto);
            goto fail;
        }
        os_channel_t ch = fn_channel_create(u, 0);
        if (!ch) {
            fprintf(stderr, "[skywalk] os_channel_create failed for '%s' (errno=%d — is macOS Bluetooth turned OFF?)\n",
                    pipes[i].proto, errno);
            goto fail;
        }
        uint32_t rx_id = fn_channel_ring_id(ch, SK_RING_FIRST_RX);
        uint32_t tx_id = fn_channel_ring_id(ch, SK_RING_FIRST_TX);
        pipes[i].ch = ch;
        pipes[i].rx = fn_channel_rx_ring(ch, rx_id);
        pipes[i].tx = fn_channel_tx_ring(ch, tx_id);
        if (!pipes[i].rx || !pipes[i].tx) {
            fprintf(stderr, "[skywalk] failed to map rx/tx rings for '%s'\n", pipes[i].proto);
            goto fail;
        }
        fprintf(stderr, "[skywalk] opened '%s' channel cleanly\n", pipes[i].proto);
    }

    is_open = 1;
    btstack_run_loop_set_timer_handler(&poll_timer, poll_callback);
    btstack_run_loop_set_timer(&poll_timer, 2);
    btstack_run_loop_add_timer(&poll_timer);
    return 0;

fail:
    for (int i = 0; i < 3; i++) {
        if (pipes[i].ch) {
            fn_channel_destroy(pipes[i].ch);
            pipes[i].ch = NULL;
            pipes[i].rx = NULL;
            pipes[i].tx = NULL;
        }
    }
    return -1;
}

static int sw_close(void) {
    if (!is_open) return 0;
    is_open = 0;
    btstack_run_loop_remove_timer(&poll_timer);
    for (int i = 0; i < 3; i++) {
        if (pipes[i].ch) {
            fn_channel_destroy(pipes[i].ch);
            pipes[i].ch = NULL;
            pipes[i].rx = NULL;
            pipes[i].tx = NULL;
        }
    }
    return 0;
}

static void sw_register_packet_handler(void (*handler)(uint8_t packet_type, uint8_t *packet, uint16_t size)) {
    rx_handler = handler;
}

static int sw_can_send_now(uint8_t packet_type) {
    if (!is_open) return 0;
    int idx = (packet_type == HCI_COMMAND_DATA_PACKET) ? 0 :
              (packet_type == HCI_ACL_DATA_PACKET)     ? 1 :
              (packet_type == HCI_SCO_DATA_PACKET)     ? 2 : -1;
    if (idx < 0 || !pipes[idx].tx) return 0;
    fn_channel_sync(pipes[idx].ch, SK_SYNC_TX);
    return fn_channel_available_slot_count(pipes[idx].tx) > 0;
}

static int sw_send_packet(uint8_t packet_type, uint8_t *packet, int size) {
    if (!is_open || size <= 0) return -1;
    int idx = (packet_type == HCI_COMMAND_DATA_PACKET) ? 0 :
              (packet_type == HCI_ACL_DATA_PACKET)     ? 1 :
              (packet_type == HCI_SCO_DATA_PACKET)     ? 2 : -1;
    if (idx < 0 || !pipes[idx].tx) return -1;

    sw_pipe_t *p = &pipes[idx];
    os_slot_prop_t prop;
    memset(&prop, 0, sizeof(prop));
    os_slot_t slot = fn_channel_get_next_slot(p->tx, NULL, &prop);
    if (!slot) {
        fn_channel_sync(p->ch, SK_SYNC_TX);
        slot = fn_channel_get_next_slot(p->tx, NULL, &prop);
        if (!slot) return -1;
    }

    uint64_t pkt = fn_channel_slot_get_packet(p->tx, slot);
    if (pkt) {
        void *buflet = fn_packet_get_next_buflet(pkt, NULL);
        if (!buflet) {
            if (idx == 2) fprintf(stderr, "[skywalk] sco tx: no buflet\n");
            return -1;
        }
        void *addr = fn_buflet_get_object_address(buflet);
        uint32_t limit = fn_buflet_get_data_limit(buflet);
        if (!addr || (uint32_t)size > limit) {
            if (idx == 2) fprintf(stderr, "[skywalk] sco tx: size=%d > limit=%u\n", size, limit);
            return -1;
        }
        memcpy(addr, packet, (size_t)size);
        fn_buflet_set_data_length(buflet, (uint32_t)size);
        fn_packet_finalize(pkt);
    } else if (prop.sp_buf_ptr) {
        memcpy((void *)(uintptr_t)prop.sp_buf_ptr, packet, (size_t)size);
        prop.sp_len = (uint16_t)size;
        fn_channel_set_slot_properties(p->tx, slot, &prop);
    } else {
        if (idx == 2) fprintf(stderr, "[skywalk] sco tx: no pkt and no sp_buf_ptr\n");
        return -1;
    }

    fn_channel_advance_slot(p->tx, slot);
    fn_channel_sync(p->ch, SK_SYNC_TX);

    // Deliver PACKET_SENT asynchronously on the next run-loop tick (never re-entrantly!)
    pending_tx_sent = 1;
    return 0;
}

static void sw_init(const void *config) {
    (void)config;
}

static const hci_transport_t skywalk_transport = {
    "skywalk",
    &sw_init,
    &sw_open,
    &sw_close,
    &sw_register_packet_handler,
    &sw_can_send_now,
    &sw_send_packet,
    NULL,
    NULL,
    NULL,
};

const hci_transport_t *skywalk_transport_instance(void) {
    return &skywalk_transport;
}
