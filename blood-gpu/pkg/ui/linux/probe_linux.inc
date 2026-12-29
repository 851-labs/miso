// What the HUD, the bench and scripted replays ask of the host, for window/probe.blood: when frames were made, clocks
// that stop, and a clipboard of their own. Included at the end of shell_linux.c.
//
// Nobody says when the display showed a frame, so `shown_ns` stays 0.

// As ui.FrameReceipt.
typedef struct { uint64_t seq, submit_ns, shown_ns, wait_ns, gpu_ns, draws; } ProbeFrame;
enum { PROBE_CAP = 512 };
static pthread_mutex_t g_probe_mu = PTHREAD_MUTEX_INITIALIZER;
static ProbeFrame g_probe[PROBE_CAP];
static uint64_t g_probe_seq, g_probe_read;
static atomic_bool g_probe_on;

static void probe_frame(uint64_t us) {
    if (!atomic_load(&g_probe_on)) return;
    pthread_mutex_lock(&g_probe_mu);
    uint64_t seq = ++g_probe_seq;
    g_probe[seq % PROBE_CAP] = (ProbeFrame){ .seq = seq, .submit_ns = blood_ui_probe_clock(), .gpu_ns = us * 1000uLL };
    pthread_mutex_unlock(&g_probe_mu);
}

void blood_ui_probe_enable(uint64_t on) { atomic_store(&g_probe_on, on != 0uLL); }
uint64_t blood_ui_probe_count(void) {
    pthread_mutex_lock(&g_probe_mu);
    uint64_t seq = g_probe_seq;
    pthread_mutex_unlock(&g_probe_mu);
    return seq;
}
// Moves the records into `out`, oldest first.
uint64_t blood_ui_probe_read(ProbeFrame *out, uint64_t cap) {
    uint64_t n = 0uLL;
    pthread_mutex_lock(&g_probe_mu);
    if (g_probe_seq - g_probe_read > PROBE_CAP) g_probe_read = g_probe_seq - PROBE_CAP;
    while (out && n < cap && g_probe_read < g_probe_seq) out[n++] = g_probe[++g_probe_read % PROBE_CAP];
    pthread_mutex_unlock(&g_probe_mu);
    return n;
}

uint64_t blood_ui_probe_clock(void) {
    uint64_t stopped = atomic_load(&g_clock_stopped_ns);
    return stopped ? stopped : mono_ns();
}
void blood_ui_hide_time(uint64_t ns) { (void)atomic_fetch_add(&g_clock_skew_ns, ns); }
void blood_ui_stop_clock(uint64_t ns) { atomic_store(&g_clock_stopped_ns, ns); }
// A window without a screen always waits for its pictures here.
void blood_ui_late_pictures(uint64_t on) { (void)on; }

// No tool captures a window by its number here.
uint64_t blood_ui_window_number(uint64_t host) { (void)host; return 0uLL; }
// The most frames a second its display can show, or 0.
uint64_t blood_ui_refresh_hz(uint64_t host) { (void)host; return 0uLL; }
// The room inside the window, in its own points: the width in the upper half.
uint64_t blood_ui_content_size(uint64_t host) {
    BORROW_SHELL(s, host);
    if (!s) return 0uLL;
    float scale = s->ui_scale > 0.0f ? s->ui_scale : 1.0f;
    return (uint64_t)lroundf((float)s->w_pt / scale) << 32 | (uint32_t)lroundf((float)s->h_pt / scale);
}

// For tests: from now on every window has a clipboard of its own, which holds `bytes`. Without a type it goes away.
uint64_t blood_ui_private_board(const uint8_t *type, uint64_t type_len, const uint8_t *bytes, uint64_t len, uint64_t more) {
    (void)more;
    if (type_len == 0uLL) { atomic_store(&g_own_board, false); return 1uLL; }
    static const char text[] = "public.utf8-plain-text";
    if (!type || (len > 0uLL && !bytes)) return 0uLL;
    atomic_store(&g_own_board, true);
    bool is_text = type_len == sizeof text - 1u && memcmp(type, text, sizeof text - 1u) == 0;
    // Anything else can't be pasted here yet, and leaves no text.
    return own_board_write(bytes, is_text ? (size_t)len : 0u);
}

// A Mac app can be a pane of another one.
void blood_mac_pane_arrive(void) {}
