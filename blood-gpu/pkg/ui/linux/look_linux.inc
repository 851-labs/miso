// How the desktop looks right now, for look.blood: light or dark, the colors of the controls, and whether the window
// has the keyboard. Included at the end of shell_linux.c.
//
// GNOME names no such colors, so these are fixed, in the order of ui.SystemColors in look.blood.
#include <sys/prctl.h>
#include <sys/wait.h>
#include <signal.h>

#define UI_EV_LOOK 20u
// The numbers of `look.blood`.
enum {
    LOOK_DARK = 1u, LOOK_REDUCE_TRANSPARENCY = 8u, LOOK_OVERLAY_SCROLLERS = 16u, LOOK_KEY = 64u, LOOK_ACTIVE = 128u,
    LOOK_KEYBOARD_NAVIGATION = 256u, LOOK_NO_BUTTONS = 1024u, LOOK_READ = 1u << 31,
};
enum { LOOK_COLORS = 32, LOOK_DOUBLE_CLICK_MS = 500 };

// sRGB with straight alpha, 0xRRGGBBAA. Light first, then dark.
static const uint32_t look_colors[2][LOOK_COLORS] = {
    { 0x000000D8u, 0x0000007Fu, 0x00000042u, 0x00000019u, 0x000000FFu, 0x0000007Fu, 0x0000003Fu, 0x0068DAFFu,
      0x0000001Au, 0xFFFFFFFFu, 0xFFFFFFFFu, 0xF6F6F6FFu, 0xFFFFFFFFu, 0xFFFFFFFFu, 0x00000019u, 0x00000014u,
      0x0000000Cu, 0x00000007u, 0x00000002u, 0x007AFFFFu, 0x0064E1FFu, 0xDCDCDCFFu, 0xFFFFFFFFu, 0xB3D7FFFFu,
      0xDCDCDCFFu, 0x0067F47Fu, 0xFFFF00FFu, 0xFF383CFFu, 0xFF8D28FFu, 0xFFCC00FFu, 0x34C759FFu, 0x0088FFFFu },
    { 0xFFFFFFD8u, 0xFFFFFF8Cu, 0xFFFFFF3Fu, 0xFFFFFF19u, 0xFFFFFFFFu, 0xFFFFFF8Cu, 0xFFFFFF3Fu, 0x419CFFFFu,
      0xFFFFFF1Fu, 0x1E1E1EFFu, 0x1E1E1EFFu, 0x282828FFu, 0x1E1E1EFFu, 0xFFFFFF3Fu, 0xFFFFFF19u, 0xFFFFFF14u,
      0xFFFFFF0Cu, 0xFFFFFF07u, 0xFFFFFF02u, 0x007AFFFFu, 0x0059D1FFu, 0x464646FFu, 0xFFFFFFFFu, 0x3F638BFFu,
      0x464646FFu, 0x1AA9FF7Fu, 0xFFFF00FFu, 0xFF4245FFu, 0xFF9230FFu, 0xFFD600FFu, 0x30D158FFu, 0x0091FFFFu },
};

static float look_linear(uint32_t byte) {
    float c = (float)(byte & 255u) / 255.0f;
    return c <= 0.04045f ? c / 12.92f : powf((c + 0.055f) / 1.055f, 2.4f);
}

// Whether the desktop is dark. A thread hears of every change from GNOME's settings.
static atomic_bool g_desktop_dark;
static pthread_once_t g_desktop_once = PTHREAD_ONCE_INIT;

static bool tell_look(void *shell, void *ctx) {
    (void)ctx;
    look_changed((LinuxShell *)shell);
    signal_wake((LinuxShell *)shell);
    return false;
}

static bool names_dark(const char *line) { return strstr(line, "dark") != NULL; }

static void read_desktop(void) {
    FILE *from = popen("gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null", "re");
    if (!from) return;
    char line[128];
    if (fgets(line, sizeof line, from)) atomic_store(&g_desktop_dark, names_dark(line));
    (void)pclose(from);
}

static void *watch_desktop(void *ctx) {
    (void)ctx;
    int ends[2];
    if (pipe(ends) != 0) return NULL;
    pid_t parent = getpid(), child = fork();
    if (child == 0) {
        // It ends with the app.
        (void)prctl(PR_SET_PDEATHSIG, SIGTERM);
        if (getppid() != parent) _exit(1);
        (void)dup2(ends[1], STDOUT_FILENO);
        for (int fd = STDERR_FILENO + 1; fd < 1024; fd++) (void)close(fd);
        (void)execlp("gsettings", "gsettings", "monitor", "org.gnome.desktop.interface", "color-scheme", (char *)NULL);
        _exit(127);
    }
    (void)close(ends[1]);
    // Not a FILE: the end of the program waits for the lock of each one, and this one is always being read.
    char line[128];
    ssize_t n = 0;
    while (child > 0 && (n = read(ends[0], line, sizeof line - 1u)) > 0) {
        line[n] = 0;
        if (atomic_exchange(&g_desktop_dark, names_dark(line)) != names_dark(line)) (void)ui_host_table_for_each(&g_shells, tell_look, NULL);
    }
    (void)close(ends[0]);
    if (child > 0) (void)waitpid(child, NULL, 0);
    return NULL;
}

static void meet_desktop(void) {
    pthread_t thread;
    read_desktop();
    if (pthread_create(&thread, NULL, watch_desktop, NULL) == 0) (void)pthread_detach(thread);
}

// One event waits at a time, until the app has looked.
static void look_changed(LinuxShell *s) {
    if (s->kind == UI_SURFACE_HEADLESS || atomic_exchange(&s->look_pending, true)) return;
    push(s, (HostEvent){ .kind = UI_EV_LOOK, .t_ns = mono_ns() });
}

uint64_t blood_ui_look(uint64_t host, float *out, uint64_t count) {
    BORROW_SHELL(s, host);
    if (!s || !out || count < LOOK_COLORS * 4u) return 0uLL;
    atomic_store(&s->look_pending, false);
    bool screen = s->kind != UI_SURFACE_HEADLESS;
    if (screen) {
        (void)pthread_once(&g_desktop_once, meet_desktop);
        s->theme_light = s->look_mode == 0u ? !atomic_load(&g_desktop_dark) : s->look_mode == 1u;
        ui_gpu_set_theme(s->gpu, s->theme_light);
    }
    for (uint32_t i = 0u; i < LOOK_COLORS; i++) {
        uint32_t c = look_colors[s->theme_light ? 0 : 1][i];
        for (uint32_t lane = 0u; lane < 3u; lane++) out[i * 4u + lane] = look_linear(c >> (24u - lane * 8u));
        out[i * 4u + 3u] = (float)(c & 255u) / 255.0f;
    }
    uint64_t flags = LOOK_READ | LOOK_OVERLAY_SCROLLERS | LOOK_KEYBOARD_NAVIGATION | LOOK_REDUCE_TRANSPARENCY;
    if (!s->theme_light) flags |= LOOK_DARK;
    if (!screen || s->focused) flags |= LOOK_KEY | LOOK_ACTIVE;
    if (s->fullscreen) flags |= LOOK_NO_BUTTONS;
    return flags | (uint64_t)LOOK_DOUBLE_CLICK_MS << 32;
}

// 0 follows the desktop, 1 stays light, 2 stays dark.
uint64_t blood_ui_set_appearance(uint64_t host, uint64_t mode) {
    BORROW_SHELL(s, host);
    if (!s || mode > 2uLL) return 0uLL;
    s->look_mode = (uint32_t)mode;
    if (s->kind == UI_SURFACE_HEADLESS) {
        if (mode != 0uLL) s->theme_light = mode == 1uLL;
        push(s, (HostEvent){ .kind = UI_EV_LOOK, .t_ns = mono_ns() });
    } else look_changed(s);
    return 1uLL;
}
