// Apps of other processes in the panes of a window. Included by shell_mac.m. The apps' end is guest_mac.inc.
//
// The app that owns the window says where each pane is and draws the picture of it, an external texture, like any
// other image. Everything else happens here: events over a pane go to its app before the window's own app sees them,
// and a new picture draws the window's last frame again. So the window's app does nothing while someone scrolls or
// types in a pane.

enum { PANES_MAX = 32, PANE_KEYS_MAX = 128 };

// A shortcut that the window keeps for itself: UI_MOD_* and the key as in an EV_KEY.
typedef struct PaneKey { uint32_t mods, key; } PaneKey;

// Handles of panes where a window's could be. Those count up from one.
#define PANE_HANDLE (1uLL << 63)

typedef struct Pane {
    uint64_t handle, shell;
    uint32_t slot;
    pid_t pid;
    mach_port_t to_app, inbox;
    dispatch_source_t heard, ended;
    int32_t x, y;               // Where it is in its window, in points.
    uint32_t w, h;
    uint32_t shot_w, shot_h;    // The size of its picture, in pixels.
    uint32_t cursor;
    int64_t look;
    bool ticks, over, shown;    // `over`: the process has ended or closed its window.
    int32_t status;
    UiImeCursor caret;
    UiTextSpot *spots;
    uint32_t spot_n;
    char title[256];
    NSData *bar;
    uint32_t bar_token;
    bool sheet;                 // It draws a sheet over its pane.
    uint32_t own_keys[OWN_KEYS_MAX], own_key_n;
    UiMacA11y *a11y;            // Its tree for VoiceOver, once it sent one, and the element around it.
    NSAccessibilityElement *group;
} Pane;

// What the window keeps while it has panes. On the main thread only, as all of this.
typedef struct ShellPanes {
    uint64_t hovered, grabbed, focused;
    uint32_t buttons;
    uint32_t moving;            // Panes that want a tick with every refresh.
    bool drew, waits;           // The window was drawn since the last refresh, and has to be again.
    bool cursor_stale, look_stale, focus_stale;
    PaneKey keys[PANE_KEYS_MAX];
    uint32_t key_n;
    uint64_t held[2];           // The keys, by their hardware code, that went down for the window's own app.
    uint64_t own_press_ns;      // When the last of them did.
} ShellPanes;

static Pane *g_panes[PANES_MAX];
// pane_menus_mac.inc
static void panes_bar_stale(void);
static bool pane_took_choice(const HostEvent *ev);
static void pane_set_sheet(Pane *p, const PaneSays *says, const uint8_t *bytes);
static void pane_set_own_keys(Pane *p, const PaneSays *says, const uint8_t *bytes);
// pane_drops_mac.inc
static void pane_hear_drag(MacShell *s, Pane *p, const PaneSays *says, mach_port_t right);
// pane_access_mac.inc
static void pane_hear_access(MacShell *s, Pane *p, const PaneSays *says, const uint8_t *bytes, mach_port_t right);
static void pane_access_moved(MacShell *s, Pane *p);
static void pane_access_end(Pane *p);
static void panes_access_focus(MacShell *s);

static bool g_pane_speaks;  // A call on behalf of a pane, which the window's own app could make too.

static Pane *pane_of(uint64_t handle) {
    if (!(handle & PANE_HANDLE)) return NULL;
    for (uint32_t i = 0; i < PANES_MAX; i++) if (g_panes[i] && g_panes[i]->handle == handle) return g_panes[i];
    return NULL;
}

// The window that a pane is in, for a handle that may be of either.
static uint64_t window_host(uint64_t host) {
    if (!(host & PANE_HANDLE)) return host;
    Pane *p = pane_of(host);
    return p ? p->shell : 0uLL;
}

// Never waits: an app that hangs must not hold up the window.
static bool pane_say(Pane *p, PaneSays says, const void *bytes, size_t len) {
    return p && !p->over && pane_send(p->to_app, says, bytes, len, MACH_PORT_NULL, 0u);
}

static bool pane_event(Pane *p, HostEvent ev, const void *bytes, size_t len) {
    return pane_say(p, (PaneSays){ .kind = PANE_EVENT, .event = ev }, bytes, len);
}

// What was asked for a pane goes to its app. False for the handle of a window.
static bool tell_pane(uint64_t host, HostEvent ev) {
    if (!(host & PANE_HANDLE)) return false;
    (void)pane_event(pane_of(host), ev, NULL, 0);
    return true;
}
static bool give_pane(uint64_t host, uint32_t token, NSData *paths) {
    if (!(host & PANE_HANDLE)) return false;
    (void)pane_say(pane_of(host), (PaneSays){ .kind = PANE_ANSWER, .a = token }, paths.bytes, paths.length);
    return true;
}

static Pane *pane_at(uint64_t shell, int32_t x16, int32_t y16) {
    for (uint32_t i = 0; i < PANES_MAX; i++) {
        Pane *p = g_panes[i];
        if (!p || p->shell != shell || !p->shown || p->over) continue;
        if (x16 >= p->x * 16 && y16 >= p->y * 16 && x16 < (p->x + (int32_t)p->w) * 16 && y16 < (p->y + (int32_t)p->h) * 16) return p;
    }
    return NULL;
}

// The pointer left whatever `was` is, so nothing there stays lit.
static void pane_unhover(MacShell *s, uint64_t was, HostEvent ev) {
    ev = (HostEvent){ .kind = UI_INBOX_EV_MOVE, .mods = ev.mods, .a = -16, .b = -16, .t_ns = ev.t_ns };
    if (was) (void)pane_event(pane_of(was), ev, NULL, 0);
    (void)s;
}

static bool pointer_kind(uint32_t kind) {
    return kind == UI_INBOX_EV_MOVE || kind == UI_INBOX_EV_DOWN || kind == UI_INBOX_EV_UP || kind == UI_INBOX_EV_SCROLL || kind == UI_EV_PINCH;
}

static bool panes_leave_key(const MacShell *s, uint32_t key, uint32_t mods) {
    const ShellPanes *all = s->panes;
    if (!all) return false;
    mods &= UI_MOD_CMD | UI_MOD_SHIFT | UI_MOD_OPT | UI_MOD_CTRL;
    for (uint32_t i = 0; i < all->key_n; i++) if (all->keys[i].key == key && all->keys[i].mods == mods) return true;
    return false;
}

// Whether a key goes to the window's own app though a pane has the keyboard. The release goes where the press went,
// and so does what the press typed.
static bool pane_key_is_window(MacShell *s, const HostEvent *ev, bool in_pane) {
    ShellPanes *all = s->panes;
    uint64_t *held = &all->held[(uint32_t)ev->b / 64u % 2u], bit = 1uLL << ((uint32_t)ev->b % 64u);
    if (ev->kind == UI_INBOX_EV_KEY) {
        bool own = !in_pane || panes_leave_key(s, (uint32_t)ev->a, ev->mods);
        if (own) { *held |= bit; all->own_press_ns = ev->t_ns; }
        else *held &= ~bit;
        return own;
    }
    if (ev->kind == UI_EV_KEY_UP) {
        bool own = (*held & bit) != 0u;
        *held &= ~bit;
        return own;
    }
    return ev->kind == UI_INBOX_EV_TEXT && all->own_press_ns != 0uLL && ev->t_ns == all->own_press_ns;
}

// Whether a pane got the event, so that the window's app doesn't. The shell is locked. The event becomes the
// pointer's leaving when it has just gone over a pane.
static bool panes_take_locked(MacShell *s, HostEvent *ev) {
    ShellPanes *all = s->panes;
    if (!all) return false;
    if (pane_took_choice(ev)) return true;
    if (pointer_kind(ev->kind)) {
        // A pinch and a scroll come where the pointer is, and only the others say where that is.
        bool placed = ev->kind == UI_INBOX_EV_MOVE || ev->kind == UI_INBOX_EV_DOWN || ev->kind == UI_INBOX_EV_UP;
        Pane *p = all->buttons ? pane_of(all->grabbed) : placed ? pane_at(s->handle, ev->a, ev->b) : pane_of(all->hovered);
        uint64_t now = p ? p->handle : 0uLL, was = all->hovered;
        if (ev->kind == UI_INBOX_EV_DOWN) {
            if (all->buttons++ == 0u) all->grabbed = now;
            if (p && all->focused != now) { all->focused = now; all->focus_stale = true; }
        } else if (ev->kind == UI_INBOX_EV_UP && all->buttons) {
            all->buttons--;
        }
        if (now != was) {
            all->hovered = now;
            all->cursor_stale = true;
            if (was) pane_unhover(s, was, *ev);
        }
        if (!p) return false;
        HostEvent own = *ev;
        if (placed) { own.a -= p->x * 16; own.b -= p->y * 16; }
        (void)pane_event(p, own, NULL, 0);
        if (was || !placed) return true;
        *ev = (HostEvent){ .kind = UI_INBOX_EV_MOVE, .mods = ev->mods, .a = -16, .b = -16, .t_ns = ev->t_ns };
        return false;
    }
    if (ev->kind == UI_EV_BLUR || ev->kind == UI_EV_FOCUS || ev->kind == UI_EV_LOOK) all->look_stale = true;
    Pane *p = pane_of(all->focused);
    if (pane_key_is_window(s, ev, p && !p->over) || !p || p->over) return false;
    switch (ev->kind) {
        case UI_INBOX_EV_KEY: case UI_EV_KEY_UP: case UI_INBOX_EV_TEXT: case UI_EV_MODS: case UI_EV_SELECT:
            (void)pane_event(p, *ev, NULL, 0);
            return true;
        case UI_EV_COMMIT: {
            uint8_t bytes[UI_IME_BUF_CAP];
            size_t n = ui_ime_commit_queue_pop(&s->ime_commits, bytes, sizeof bytes);
            (void)pane_event(p, *ev, bytes, n);
            return true;
        }
        case UI_EV_PREEDIT:
            (void)pane_event(p, *ev, s->ime_preedit, ev->mods ? s->ime_preedit_len : 0u);
            return true;
        default: return false;
    }
}

static int64_t pane_look(MacShell *s, const Pane *p) {
    NSWindow *win = s->window;
    NSAppearanceName name = [win.effectiveAppearance bestMatchFromAppearancesWithNames:@[ NSAppearanceNameAqua, NSAppearanceNameDarkAqua ]];
    bool dark = win ? [name isEqualToString:NSAppearanceNameDarkAqua] : !s->theme_light;
    bool front = !win || getenv("MISO_BACKGROUND") != NULL;
    bool active = front || win.isKeyWindow || (win.isMainWindow && NSApp.isActive);
    bool key = (front || win.isKeyWindow) && s->panes->focused == p->handle;
    return (dark ? PANE_LOOK_DARK : 0) | (active ? PANE_LOOK_ACTIVE : 0) | (key ? PANE_LOOK_KEY : 0)
        // Only an app that a person can see gets the clipboard.
        | (s->window && !s->headless ? PANE_LOOK_BOARD : 0);
}

static void pane_caret(MacShell *s, Pane *p) {
    if (!s->panes || s->panes->focused != p->handle) return;
    UiImeCursor at = p->caret;
    at.x += (float)p->x;
    at.y += (float)p->y;
    g_pane_speaks = true;
    (void)blood_ui_set_ime_cursor(p->shell, &at, 1u);
    (void)blood_ui_set_text_spots(p->shell, p->spots, p->spot_n);
    g_pane_speaks = false;
}

// What the events that were taken leave to do, with the shell unlocked.
static void panes_settle(MacShell *s) {
    ShellPanes *all = s->panes;
    if (!all || ![NSThread isMainThread]) return;
    if (all->cursor_stale) {
        all->cursor_stale = false;
        Pane *p = pane_of(all->hovered);
        g_pane_speaks = true;
        (void)blood_ui_set_cursor(s->handle, p ? p->cursor : UI_CURSOR_DEFAULT);
        g_pane_speaks = false;
    }
    if (all->focus_stale) {
        all->focus_stale = false;
        all->look_stale = true;
        Pane *p = pane_of(all->focused);
        if (p) pane_caret(s, p);
        panes_access_focus(s);
        // The window's app shows which pane has the keyboard.
        pthread_mutex_lock(&s->mu);
        s->repaint_pending = true;
        (void)inbox_flush_repaint_locked(s);
        pthread_mutex_unlock(&s->mu);
        post_wakeup_event();
    }
    if (!all->look_stale) return;
    all->look_stale = false;
    panes_bar_stale();
    for (uint32_t i = 0; i < PANES_MAX; i++) {
        Pane *p = g_panes[i];
        if (!p || p->shell != s->handle) continue;
        int64_t look = pane_look(s, p);
        if (look != p->look && pane_say(p, (PaneSays){ .kind = PANE_LOOK, .a = look }, NULL, 0)) p->look = look;
    }
}

// ---- Pictures

// Draws the window's last frame again, at most once in a refresh.
static void panes_draw(MacShell *s) {
    ShellPanes *all = s->panes;
    if (s->covered) { all->waits = false; s->cover_missed = true; return; }
    if (s->headless) { all->waits = false; return; }
    if (all->drew) { all->waits = true; return; }
    all->waits = !ui_metal_draw_again(s->metal);
    all->drew = !all->waits;
}

static void pane_repaint(MacShell *s) {
    pthread_mutex_lock(&s->mu);
    s->repaint_pending = true;
    (void)inbox_flush_repaint_locked(s);
    pthread_mutex_unlock(&s->mu);
    post_wakeup_event();
}

static void pane_picture(MacShell *s, Pane *p, const PaneSays *says, mach_port_t right) {
    IOSurfaceRef picture = right != MACH_PORT_NULL ? IOSurfaceLookupFromMachPort(right) : NULL;
    if (picture) {
        uint32_t w = (uint32_t)IOSurfaceGetWidth(picture), h = (uint32_t)IOSurfaceGetHeight(picture);
        bool ok = s->metal && ui_metal_show_surface(s->metal, p->slot, picture);
        CFRelease(picture);
        if (ok && w == p->shot_w && h == p->shot_h) {
            panes_draw(s);
            set_display_link_active(s, s->link_app);
        } else if (ok) {
            // The window's app gives it another place on screen.
            p->shot_w = w;
            p->shot_h = h;
            pane_repaint(s);
        }
    }
    (void)pane_say(p, (PaneSays){ .kind = PANE_TOOK, .a = says->a }, NULL, 0);
}

// With every refresh of the display, before the window's own app gets its tick.
static void panes_tick(MacShell *s, double shows_at) {
    ShellPanes *all = s->panes;
    if (!all) return;
    NSInteger hz = s->window.screen.maximumFramesPerSecond;
    PaneSays tick = { .kind = PANE_TICK, .a = hz > 0 ? hz : 60, .f = shows_at };
    for (uint32_t i = 0; i < PANES_MAX; i++) if (g_panes[i] && g_panes[i]->shell == s->handle && g_panes[i]->ticks) (void)pane_say(g_panes[i], tick, NULL, 0);
    all->drew = false;
    if (all->waits) panes_draw(s);
    set_display_link_active(s, s->link_app);
}

// A menu or a drag of macOS had the pointer and kept the release of its button.
static void panes_let_go(MacShell *s) {
    if (!s->panes) return;
    s->panes->buttons = 0u;
    s->panes->grabbed = 0uLL;
}

static bool pane_holds_pointer(const MacShell *s) { return s->panes && s->panes->hovered && !g_pane_speaks; }
static bool pane_holds_keys(const MacShell *s) { return s->panes && s->panes->focused && !g_pane_speaks; }

// The window's own app drew, with the newest picture of every pane.
static void panes_drew(MacShell *s) {
    s->panes->drew = true;
    s->panes->waits = false;
}

static bool panes_move(const MacShell *s) { return s->panes && !s->covered && (s->panes->moving > 0u || s->panes->drew || s->panes->waits); }

// ---- What the apps say

static void pane_wants_ticks(MacShell *s, Pane *p, bool wants) {
    if (p->ticks == wants) return;
    p->ticks = wants;
    if (s && s->panes) {
        s->panes->moving += wants ? 1u : (uint32_t)-1;
        set_display_link_active(s, s->link_app);
    }
}

static void pane_over(Pane *p, int32_t status) {
    if (p->over) return;
    BORROW_SHELL(s, p->shell);
    pane_wants_ticks(s, p, false);
    p->over = true;
    p->status = status;
    pane_access_end(p);
    panes_bar_stale();
    if (!s || !s->panes) return;
    if (s->panes->focused == p->handle) s->panes->focus_stale = true;
    if (s->panes->hovered == p->handle) { s->panes->hovered = 0uLL; s->panes->cursor_stale = true; }
    pane_repaint(s);
}

static void pane_popup(Pane *p, const PaneSays *says, const uint8_t *bytes) {
    float at[4];
    if (says->len < sizeof at) return;
    memcpy(at, bytes, sizeof at);
    bool ok = isfinite(at[0]) && isfinite(at[1]) && isfinite(at[2]) && isfinite(at[3])
        && popup_menu_for(p->handle, (uint64_t)says->a, (uint64_t)says->b, at[0] + (float)p->x, at[1] + (float)p->y, at[2], at[3],
                          bytes + sizeof at, says->len - sizeof at);
    // The app waits for an answer in any case.
    if (!ok) push_answer(p->handle, UI_ANSWER_POPUP, 0u, (uint32_t)says->a);
}

static void pane_ask(Pane *p, const PaneSays *says, const uint8_t *bytes) {
    if (says->a == UI_ASK_BAR) {
        p->bar = [NSData dataWithBytes:bytes length:says->len];
        p->bar_token = (uint32_t)says->b;
        panes_bar_stale();
        return;
    }
    if (says->a == UI_ASK_SHEET) { pane_set_sheet(p, says, bytes); return; }
    if (!ask_for(p->handle, (uint64_t)says->a, (uint64_t)says->b, bytes, says->len)) push_answer(p->handle, UI_ANSWER_DIALOG, 0u, (uint32_t)says->b);
}

// Anything may come from an app, so nothing here trusts it.
static void pane_hear(Pane *p, PaneMessage *m) {
    const PaneSays *says = &m->head.says;
    mach_port_t right = m->head.port.name;
    BORROW_SHELL(s, p->shell);
    if (!s || p->over) { pane_forget(right); return; }
    switch ((PaneKind)says->kind) {
        case PANE_HELLO:
            if (p->to_app == MACH_PORT_NULL && right != MACH_PORT_NULL) {
                p->to_app = right;
                right = MACH_PORT_NULL;
                (void)pane_say(p, (PaneSays){ .kind = PANE_SIZE, .a = p->w, .b = p->h, .f = s->scale * s->ui_scale }, NULL, 0);
                p->look = -1;
                s->panes->look_stale = true;
                panes_settle(s);
            }
            break;
        case PANE_FRAME: pane_picture(s, p, says, right); break;
        case PANE_WANTS_TICKS: pane_wants_ticks(s, p, says->a != 0); break;
        case PANE_TITLE: {
            size_t n = ui_utf8_clamp(m->bytes, says->len, sizeof p->title - 1u);
            memcpy(p->title, m->bytes, n);
            p->title[n] = '\0';
            pane_repaint(s);
            break;
        }
        case PANE_CURSOR:
            if (says->a < 0 || says->a > UI_CURSOR_RESIZE_NS) break;
            p->cursor = (uint32_t)says->a;
            if (s->panes->hovered == p->handle) { s->panes->cursor_stale = true; panes_settle(s); }
            break;
        case PANE_CARET:
            if (says->len != sizeof p->caret) break;
            memcpy(&p->caret, m->bytes, sizeof p->caret);
            pane_caret(s, p);
            break;
        case PANE_SPOTS: {
            free(p->spots);
            p->spots = says->len ? malloc(says->len) : NULL;
            p->spot_n = p->spots ? (uint32_t)(says->len / sizeof(UiTextSpot)) : 0u;
            if (p->spots) memcpy(p->spots, m->bytes, says->len);
            pane_caret(s, p);
            break;
        }
        case PANE_POPUP: pane_popup(p, says, m->bytes); break;
        case PANE_ASK: pane_ask(p, says, m->bytes); break;
        case PANE_BYE: pane_over(p, 0); break;
        case PANE_TAKES: case PANE_LEND_FILES: case PANE_LEND_ONE: pane_hear_drag(s, p, says, right); break;
        case PANE_ACCESS: case PANE_ANNOUNCE: pane_hear_access(s, p, says, m->bytes, right); break;
        case PANE_OWN_KEYS: pane_set_own_keys(p, says, m->bytes); break;
        default: break;
    }
    pane_forget(right);
}

// ---- What the window's app does with them

// Starts `program` for a pane of `w` by `h` points that shows in the external slot `slot`. `args` are words that end
// with a zero byte each. Gives the pane, or 0.
uint64_t blood_mac_pane_start(uint64_t host, uint64_t slot, uint64_t w, uint64_t h, const uint8_t *program, uint64_t program_len,
                              const uint8_t *args, uint64_t args_len) {
    BORROW_SHELL(s, host);
    if (!s || ![NSThread isMainThread] || !program || program_len == 0 || program_len >= PATH_MAX || slot == 0 || slot > UI_MAX_EXTERNAL
        || w == 0 || h == 0 || w > 16384 || h > 16384 || args_len > 65536 || (args_len && (!args || args[args_len - 1] != 0))) return 0uLL;
    uint32_t ix = 0;
    while (ix < PANES_MAX && g_panes[ix]) ix++;
    if (ix == PANES_MAX) return 0uLL;
    if (!s->panes) s->panes = calloc(1, sizeof *s->panes);
    Pane *p = s->panes ? calloc(1, sizeof *p) : NULL;
    if (!p) return 0uLL;
    static uint64_t made;
    *p = (Pane){ .handle = PANE_HANDLE | ++made, .shell = host, .slot = (uint32_t)slot, .w = (uint32_t)w, .h = (uint32_t)h, .look = -1 };
    p->inbox = pane_inbox();

    char path[PATH_MAX], given[96];
    memcpy(path, program, program_len);
    path[program_len] = '\0';
    snprintf(given, sizeof given, "MISO_PANE=%u %u %.3f %u", p->w, p->h, (double)(s->scale * s->ui_scale), (unsigned)pane_look(s, p));
    char *argv[258] = { path };
    size_t argc = 1;
    for (uint64_t i = 0; i < args_len && argc < 257; i += strlen((const char *)args + i) + 1) argv[argc++] = (char *)(uintptr_t)(args + i);
    char **was = *_NSGetEnviron();
    size_t count = 0;
    while (was[count]) count++;
    char **env = calloc(count + 2, sizeof *env);
    int failed = ENOMEM;
    if (env && p->inbox != MACH_PORT_NULL) {
        size_t n = 0;
        for (size_t i = 0; i < count; i++) if (strncmp(was[i], "MISO_PANE=", 10) != 0) env[n++] = was[i];
        env[n] = given;
        // The app inherits the port, and this process has it registered only meanwhile.
        posix_spawnattr_t attr;
        posix_spawn_file_actions_t files;
        posix_spawnattr_init(&attr);
        posix_spawn_file_actions_init(&files);
        posix_spawnattr_setflags(&attr, POSIX_SPAWN_CLOEXEC_DEFAULT | POSIX_SPAWN_SETPGROUP);
        for (int fd = 0; fd < 3; fd++) posix_spawn_file_actions_addinherit_np(&files, fd);
        (void)mach_ports_register(mach_task_self(), &p->inbox, 1);
        failed = posix_spawn(&p->pid, path, &files, &attr, argv, env);
        (void)mach_ports_register(mach_task_self(), NULL, 0);
        posix_spawn_file_actions_destroy(&files);
        posix_spawnattr_destroy(&attr);
    }
    free(env);
    if (failed) {
        fprintf(stderr, "ui: %s didn't start: %s\n", path, strerror(failed));
        pane_close_inbox(p->inbox);
        free(p);
        return 0uLL;
    }
    g_panes[ix] = p;
    uint64_t handle = p->handle;
    mach_port_t inbox = p->inbox;
    p->heard = dispatch_source_create(DISPATCH_SOURCE_TYPE_MACH_RECV, inbox, 0, dispatch_get_main_queue());
    dispatch_source_set_event_handler(p->heard, ^{
        static PaneMessage m;
        // Another app gets its turn after this many.
        for (int i = 0; i < 64; i++) {
            Pane *each = pane_of(handle);
            if (!each || !pane_receive(inbox, &m)) return;
            @autoreleasepool { pane_hear(each, &m); }
        }
    });
    dispatch_source_set_cancel_handler(p->heard, ^{ pane_close_inbox(inbox); });
    dispatch_activate(p->heard);
    pid_t pid = p->pid;
    p->ended = dispatch_source_create(DISPATCH_SOURCE_TYPE_PROC, (uintptr_t)pid, DISPATCH_PROC_EXIT, dispatch_get_main_queue());
    __block bool reaped = false;
    void (^reap)(void) = ^{
        int status = 0;
        if (reaped || waitpid(pid, &status, WNOHANG) != pid) return;
        reaped = true;
        Pane *each = pane_of(handle);
        if (each) pane_over(each, status);
    };
    dispatch_source_set_event_handler(p->ended, reap);
    dispatch_activate(p->ended);
    // It may have ended before anyone watched.
    dispatch_async(dispatch_get_main_queue(), reap);
    return handle;
}

// Where the pane is now, in whole points, and whether it shows.
uint64_t blood_mac_pane_place(uint64_t pane, int64_t x, int64_t y, uint64_t w, uint64_t h, uint64_t shown) {
    Pane *p = pane_of(pane);
    if (!p || w == 0 || h == 0 || w > 16384 || h > 16384) return 0uLL;
    BORROW_SHELL(s, p->shell);
    if (!s) return 0uLL;
    bool sized = p->w != w || p->h != h, moved = p->x != x || p->y != y, turned = p->shown != (shown != 0);
    p->x = (int32_t)x; p->y = (int32_t)y; p->w = (uint32_t)w; p->h = (uint32_t)h; p->shown = shown != 0;
    if (sized) (void)pane_say(p, (PaneSays){ .kind = PANE_SIZE, .a = (int64_t)w, .b = (int64_t)h, .f = s->scale * s->ui_scale }, NULL, 0);
    if (turned) (void)pane_say(p, (PaneSays){ .kind = PANE_COVERED, .a = shown == 0 }, NULL, 0);
    if (moved) pane_caret(s, p);
    if (sized || turned || moved) pane_access_moved(s, p);
    return 1uLL;
}

// Gives the keyboard to a pane, or with 0 back to the window's app.
uint64_t blood_mac_pane_focus(uint64_t host, uint64_t pane) {
    BORROW_SHELL(s, host);
    if (!s || !s->panes || (pane && !pane_of(pane))) return 0uLL;
    if (s->panes->focused == pane) return 1uLL;
    s->panes->focused = pane;
    s->panes->focus_stale = true;
    panes_settle(s);
    return 1uLL;
}

// The window's own shortcuts, which reach its app also while a pane has the keyboard: for each, its modifiers and its
// key, as in an EV_KEY, 4 bytes each. They replace those from before.
uint64_t blood_mac_pane_keys(uint64_t host, const uint8_t *bytes, uint64_t len) {
    BORROW_SHELL(s, host);
    if (!s || ![NSThread isMainThread] || len % sizeof(PaneKey) != 0 || len > sizeof(PaneKey) * PANE_KEYS_MAX || (len && !bytes)) return 0uLL;
    if (!s->panes) s->panes = calloc(1, sizeof *s->panes);
    if (!s->panes) return 0uLL;
    if (len) memcpy(s->panes->keys, bytes, (size_t)len);
    s->panes->key_n = (uint32_t)(len / sizeof(PaneKey));
    return 1uLL;
}

uint64_t blood_mac_pane_focused(uint64_t host) {
    BORROW_SHELL(s, host);
    return s && s->panes ? s->panes->focused : 0uLL;
}

// The width of the picture in the upper half and its height in the lower, in pixels. 0 before the first.
uint64_t blood_mac_pane_picture(uint64_t pane) {
    Pane *p = pane_of(pane);
    return p ? (uint64_t)p->shot_w << 32 | p->shot_h : 0uLL;
}

// 0 while the app runs, 1 after it closed its window or ended well, and 2 after it crashed or failed.
uint64_t blood_mac_pane_over(uint64_t pane) {
    Pane *p = pane_of(pane);
    return !p ? 1uLL : !p->over ? 0uLL : p->status == 0 ? 1uLL : 2uLL;
}

uint64_t blood_mac_pane_title(uint64_t pane, uint8_t *out, uint64_t cap) {
    Pane *p = pane_of(pane);
    if (!p || !out) return 0uLL;
    size_t n = ui_utf8_clamp((const uint8_t *)p->title, strlen(p->title), (size_t)cap);
    memcpy(out, p->title, n);
    return n;
}

// Asks the app to close its window, as ⌘Q would. It may ask the person first, or take its time to save.
uint64_t blood_mac_pane_ask_close(uint64_t pane) { return pane_say(pane_of(pane), (PaneSays){ .kind = PANE_CLOSE }, NULL, 0); }

// Lets go of the pane. An app that still runs sees its window gone, and ends once it has saved.
uint64_t blood_mac_pane_drop(uint64_t pane) {
    Pane *p = pane_of(pane);
    if (!p || ![NSThread isMainThread]) return 0uLL;
    BORROW_SHELL(s, p->shell);
    if (!p->over) pane_over(p, 0);
    if (s && s->panes) {
        if (s->panes->grabbed == pane) s->panes->grabbed = 0uLL;
        if (s->panes->focused == pane) s->panes->focused = 0uLL;
        if (s->metal) (void)ui_metal_clear_external(s->metal, p->slot);
    }
    for (uint32_t i = 0; i < PANES_MAX; i++) if (g_panes[i] == p) g_panes[i] = NULL;
    // The process keeps being watched until it has ended, so it leaves no zombie.
    dispatch_source_cancel(p->heard);
    pane_forget(p->to_app);
    p->heard = nil;
    free(p->spots);
    p->bar = nil;
    static NSMutableArray *watched;
    if (!watched) watched = [NSMutableArray array];
    if (p->ended) [watched addObject:p->ended];
    p->ended = nil;
    free(p);
    return 1uLL;
}

static void panes_close(MacShell *s) {
    if (!s->panes) return;
    for (uint32_t i = 0; i < PANES_MAX; i++) if (g_panes[i] && g_panes[i]->shell == s->handle) (void)blood_mac_pane_drop(g_panes[i]->handle);
    free(s->panes);
    s->panes = NULL;
}
