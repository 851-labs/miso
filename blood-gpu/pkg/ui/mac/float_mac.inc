// A small window of the app's own over another one, for the menus and alerts that a theme paints. It never gets the
// keyboard, so the window under it stays the active one, as under a menu of macOS. The keys pressed there come here.
// Included in shell_mac.m before the event pump.


static void float_push(HostEvent ev) {
    BORROW_SHELL(s, g_float.host);
    if (!s) return;
    ev.t_ns = shell_now_ns(s);
    inbox_push(s, ev);
}
// Closes a menu as Escape does. An alert waits for its answer.
static void float_dismiss(void) {
    if (g_float.host && g_float.menu) float_push((HostEvent){ .kind = 7u, .a = named_key_code(kVK_Escape), .b = kVK_Escape });
}
static void float_lost_key(uint64_t host) { if (g_float.under == host) float_dismiss(); }

static NSWindow *float_window(uint64_t host) {
    BORROW_SHELL(s, host);
    return s ? s->window : nil;
}

// The screen's room without the menu bar and the Dock, in points of the window's content: x and y as signed
// halves, then width and height. 0 when the window has no screen of its own.
static uint64_t float_room(uint64_t host) {
    BORROW_SHELL(s, host);
    if (!s || s->headless || s->in_pane || !s->window || !s->metal_view || !NSThread.isMainThread) return 0;
    NSScreen *screen = s->window.screen ?: NSScreen.mainScreen;
    if (!screen) return 0;
    NSRect room = screen.visibleFrame;
    NSRect at = [s->window convertRectToScreen:[s->metal_view convertRect:s->metal_view.bounds toView:nil]];
    double sc = s->ui_scale > 0.0f ? s->ui_scale : 1.0;
    int64_t x = lround((NSMinX(room) - NSMinX(at)) / sc), y = lround((NSMaxY(at) - NSMaxY(room)) / sc);
    int64_t w = lround(room.size.width / sc), h = lround(room.size.height / sc);
    if (x != (int16_t)x || y != (int16_t)y || w <= 0 || h <= 0 || w > UINT16_MAX || h > UINT16_MAX) return 0;
    return (uint64_t)(uint16_t)x << 48 | (uint64_t)(uint16_t)y << 32 | (uint64_t)w << 16 | (uint64_t)h;
}

// Puts `host` over the window `under`: [x: f32][y: f32][w: f32][h: f32][menu: u8], in points of that one's content.
static uint64_t float_place(uint64_t host, uint64_t under, const uint8_t *bytes, uint64_t len) {
    float r[4];
    if (len != sizeof r + 1u || !NSThread.isMainThread) return 0;
    memcpy(r, bytes, sizeof r);
    NSRect at;
    {
        BORROW_SHELL(s, under);
        if (!s || !s->window || !s->metal_view) return 0;
        double sc = s->ui_scale > 0.0f ? s->ui_scale : 1.0;
        NSRect whole = [s->window convertRectToScreen:[s->metal_view convertRect:s->metal_view.bounds toView:nil]];
        at = NSMakeRect(NSMinX(whole) + r[0] * sc, NSMaxY(whole) - (r[1] + r[3]) * sc, r[2] * sc, r[3] * sc);
    }
    BORROW_SHELL(s, host);
    if (!s || !s->is_panel || !s->window) return 0;
    bool menu = bytes[sizeof r] != 0u;
    s->is_clear = true;
    s->window.contentView.layer.backgroundColor = nil;
    ui_metal_set_see_through(s->metal);
    s->window.hasShadow = NO;
    s->window.animationBehavior = NSWindowAnimationBehaviorNone;
    s->window.level = menu && !getenv("MISO_BACKGROUND") ? NSPopUpMenuWindowLevel : NSNormalWindowLevel;
    s->window.collectionBehavior = NSWindowCollectionBehaviorFullScreenAuxiliary | NSWindowCollectionBehaviorIgnoresCycle
        | NSWindowCollectionBehaviorTransient;
    [s->window setFrame:at display:NO];
    g_float = (UiFloat){ .host = host, .under = under, .menu = menu, .x = r[0], .y = r[1] };
    return 1;
}

// It is on screen. An alert follows its window, also behind those of other apps.
static void float_shown(uint64_t host) {
    if (g_float.host != host || g_float.menu) return;
    [float_window(g_float.under) addChildWindow:float_window(host) ordered:NSWindowAbove];
}
static void float_gone(uint64_t host) {
    if (g_float.host != host && g_float.under != host) return;
    NSWindow *over = float_window(g_float.host);
    [over.parentWindow removeChildWindow:over];
    g_float = (UiFloat){ 0 };
}

// Who gets an event of a replay for the window `host`: the small one over it, in points of that one.
static uint64_t float_target(uint64_t host, uint32_t kind, int64_t *a, int64_t *b) {
    if (!g_float.host || g_float.under != host || kind < 3u || kind > 8u) return host;
    if (kind <= 5u) {
        *a -= lround(g_float.x * 16.0);
        *b -= lround(g_float.y * 16.0);
    }
    return g_float.host;
}

// Whether an event goes to the small window, or to nobody, while it is open.
static bool float_takes(NSEvent *e) {
    if (!g_float.host) return false;
    uint64_t handle = 0uLL;
    bool ours;
    {
        MacShell *s __attribute__((cleanup(shell_borrow_cleanup))) = borrow_shell_for_nswindow(e.window, &handle);
        ours = s != NULL;
    }
    if (handle == g_float.host) return false;
    switch (e.type) {
        case NSEventTypeKeyDown: {
            uint32_t mods = translate_mods(e.modifierFlags) | (e.isARepeat ? UI_MOD_REPEAT : 0u);
            int32_t named = named_key_code(e.keyCode);
            uint32_t ch = named ? 0u : chord_key(e);
            if ((mods & 1u) != 0u && ch == '.') named = named_key_code(kVK_Escape);
            if (named) float_push((HostEvent){ .kind = 7u, .mods = mods, .a = named, .b = e.keyCode });
            else if ((mods & (1u | 4u | 8u)) != 0u) float_push((HostEvent){ .kind = 7u, .mods = mods, .a = (int32_t)ch, .b = e.keyCode });
            else if ((ch = first_scalar(e.characters)) >= 32u && ch != 127u) float_push((HostEvent){ .kind = 8u, .mods = mods, .b = (int32_t)ch });
            return true;
        }
        case NSEventTypeLeftMouseDown:
        case NSEventTypeRightMouseDown:
        case NSEventTypeOtherMouseDown:
            float_dismiss();
            // The menu bar and the windows of macOS go on as always.
            if (!ours) return false;
            if (!NSApp.isActive) [NSApp activateIgnoringOtherApps:YES];
            return true;
        case NSEventTypeMouseMoved:
        case NSEventTypeScrollWheel:
        case NSEventTypeMagnify:
            return ours;
        default:
            return false;
    }
}
