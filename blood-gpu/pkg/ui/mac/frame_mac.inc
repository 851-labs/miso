// A window whose title bar, buttons and edge the app draws itself. macOS then draws nothing of them, and still
// moves, resizes, minimizes and zooms it. Included in shell_mac.m before the event pump.

enum { UI_FRAME_CLOSE = 1u, UI_FRAME_MINIMIZE = 2u, UI_FRAME_ZOOM = 3u };

static bool frame_is_own(const MacShell *s) { return s->frame_title > 0.0f; }

static void frame_round(MacShell *s, NSWindow *win) {
    CALayer *layer = win.contentView.layer;
    bool full = (win.styleMask & NSWindowStyleMaskFullScreen) != 0;
    double sc = s->ui_scale > 0.0f ? s->ui_scale : 1.0;
    layer.cornerRadius = frame_is_own(s) && !full ? s->frame_radius * sc : 0.0;
    layer.maskedCorners = s->frame_all_round
        ? kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner | kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner
        : win.contentView.isFlipped ? kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner
                                    : kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
    layer.masksToBounds = layer.cornerRadius > 0.0;
    s->shadow_dirty = true;
}

// `bytes`: [title: f32][radius: f32][all four corners: u8], in points. A title of 0 gives the window back to macOS.
// The window can be moved by its top `title` points.
static uint64_t frame_set(uint64_t host, const uint8_t *bytes, uint64_t len) {
    float r[2];
    if (!bytes || len != sizeof r + 1u || !NSThread.isMainThread) return 0;
    memcpy(r, bytes, sizeof r);
    if (!isfinite(r[0]) || !isfinite(r[1]) || r[0] < 0.0f || r[1] < 0.0f) return 0;
    BORROW_SHELL(s, host);
    if (!s || s->is_panel || s->in_pane) return 0;
    bool was = frame_is_own(s);
    s->frame_title = r[0];
    s->frame_radius = r[1];
    s->frame_all_round = bytes[sizeof r] != 0u;
    NSWindow *win = s->window;
    if (s->headless || !win) return 1;
    bool own = frame_is_own(s);
    // A window that fills the screen changes when it leaves that.
    if (win.styleMask & NSWindowStyleMaskFullScreen) return 1;
    if (own != was) {
        NSRect at = win.frame;
        NSResponder *first = win.firstResponder;
        bool before = s->resizing_programmatic;
        s->resizing_programmatic = true;
        if (own) {
            (void)shell_stash_fullscreen_toolbar(s, win);
            win.styleMask = (win.styleMask & ~NSWindowStyleMaskTitled) | NSWindowStyleMaskResizable;
        } else {
            win.styleMask |= NSWindowStyleMaskTitled | NSWindowStyleMaskFullSizeContentView;
            win.titlebarAppearsTransparent = YES;
            win.titleVisibility = NSWindowTitleHidden;
            (void)shell_restore_fullscreen_toolbar(s, win);
        }
        [win setFrame:at display:NO];
        s->resizing_programmatic = before;
        win.opaque = !own;
        win.backgroundColor = own ? NSColor.clearColor : NSColor.windowBackgroundColor;
        win.hasShadow = YES;
        if (first && win.firstResponder != first) [win makeFirstResponder:first];
    }
    frame_round(s, win);
    return 1;
}

// Puts the frame back as the app wants it after the window filled the screen.
static void frame_after_full_screen(uint64_t host) {
    uint8_t bytes[9];
    {
        BORROW_SHELL(s, host);
        if (!s || !frame_is_own(s) || !s->window || !(s->window.styleMask & NSWindowStyleMaskTitled)) return;
        memcpy(bytes, &s->frame_title, 4);
        memcpy(bytes + 4, &s->frame_radius, 4);
        bytes[8] = s->frame_all_round;
        s->frame_title = 0.0f;
    }
    (void)frame_set(host, bytes, sizeof bytes);
}

// What a press on one of the window's own buttons does.
static uint64_t frame_act(uint64_t host, uint64_t act) {
    NSWindow *win = nil;
    {
        BORROW_SHELL(s, host);
        if (!s || s->headless || s->in_pane || !s->window) return 0;
        win = s->window;
    }
    if (act == UI_FRAME_CLOSE) {
        if (win.delegate && ![win.delegate windowShouldClose:win]) return 1;
        [win close];
    }
    else if (act == UI_FRAME_MINIMIZE) [win miniaturize:nil];
    else if (act == UI_FRAME_ZOOM) [win zoom:nil];
    else return 0;
    return 1;
}
