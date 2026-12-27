// The first window of an app that was started for a pane: no window at all. Included by shell_mac.m.
//
// The app runs the loop of a windowed one. Its frames go to the window of the process that started it, and events,
// size and looks come from there (pane_wire_mac.h). Windows that the app opens beside the first are its own.

typedef struct Guest {
    mach_port_t to_window, inbox;
    dispatch_source_t heard, gone;
    uint64_t shell;
    uint32_t w, h, look;
    double scale, hz, shows_at;
    bool taken;    // Its pane has been given to a window.
    bool missed;   // No surface was free for a frame.
    bool closing;
} Guest;

static Guest g_guest;
static NSPasteboard *g_private_board;  // drag_mac.inc

static bool guest_say(PaneSays says, const void *bytes, size_t len) {
    return pane_send(g_guest.to_window, says, bytes, len, MACH_PORT_NULL, 1000u);
}

// Whether this process was started for a pane that no window of it has. MISO_PANE holds the size, the scale and the
// look, so that the first frame is right. Neither it nor the port reaches what the app starts itself.
static bool guest_waits(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        const char *given = getenv("MISO_PANE");
        unsigned w = 0, h = 0, look = 0;
        double scale = 0;
        bool read = given && sscanf(given, "%u %u %lf %u", &w, &h, &scale, &look) == 4 && w > 0 && h > 0 && w <= 16384 && h <= 16384
            && isfinite(scale) && scale >= 1.0 && scale <= 4.0;
        unsetenv("MISO_PANE");
        const char *board = getenv("MISO_PANE_BOARD");
        if (read && board) g_private_board = [NSPasteboard pasteboardWithName:@(board)];
        unsetenv("MISO_PANE_BOARD");
        if (!read) return;
        mach_port_array_t ports = NULL;
        mach_msg_type_number_t count = 0;
        if (mach_ports_lookup(mach_task_self(), &ports, &count) != KERN_SUCCESS) return;
        if (count > 0) g_guest.to_window = ports[0];
        for (mach_msg_type_number_t i = 1; i < count; i++) pane_forget(ports[i]);
        (void)vm_deallocate(mach_task_self(), (vm_address_t)ports, count * sizeof *ports);
        (void)mach_ports_register(mach_task_self(), NULL, 0);
        g_guest.w = w; g_guest.h = h; g_guest.scale = scale; g_guest.look = look; g_guest.hz = 60.0;
    });
    return g_guest.to_window != MACH_PORT_NULL && !g_guest.taken;
}

// The window is gone, so nobody can see the app. It gets the chance to save.
static void guest_lost(void) {
    if (g_guest.closing) return;
    g_guest.closing = true;
    BORROW_SHELL(s, g_guest.shell);
    if (s) inbox_push_quit(s);
    post_wakeup_event();
}

static void guest_text(MacShell *s, HostEvent ev, const uint8_t *bytes, size_t len) {
    pthread_mutex_lock(&s->mu);
    if (ev.kind == UI_EV_COMMIT) {
        ev.a = (int32_t)ui_ime_commit_queue_push(&s->ime_commits, bytes, len);
        if (ev.a > 0 && !inbox_push_locked(s, ev)) ui_ime_commit_queue_unpush(&s->ime_commits);
    } else {
        size_t n = ui_utf8_clamp(bytes, len, UI_IME_BUF_CAP - 1u);
        if (n) memcpy(s->ime_preedit, bytes, n);
        s->ime_preedit[n] = '\0';
        s->ime_preedit_len = (uint32_t)n;
        s->ime_preedit_sel_start = (uint32_t)MAX(ev.a, 0);
        s->ime_preedit_sel_end = (uint32_t)MAX(ev.b, 0);
        ev.mods = (uint32_t)n;
        inbox_drop_stale_preedit_locked(s);
        (void)inbox_push_locked(s, ev);
    }
    pthread_mutex_unlock(&s->mu);
}

static void guest_resize(MacShell *s, uint32_t w, uint32_t h, double scale) {
    if (w == 0u || h == 0u || w > 16384u || h > 16384u || !(scale >= 1.0 && scale <= 4.0)) return;
    s->w_pt = w;
    s->h_pt = h;
    s->scale = (float)scale;
    ui_metal_resize(s->metal, w, h, s->scale * s->ui_scale);
    shell_record_ev_size(s, (int32_t)(w * 16u), (int32_t)(h * 16u));
    (void)inbox_push(s, (HostEvent){ .kind = UI_INBOX_EV_RESIZE, .a = (int32_t)(w * 16u), .b = (int32_t)(h * 16u), .t_ns = shell_now_ns(s) });
}

static void guest_repaint(MacShell *s) {
    pthread_mutex_lock(&s->mu);
    s->repaint_pending = true;
    (void)inbox_flush_repaint_locked(s);
    pthread_mutex_unlock(&s->mu);
}

static void guest_hear_drag(MacShell *s, uint64_t host, const PaneMessage *m);  // pane_drops_mac.inc
static void guest_access_flush(MacShell *s);  // pane_access_mac.inc

static void guest_hear(const PaneMessage *m) {
    const PaneSays *says = &m->head.says;
    BORROW_SHELL(s, g_guest.shell);
    if (!s) return;
    switch ((PaneKind)says->kind) {
        case PANE_EVENT:
            if (says->event.kind == UI_EV_COMMIT || says->event.kind == UI_EV_PREEDIT) guest_text(s, says->event, m->bytes, says->len);
            else (void)inbox_push(s, says->event);
            break;
        case PANE_SIZE: guest_resize(s, (uint32_t)says->a, (uint32_t)says->b, says->f); break;
        case PANE_LOOK:
            g_guest.look = (uint32_t)says->a;
            s->lost_key = (g_guest.look & PANE_LOOK_KEY) == 0u;
            shell_sync_caret(s);
            (void)inbox_push(s, (HostEvent){ .kind = UI_EV_LOOK, .t_ns = shell_now_ns(s) });
            break;
        case PANE_TICK:
            if (says->a > 0) g_guest.hz = (double)says->a;
            g_guest.shows_at = says->f;
            [s->delegate onDisplayLink:nil];
            break;
        case PANE_TOOK:
            ui_metal_share_took(s->metal, (uint32_t)says->a);
            if (g_guest.missed) { g_guest.missed = false; guest_repaint(s); }
            break;
        case PANE_COVERED:
            s->covered = says->a != 0;
            shell_sync_caret(s);
            if (!s->covered && s->cover_missed) { s->cover_missed = false; guest_repaint(s); }
            break;
        case PANE_ANSWER:
            keep_answer(g_guest.shell, (uint32_t)says->a, [NSData dataWithBytes:m->bytes length:says->len]);
            break;
        case PANE_CLOSE: inbox_push_quit(s); break;
        case PANE_DRAG: case PANE_ARRIVAL: case PANE_LENT_END: guest_hear_drag(s, g_guest.shell, m); break;
        default: break;
    }
    guest_access_flush(s);
    post_wakeup_event();
}

// On any thread, once the GPU has finished the picture.
static void guest_frame(void *ctx, uint32_t ix, void *surface) {
    (void)ctx;
    IOSurfaceRef picture = (IOSurfaceRef)surface;
    PaneSays says = { .kind = PANE_FRAME, .a = ix, .b = (int64_t)IOSurfaceGetWidth(picture), .c = (int64_t)IOSurfaceGetHeight(picture) };
    (void)pane_send(g_guest.to_window, says, NULL, 0, IOSurfaceCreateMachPort(picture), 1000u);
}

static void guest_want_ticks(bool active) { (void)guest_say((PaneSays){ .kind = PANE_WANTS_TICKS, .a = active }, NULL, 0); }

// Makes `s` the pane, once the app is set up. The caller frees it when this fails.
static bool guest_open(MacShell *s, uint64_t handle) {
    g_guest.taken = true;
    g_guest.shell = handle;
    s->in_pane = true;
    s->w_pt = g_guest.w;
    s->h_pt = g_guest.h;
    s->scale = (float)g_guest.scale;
    s->ev_w_16 = (int32_t)(s->w_pt * 16u);
    s->ev_h_16 = (int32_t)(s->h_pt * 16u);
    s->theme_light = (g_guest.look & PANE_LOOK_DARK) == 0u;
    s->lost_key = (g_guest.look & PANE_LOOK_KEY) == 0u;
    s->metal = ui_metal_create(NULL, s->w_pt, s->h_pt, s->scale, true);
    if (!s->metal || !ui_metal_share_frames(s->metal, guest_frame, NULL)) return false;
    UiWinDelegate *del = [[UiWinDelegate alloc] init];
    del.shellHandle = handle;
    s->delegate = del;
    s->metal_trace = ui_metal_trace_enabled(s->metal);
    s->a11y = ui_mac_a11y_create(NULL, on_a11y_action, s);
    ui_metal_set_icon_ready_cb(s->metal, on_icon_ready, s);
    ui_metal_set_shader_ready_cb(s->metal, on_shader_ready, s);
    ui_metal_set_glass_cb(s->metal, on_glass_turned, handle);

    g_guest.inbox = pane_inbox();
    if (g_guest.inbox == MACH_PORT_NULL) return false;
    mach_port_t inbox = g_guest.inbox;
    g_guest.heard = dispatch_source_create(DISPATCH_SOURCE_TYPE_MACH_RECV, inbox, 0, dispatch_get_main_queue());
    dispatch_source_set_event_handler(g_guest.heard, ^{
        static PaneMessage m;
        while (pane_receive(inbox, &m)) {
            @autoreleasepool { guest_hear(&m); }
            pane_forget(m.head.port.name);
        }
    });
    dispatch_activate(g_guest.heard);
    g_guest.gone = dispatch_source_create(DISPATCH_SOURCE_TYPE_MACH_SEND, g_guest.to_window, DISPATCH_MACH_SEND_DEAD, dispatch_get_main_queue());
    dispatch_source_set_event_handler(g_guest.gone, ^{ guest_lost(); });
    dispatch_activate(g_guest.gone);

    mach_port_t mine = MACH_PORT_NULL;
    mach_msg_type_name_t type = 0;
    if (mach_port_extract_right(mach_task_self(), inbox, MACH_MSG_TYPE_MAKE_SEND, &mine, &type) != KERN_SUCCESS) return false;
    return pane_send(g_guest.to_window, (PaneSays){ .kind = PANE_HELLO, .a = getpid() }, NULL, 0, mine, 1000u);
}

// The window hears that the app closed it, and nothing after that.
static void guest_close(MacShell *s) {
    if (!s->in_pane) return;
    g_guest.closing = true;
    g_guest.shell = 0uLL;
    (void)guest_say((PaneSays){ .kind = PANE_BYE }, NULL, 0);
    if (g_guest.heard) dispatch_source_cancel(g_guest.heard);
    if (g_guest.gone) dispatch_source_cancel(g_guest.gone);
}

static bool guest_has_board(void) { return (g_guest.look & PANE_LOOK_BOARD) != 0u; }
static double guest_shows_at(void) { return g_guest.shows_at; }
static NSAppearanceName guest_appearance(void) { return (g_guest.look & PANE_LOOK_DARK) ? NSAppearanceNameDarkAqua : NSAppearanceNameAqua; }
static double guest_hz(void) { return g_guest.hz; }

// The next surface that the window lets go of brings another try. When it holds them for its GPU alone it says no more,
// so there is one by the clock as well.
static void guest_missed(void) {
    if (g_guest.missed) return;
    g_guest.missed = true;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 8 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        BORROW_SHELL(s, g_guest.shell);
        if (!s || !g_guest.missed) return;
        g_guest.missed = false;
        guest_repaint(s);
        post_wakeup_event();
    });
}


static uint32_t guest_look_flags(void) {
    return ((g_guest.look & PANE_LOOK_KEY) ? LOOK_KEY : 0u) | ((g_guest.look & PANE_LOOK_ACTIVE) ? LOOK_ACTIVE : 0u);
}
