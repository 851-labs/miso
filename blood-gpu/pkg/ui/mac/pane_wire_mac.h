// What an app in a pane and the window around it say to each other, as Mach messages. Included by shell_mac.m.
//
// The app is a process of its own that draws into surfaces on the GPU. A message carries the right to look at one,
// so no pixel is copied. guest_mac.inc is the app's end and panes_mac.inc the window's.
#pragma once
#include <mach/mach.h>

enum { PANE_VERSION = 1, PANE_BYTES = 60 * 1024, PANE_QUEUE = 1024 };

typedef enum PaneKind {
    // The window to the app.
    PANE_EVENT = 1,    // A HostEvent, and the text of a commit or of marked text.
    PANE_SIZE,         // Points in a and b, pixels for a point in f.
    PANE_LOOK,         // Bits of PaneLook in a.
    PANE_TICK,         // A refresh of the display, which shows at f seconds. a refreshes come in a second.
    PANE_TOOK,         // The surface a is shown or was passed over.
    PANE_COVERED,      // Whether nobody can see the pane, in a.
    PANE_CLOSE,
    // The app to the window.
    PANE_HELLO = 64,   // The right to send to the app.
    PANE_FRAME,        // A finished picture: surface a, b by c pixels, and the right to it.
    PANE_WANTS_TICKS,  // Whether something moves, in a.
    PANE_TITLE,
    PANE_CURSOR,
    PANE_CARET,        // A UiImeCursor.
    PANE_SPOTS,        // UiTextSpots.
    PANE_POPUP,        // A menu of token a and style b, at the rectangle that comes before its bytes.
    PANE_ASK,          // A question of kind a and token b.
    PANE_ANSWER,       // The window to the app: the files that were chosen, for token a.
    PANE_BYE,          // The app closed its window.
    PANE_OWN_KEYS = 96,  // The Command chords that it answers before its menus do.
    // Drags, see pane_drops_mac.inc.
    PANE_DRAG,         // The window to the app: phase a of the visit b, how in c, at the place of the event, and the name of the board.
    PANE_TAKES,        // The app to the window: how it takes the visit b, in a.
    PANE_ARRIVAL,      // The window to the app: promised files, phase a of the number b.
    PANE_LEND_FILES,   // The app to the window: a drag of files with the number a.
    PANE_LEND_ONE,     // The app to the window: a drag of a picture or text.
    PANE_LENT_END,     // The window to the app: how the drag a ended, in b.
    // What VoiceOver knows, see pane_access_mac.inc.
    PANE_ACCESS,       // The app to the window: what changed in its tree.
    PANE_ANNOUNCE,     // The app to the window: words to say, politely if a is set.
} PaneKind;

typedef enum PaneLook { PANE_LOOK_DARK = 1, PANE_LOOK_KEY = 2, PANE_LOOK_ACTIVE = 4, PANE_LOOK_BOARD = 8 } PaneLook;

typedef struct PaneSays {
    uint32_t kind, len;
    int64_t a, b, c;
    double f;
    HostEvent event;
} PaneSays;

typedef struct PaneHead {
    mach_msg_header_t mach;
    mach_msg_body_t body;
    mach_msg_port_descriptor_t port;
    PaneSays says;
} PaneHead;

typedef struct PaneMessage {
    PaneHead head;
    uint8_t bytes[PANE_BYTES];
    mach_msg_max_trailer_t trailer;
} PaneMessage;

// Takes over the right `carried`. Waits no longer than `wait_ms` for a receiver that is behind.
static bool pane_send(mach_port_t to, PaneSays says, const void *bytes, size_t len, mach_port_t carried, uint32_t wait_ms) {
    bool ok = false;
    if (to != MACH_PORT_NULL && len <= PANE_BYTES) {
        struct { PaneHead head; uint8_t bytes[]; } *m;
        size_t size = (sizeof *m + len + 3u) & ~(size_t)3u;
        uint8_t small[1024] __attribute__((aligned(8))) = { 0 };
        m = size <= sizeof small ? (void *)small : calloc(1, size);
        if (m) {
            says.len = (uint32_t)len;
            m->head = (PaneHead){
                .mach = {
                    .msgh_bits = MACH_MSGH_BITS_SET(MACH_MSG_TYPE_COPY_SEND, 0, 0, MACH_MSGH_BITS_COMPLEX),
                    .msgh_size = (mach_msg_size_t)size, .msgh_remote_port = to, .msgh_id = PANE_VERSION,
                },
                .body = { .msgh_descriptor_count = 1 },
                .port = { .name = carried, .disposition = MACH_MSG_TYPE_COPY_SEND, .type = MACH_MSG_PORT_DESCRIPTOR },
                .says = says,
            };
            if (len) memcpy(m->bytes, bytes, len);
            kern_return_t kr = mach_msg(&m->head.mach, MACH_SEND_MSG | MACH_SEND_TIMEOUT, (mach_msg_size_t)size, 0, MACH_PORT_NULL, wait_ms, MACH_PORT_NULL);
            ok = kr == KERN_SUCCESS;
            // The kernel may have taken in part of a message that it then couldn't send.
            if (kr == MACH_SEND_TIMED_OUT || kr == MACH_SEND_INTERRUPTED) mach_msg_destroy(&m->head.mach);
            if ((void *)m != (void *)small) free(m);
        }
    }
    if (carried != MACH_PORT_NULL) (void)mach_port_deallocate(mach_task_self(), carried);
    return ok;
}

// The next message that waits, whole and of our making. Whoever sent anything else is not listened to.
// The right in head.port.name belongs to the caller.
static bool pane_receive(mach_port_t from, PaneMessage *m) {
    for (;;) {
        kern_return_t kr = mach_msg(&m->head.mach, MACH_RCV_MSG | MACH_RCV_TIMEOUT, 0, sizeof *m, from, 0, MACH_PORT_NULL);
        if (kr == MACH_RCV_TOO_LARGE) continue;
        if (kr != KERN_SUCCESS) return false;
        const PaneHead *h = &m->head;
        size_t size = h->mach.msgh_size;
        bool whole = (h->mach.msgh_bits & MACH_MSGH_BITS_COMPLEX) && h->mach.msgh_id == PANE_VERSION && size >= sizeof *h
            && h->body.msgh_descriptor_count == 1 && h->port.type == MACH_MSG_PORT_DESCRIPTOR
            && (h->port.name == MACH_PORT_NULL || h->port.disposition == MACH_MSG_TYPE_PORT_SEND)
            && h->says.len <= size - sizeof *h;
        if (whole) return true;
        mach_msg_destroy(&m->head.mach);
    }
}

// A port to be written to, with room for a burst of events.
static mach_port_t pane_inbox(void) {
    mach_port_t port = MACH_PORT_NULL;
    if (mach_port_allocate(mach_task_self(), MACH_PORT_RIGHT_RECEIVE, &port) != KERN_SUCCESS) return MACH_PORT_NULL;
    mach_port_limits_t room = { .mpl_qlimit = PANE_QUEUE };
    (void)mach_port_set_attributes(mach_task_self(), port, MACH_PORT_LIMITS_INFO, (mach_port_info_t)&room, MACH_PORT_LIMITS_INFO_COUNT);
    (void)mach_port_insert_right(mach_task_self(), port, port, MACH_MSG_TYPE_MAKE_SEND);
    return port;
}

static void pane_forget(mach_port_t port) {
    if (port != MACH_PORT_NULL) (void)mach_port_deallocate(mach_task_self(), port);
}

static void pane_close_inbox(mach_port_t port) {
    if (port == MACH_PORT_NULL) return;
    (void)mach_port_mod_refs(mach_task_self(), port, MACH_PORT_RIGHT_RECEIVE, -1);
    pane_forget(port);
}
