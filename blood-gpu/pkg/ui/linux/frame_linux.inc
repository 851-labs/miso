// What the Linux host draws and hears itself in a window: its edges and buttons, and through menu_linux.inc its menus
// and dialogs. GNOME draws no frame around a Wayland window, so without this it could not be moved or closed.
// Included at the end of shell_linux.c. All of it runs on the thread of the window.

enum { OWN_QUADS = 640, OWN_RUNS = 512, OWN_ICONS = 512, OWN_TEXT = 48 * 1024 };
// Above everything the app draws, which stays in lower bands of the overlay layer.
enum { BAND_FRAME = 230, BAND_MENU = 234 };
// The bar of the app that moves the window, and the buttons in it.
#define TITLE_BAR 52.0f
#define TITLE_BUTTON 22.0f
#define EDGE 5.0f
#define EDGE_CORNER 14.0f

typedef struct { float x, y, w, h; } Box;
static bool box_has(Box b, float x, float y) { return x >= b.x && y >= b.y && x < b.x + b.w && y < b.y + b.h; }

// ---- Drawing. One frame is made at a time, in the points of the app.

static struct {
    QuadInst quads[OWN_QUADS]; uint32_t quad_count;
    TextRun runs[OWN_RUNS]; uint32_t run_count;
    IconRun icons[OWN_ICONS]; uint32_t icon_count;
    uint8_t text[OWN_TEXT]; uint32_t text_len;
    uint64_t text_from; // the bytes of the app's scene that come first
    UiText *fonts;
} g_own;

// Colors are 0xRRGGBBAA in sRGB. The shaders want them linear, and premultiplied.
static blood_f16x4 own_ink(uint32_t c) {
    float a = (float)(c & 255u) / 255.0f;
    return (blood_f16x4){ (_Float16)(look_linear(c >> 24) * a), (_Float16)(look_linear(c >> 16) * a), (_Float16)(look_linear(c >> 8) * a), (_Float16)a };
}

static QuadInst *own_quad(Box b, float radius, uint32_t fill, uint32_t band) {
    static QuadInst none;
    if (g_own.quad_count >= OWN_QUADS) return &none;
    QuadInst *q = &g_own.quads[g_own.quad_count++];
    *q = (QuadInst){ .rect = { b.x, b.y, b.w, b.h }, .flags = UI_FLAG_OVERLAY | 1u | band << UI_FLAG_DRAW_BAND_SHIFT, .fill = own_ink(fill) };
    _Float16 r = (_Float16)radius;
    q->radii = (blood_f16x4){ r, r, r, r };
    return q;
}

static void own_border(QuadInst *q, float width, uint32_t ink) {
    q->border = (blood_f16x4){ (_Float16)width, 0, 0, 0 };
    q->second_ink = own_ink(ink);
}

static uint32_t own_bytes(const uint8_t *s, uint32_t *len) {
    uint32_t room = OWN_TEXT - g_own.text_len;
    *len = (uint32_t)ui_utf8_clamp(s, *len, room);
    memcpy(g_own.text + g_own.text_len, s, *len);
    uint32_t at = g_own.text_len;
    g_own.text_len += *len;
    return (uint32_t)(g_own.text_from + at);
}

// Without a clip of its own, in `band`.
static blood_f32x4 own_clip(uint32_t band) {
    uint32_t lanes[4] = { UI_NO_CLIP, band, 0u, 0u };
    blood_f32x4 clip;
    memcpy(&clip, lanes, sizeof clip);
    return clip;
}

enum { ALIGN_LEFT = 0, ALIGN_CENTER = 1, ALIGN_RIGHT = 2 };
// One line in the middle of the box. A box much higher than the text would make it a paragraph that begins at the top.
static void own_text(Box b, const uint8_t *s, uint32_t len, float size, uint32_t face, uint32_t align, uint32_t ink, uint32_t band) {
    if (len == 0u || g_own.run_count >= OWN_RUNS) return;
    float row = fminf(b.h, size * 2.0f);
    b.y += (b.h - row) / 2.0f;
    b.h = row;
    uint32_t at = own_bytes(s, &len);
    g_own.runs[g_own.run_count++] = (TextRun){
        .rect = { b.x, b.y, b.w, b.h }, .clip = own_clip(band), .byte_off = at, .byte_len = len, .size_milli = (uint16_t)lroundf(size * 64.0f),
        .face = (uint8_t)face, .align = (uint8_t)(align | UI_RUN_BANDED | UI_RUN_CLIP_INDEX | UI_RUN_OVERLAY),
        .rgba = { (uint8_t)(ink >> 24), (uint8_t)(ink >> 16), (uint8_t)(ink >> 8), (uint8_t)ink },
    };
}

// `multicolor` is for an outline that has colors of its own.
static void own_icon(Box b, const uint8_t *name, uint32_t len, float size, uint32_t ink, bool multicolor, uint32_t band) {
    if (len == 0u || g_own.icon_count >= OWN_ICONS) return;
    uint32_t at = own_bytes(name, &len);
    g_own.icons[g_own.icon_count++] = (IconRun){
        .rect = { b.x, b.y, b.w, b.h }, .byte_off = at, .byte_len = len, .size_milli = (uint16_t)lroundf(size * 64.0f),
        .kind = (uint8_t)(UI_ICON_SYMBOL | UI_ICON_OVERLAY | ((band & 15u) << UI_ICON_BAND_LO_SHIFT)),
        .weight = (uint8_t)((band & 0xF0u) | (multicolor ? UI_ICON_MULTICOLOR : 0u)),
        .rgba = { (uint8_t)(ink >> 24), (uint8_t)(ink >> 16), (uint8_t)(ink >> 8), (uint8_t)ink },
    };
}
static void own_symbol(Box b, const char *name, float size, uint32_t ink, uint32_t band) {
    own_icon(b, (const uint8_t *)name, (uint32_t)strlen(name), size, ink, false, band);
}

static float own_width(LinuxShell *s, const uint8_t *text, uint32_t len, float size, uint32_t face) {
    return len ? ui_text_measure(ui_gpu_text(s->gpu), text, len, size, face, NULL, 0u) : 0.0f;
}

// ---- The buttons and edges

static bool has_edges(const LinuxShell *s) { return s->framed && !s->fullscreen && !s->maximized; }
static bool has_buttons(const LinuxShell *s) { return s->framed && s->toolbar && !s->fullscreen; }
enum { BUTTON_CLOSE = 1, BUTTON_MINIMIZE = 2, BUTTON_MAXIMIZE = 3 };

static Box button_box(uint32_t button) {
    return (Box){ 12.0f + (float)(button - 1u) * (TITLE_BUTTON + 2.0f), (TITLE_BAR - TITLE_BUTTON) / 2.0f, TITLE_BUTTON, TITLE_BUTTON };
}

static uint32_t button_at(const LinuxShell *s, float x, float y) {
    if (!has_buttons(s)) return 0u;
    for (uint32_t i = BUTTON_CLOSE; i <= BUTTON_MAXIMIZE; i++) if (box_has(button_box(i), x, y)) return i;
    return 0u;
}

static uint32_t edge_at(const LinuxShell *s, float x, float y) {
    float w = (float)s->w_pt, h = (float)s->h_pt;
    if (!has_edges(s) || x < 0.0f || y < 0.0f || x >= w || y >= h) return 0u;
    if (x >= EDGE && y >= EDGE && x < w - EDGE && y < h - EDGE) return 0u;
    // A corner reaches further along both sides.
    uint32_t edge = 0u;
    if (y < EDGE_CORNER) edge |= UI_EDGE_TOP; else if (y >= h - EDGE_CORNER) edge |= UI_EDGE_BOTTOM;
    if (x < EDGE_CORNER) edge |= UI_EDGE_LEFT; else if (x >= w - EDGE_CORNER) edge |= UI_EDGE_RIGHT;
    return edge;
}

static uint32_t edge_cursor(uint32_t edge) {
    switch (edge) {
        case UI_EDGE_TOP: case UI_EDGE_BOTTOM: return UI_CURSOR_RESIZE_NS;
        case UI_EDGE_LEFT: case UI_EDGE_RIGHT: return UI_CURSOR_RESIZE_EW;
        case UI_EDGE_TOP | UI_EDGE_LEFT: case UI_EDGE_BOTTOM | UI_EDGE_RIGHT: return UI_CURSOR_RESIZE_NWSE;
        default: return UI_CURSOR_RESIZE_NESW;
    }
}

static void take_cursor(LinuxShell *s, uint32_t kind) {
    s->own_cursor = true;
    (void)native_cursor(s, kind);
}
static void give_cursor(LinuxShell *s) {
    if (!s->own_cursor) return;
    s->own_cursor = false;
    (void)native_cursor(s, s->app_cursor);
}

static void draw_frame(LinuxShell *s) {
    bool light = s->theme_light;
    if (has_edges(s)) {
        QuadInst *line = own_quad((Box){ 0.0f, 0.0f, (float)s->w_pt, (float)s->h_pt }, 0.0f, 0u, BAND_FRAME);
        own_border(line, 1.0f / effective_scale(s), light ? 0x00000038u : 0xFFFFFF30u);
    }
    if (!has_buttons(s)) return;
    static const char *const names[] = { "xmark", "minus", "square" };
    uint32_t base = light ? 0x00000000u : 0xFFFFFF00u;
    for (uint32_t i = BUTTON_CLOSE; i <= BUTTON_MAXIMIZE; i++) {
        bool on = s->hover == i;
        Box b = button_box(i);
        (void)own_quad((Box){ b.x + 1.0f, b.y + 1.0f, b.w - 2.0f, b.h - 2.0f }, b.h / 2.0f - 1.0f, base | (on ? (s->pressed_button == i ? 0x40u : 0x28u) : 0x14u), BAND_FRAME);
        own_symbol(b, i == BUTTON_MAXIMIZE && s->maximized ? "square.on.square" : names[i - 1u], i == BUTTON_MAXIMIZE ? 9.0f : 10.0f,
                   base | (s->focused ? 0xC8u : 0x60u), BAND_FRAME);
    }
}

static void maximize(LinuxShell *s, bool on) {
    if (s->kind == UI_SURFACE_WAYLAND) wayland_maximize(s, on);
    else if (s->kind == UI_SURFACE_XCB) x11_maximize(s, on);
}

static void press_button(LinuxShell *s, uint32_t button) {
    if (button == BUTTON_CLOSE) push(s, (HostEvent){ .kind = EV_QUIT, .t_ns = mono_ns() });
    else if (button == BUTTON_MAXIMIZE) maximize(s, !s->maximized);
    else if (s->kind == UI_SURFACE_WAYLAND) wayland_minimize(s);
    else if (s->kind == UI_SURFACE_XCB) x11_minimize(s);
}

// The window manager has the pointer now and keeps the release.
static bool begin_drag(LinuxShell *s, uint32_t edge) {
    s->held = 0u;
    return s->kind == UI_SURFACE_WAYLAND ? wayland_begin_drag(s, edge) : s->kind == UI_SURFACE_XCB && x11_begin_drag(s, edge);
}

uint64_t blood_ui_move_window(uint64_t host) {
    BORROW_SHELL(s, host);
    if (!s || s->dead || s->kind == UI_SURFACE_HEADLESS || !s->framed || s->fullscreen || s->press_y >= TITLE_BAR) return 0uLL;
    if ((s->held & (1u << UI_BUTTON_LEFT)) == 0u) return 0uLL;
    uint64_t now = mono_ns(), before = s->title_ns;
    s->title_ns = now;
    if (before != 0uLL && now - before < (uint64_t)LOOK_DOUBLE_CLICK_MS * 1000000uLL) {
        s->title_ns = 0uLL;
        maximize(s, !s->maximized);
        return 1uLL;
    }
    return begin_drag(s, 0u);
}

// The app forgets what it had under the pointer.
static void hide_pointer(LinuxShell *s, HostEvent *ev) {
    ev->a = ev->b = -16;
    (void)s;
}

// menu_linux.inc
static bool overlay_open(const LinuxShell *s);
static bool overlay_event(LinuxShell *s, const HostEvent *ev);
static bool bar_event(LinuxShell *s, const HostEvent *ev);
static void draw_overlay(LinuxShell *s);
static void free_overlay(LinuxShell *s);

static bool own_event(LinuxShell *s, HostEvent *ev) {
    if (s->kind == UI_SURFACE_HEADLESS) return false;
    bool pointer = ev->kind == EV_MOVE || ev->kind == EV_DOWN || ev->kind == EV_UP;
    uint32_t button = (ev->mods & UI_BUTTON_MASK) >> UI_BUTTON_SHIFT;
    if (pointer) {
        s->at_x = (float)ev->a / 16.0f;
        s->at_y = (float)ev->b / 16.0f;
    }
    if (ev->kind == EV_DOWN) {
        s->held |= 1u << button;
        s->press_x = s->at_x;
        s->press_y = s->at_y;
    } else if (ev->kind == EV_UP) s->held &= ~(1u << button);
    else if (ev->kind == EV_MOVE && s->held == 0u) ev->mods |= UI_MOVE_FREE;
    if (overlay_open(s) && (pointer || ev->kind == EV_SCROLL || ev->kind == EV_KEY || ev->kind == EV_TEXT || ev->kind == EV_BLUR)) {
        bool blur = ev->kind == EV_BLUR;
        return overlay_event(s, ev) && !blur;
    }
    if (ev->kind == EV_KEY) return bar_event(s, ev);
    if (!pointer || !s->framed) return false;

    if (s->own_press) {
        uint32_t over = button_at(s, s->at_x, s->at_y);
        if (ev->kind == EV_UP && button == UI_BUTTON_LEFT) {
            uint32_t chosen = over == s->pressed_button ? over : 0u;
            s->own_press = false;
            s->pressed_button = 0u;
            if (chosen) press_button(s, chosen);
        }
        if (s->hover != over || ev->kind == EV_UP) { s->hover = over; ui_linux_request_repaint(s); }
        return true;
    }
    // What the app holds stays with it, wherever the pointer goes.
    if (ev->kind == EV_UP || (ev->kind == EV_MOVE && s->held != 0u)) return false;
    uint32_t edge = edge_at(s, s->at_x, s->at_y), over = edge ? 0u : button_at(s, s->at_x, s->at_y);
    if (s->hover != over) { s->hover = over; ui_linux_request_repaint(s); }
    if (edge) take_cursor(s, edge_cursor(edge));
    else if (over) take_cursor(s, UI_CURSOR_DEFAULT);
    else give_cursor(s);
    if (!edge && !over) return false;
    if (ev->kind == EV_MOVE) { hide_pointer(s, ev); return false; }
    if (button != UI_BUTTON_LEFT) return true;
    if (edge) return begin_drag(s, edge);
    s->own_press = true;
    s->pressed_button = over;
    ui_linux_request_repaint(s);
    return true;
}

// ---- One scene out of the app's and the host's

static const void *join_part(LinuxShell *s, uint32_t slot, const void *app, uint64_t app_n, const void *own, uint32_t own_n, size_t size, uint32_t *n) {
    size_t need = ((size_t)app_n + own_n) * size;
    if (own_n == 0u) return app;
    typeof(&s->joined[0]) part = &s->joined[slot];
    if (part->cap < need) {
        void *grown = aligned_alloc(64u, (need + need / 2u + 63u) & ~(size_t)63u);
        if (!grown) return app;
        free(part->at);
        part->at = grown;
        part->cap = (need + need / 2u + 63u) & ~(size_t)63u;
    }
    if (app_n) memcpy(part->at, app, (size_t)app_n * size);
    memcpy((uint8_t *)part->at + (size_t)app_n * size, own, (size_t)own_n * size);
    *n = (uint32_t)(app_n + own_n);
    return part->at;
}

static void add_own_scene(LinuxShell *s, UiLinuxScene *scene) {
    if (!s->framed && !overlay_open(s)) return;
    g_own.quad_count = g_own.run_count = g_own.icon_count = g_own.text_len = 0u;
    g_own.text_from = scene->text_len;
    if (scene->text_len > UINT32_MAX - OWN_TEXT) return;
    draw_frame(s);
    draw_overlay(s);
    uint32_t bytes = 0u;
    scene->quads = join_part(s, 0u, scene->quads, scene->quad_count, g_own.quads, g_own.quad_count, sizeof(QuadInst), &scene->quad_count);
    scene->runs = join_part(s, 1u, scene->runs, scene->run_count, g_own.runs, g_own.run_count, sizeof(TextRun), &scene->run_count);
    scene->icons = join_part(s, 2u, scene->icons, scene->icon_count, g_own.icons, g_own.icon_count, sizeof(IconRun), &scene->icon_count);
    scene->text = join_part(s, 3u, scene->text, scene->text_len, g_own.text, g_own.text_len, 1u, &bytes);
    if (bytes) scene->text_len = bytes;
}

static void free_own_scene(LinuxShell *s) {
    for (uint32_t i = 0u; i < sizeof s->joined / sizeof *s->joined; i++) free(s->joined[i].at);
    free_overlay(s);
}
