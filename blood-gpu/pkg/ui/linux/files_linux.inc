// The file panels, what a file is, and stubs for what only the Mac host carries between apps, for menu_host.blood and
// drag.blood. Included at the end of shell_linux.c.
//
// The panel is Zenity's, a program that GNOME brings along: it runs beside the app, and a thread waits for it.

enum { PARCELS_MAX = 64, PARCEL_IMAGE_SIDE = 16384 };
#define PARCEL_IMAGE_BYTES (64uLL * 1024uLL * 1024uLL)
#define PARCEL_TEXT_BYTES (1024uLL * 1024uLL)
enum { PANEL_SAVE = 1, PANEL_FILES = 2, PANEL_FOLDERS = 4, PANEL_MANY = 8 };
enum { KIND_IMAGE = 0, KIND_TEXT = 1, KIND_FOLDER = 2, KIND_OTHER = 3 };
enum { STATE_LISTED = 0, STATE_READY = 1, STATE_TOO_LARGE = 2, STATE_UNREADABLE = 3 };

// Bytes that grow.
typedef struct { uint8_t *at; size_t len, cap; } OwnBytes;
static void add_bytes(OwnBytes *b, const void *from, size_t len) {
    if (b->len + len > b->cap) {
        size_t cap = (b->len + len) * 2u + 256u;
        uint8_t *grown = realloc(b->at, cap);
        if (!grown) return;
        b->at = grown;
        b->cap = cap;
    }
    if (len) memcpy(b->at + b->len, from, len);
    b->len += len;
}
static void add_number(OwnBytes *b, uint32_t n) { add_bytes(b, (const uint8_t[4]){ (uint8_t)n, (uint8_t)(n >> 8), (uint8_t)(n >> 16), (uint8_t)(n >> 24) }, 4u); }
static void add_words(OwnBytes *b, const char *text, size_t len) { add_number(b, (uint32_t)len); add_bytes(b, text, len); }

typedef struct OwnAnswer { struct OwnAnswer *next; uint32_t token; OwnBytes paths; } OwnAnswer;
static pthread_mutex_t g_answers_mu = PTHREAD_MUTEX_INITIALIZER;

typedef struct { uint64_t host; uint32_t token; char *args[24]; uint32_t count; } Panel;

static void add_arg(Panel *p, const char *option, OwnWords value) {
    if (p->count + 1u >= sizeof p->args / sizeof *p->args) return;
    size_t head = strlen(option);
    char *arg = malloc(head + value.len + 1u);
    if (!arg) return;
    memcpy(arg, option, head);
    if (value.len) memcpy(arg + head, value.at, value.len);
    arg[head + value.len] = 0;
    p->args[p->count++] = arg;
}

static void free_panel(Panel *p) {
    for (uint32_t i = 0u; i < p->count; i++) free(p->args[i]);
    free(p);
}

static void *panel_thread(void *ctx) {
    Panel *p = ctx;
    OwnBytes said = { 0 }, paths = { 0 };
    int ends[2] = { -1, -1 };
    pid_t child = pipe(ends) == 0 ? fork() : -1;
    if (child == 0) {
        (void)dup2(ends[1], STDOUT_FILENO);
        for (int fd = STDERR_FILENO + 1; fd < 1024; fd++) (void)close(fd);
        (void)execvp(p->args[0], p->args);
        _exit(127);
    }
    if (ends[1] >= 0) (void)close(ends[1]);
    uint8_t part[4096];
    for (ssize_t n = 0; child > 0 && ((n = read(ends[0], part, sizeof part)) > 0 || (n < 0 && errno == EINTR));) if (n > 0) add_bytes(&said, part, (size_t)n);
    if (ends[0] >= 0) (void)close(ends[0]);
    int status = 1;
    if (child > 0) while (waitpid(child, &status, 0) < 0 && errno == EINTR) {}
    if (child < 0 || (WIFEXITED(status) && WEXITSTATUS(status) == 127)) fprintf(stderr, "blood ui: choosing files needs zenity\n");
    if (child > 0 && WIFEXITED(status) && WEXITSTATUS(status) == 0) {
        // One path on each line.
        for (size_t from = 0u; from < said.len;) {
            const uint8_t *end = memchr(said.at + from, '\n', said.len - from);
            size_t to = end ? (size_t)(end - said.at) : said.len;
            if (to > from && said.at[from] == '/') add_words(&paths, (const char *)said.at + from, to - from);
            from = to + 1u;
        }
    }
    free(said.at);
    {
        BORROW_SHELL(s, p->host);
        if (s) {
            bool chose = paths.len > 0u;
            OwnAnswer *answer = chose ? calloc(1u, sizeof *answer) : NULL;
            if (answer) {
                *answer = (OwnAnswer){ .token = p->token, .paths = paths };
                paths = (OwnBytes){ 0 };
                pthread_mutex_lock(&g_answers_mu);
                answer->next = s->answers;
                s->answers = answer;
                pthread_mutex_unlock(&g_answers_mu);
            }
            push_answer(s, UI_ANSWER_DIALOG, answer ? 1u : 0u, p->token);
            signal_wake(s);
        }
    }
    free(paths.at);
    free_panel(p);
    return NULL;
}

static void open_files(LinuxShell *s, uint64_t host, uint32_t token, const uint8_t *bytes, uint64_t len, bool photos) {
    OwnWire w = { .at = bytes, .end = bytes + len };
    Panel *p = calloc(1u, sizeof *p);
    pthread_t thread;
    if (!p) { push_answer(s, UI_ANSWER_DIALOG, 0u, token); return; }
    p->host = host;
    p->token = token;
    add_arg(p, "zenity", (OwnWords){ 0 });
    add_arg(p, "--file-selection", (OwnWords){ 0 });
    add_arg(p, "--separator=\n", (OwnWords){ 0 });
    if (photos) {
        add_arg(p, "--multiple", (OwnWords){ 0 });
        add_arg(p, "--file-filter=Pictures | *.png *.jpg *.jpeg *.gif *.webp", (OwnWords){ 0 });
    } else {
        uint32_t how = wire_number(&w, 1u);
        OwnWords message = wire_words(&w, 4u);
        (void)wire_words(&w, 4u); // The words of the button, which Zenity chooses.
        OwnWords directory = wire_words(&w, 4u), name = wire_words(&w, 4u);
        if (message.len) add_arg(p, "--title=", message);
        if (how & PANEL_SAVE) add_arg(p, "--save", (OwnWords){ 0 });
        else if ((how & PANEL_FOLDERS) && !(how & PANEL_FILES)) add_arg(p, "--directory", (OwnWords){ 0 });
        if (how & PANEL_MANY) add_arg(p, "--multiple", (OwnWords){ 0 });
        char start[PATH_MAX];
        int n = snprintf(start, sizeof start, "%.*s%s%.*s", (int)directory.len, directory.len ? (const char *)directory.at : "",
                         directory.len ? "/" : "", (int)name.len, name.len ? (const char *)name.at : "");
        if (n > 0 && (size_t)n < sizeof start) add_arg(p, "--filename=", (OwnWords){ (const uint8_t *)start, (uint32_t)n });
        OwnBytes types = { 0 };
        while (!w.bad && w.at < w.end) {
            OwnWords type = wire_words(&w, 4u);
            if (w.bad || type.len == 0u) continue;
            add_bytes(&types, " *.", 3u);
            add_bytes(&types, type.at, type.len);
        }
        if (types.len) add_arg(p, "--file-filter=", (OwnWords){ types.at, (uint32_t)types.len });
        free(types.at);
    }
    if (w.bad || pthread_create(&thread, NULL, panel_thread, p) != 0) {
        free_panel(p);
        push_answer(s, UI_ANSWER_DIALOG, 0u, token);
        return;
    }
    (void)pthread_detach(thread);
}

// The chosen paths, each after its length. Without `out` only their size; reading them forgets them.
uint64_t blood_ui_answers(uint64_t host, uint64_t token, uint8_t *out, uint64_t cap) {
    BORROW_SHELL(s, host);
    if (!s) return 0uLL;
    pthread_mutex_lock(&g_answers_mu);
    OwnAnswer **at = &s->answers;
    while (*at && (*at)->token != (uint32_t)token) at = &(*at)->next;
    OwnAnswer *answer = *at;
    uint64_t len = answer ? answer->paths.len : 0uLL;
    if (answer && out && cap >= len && cap > 0uLL) {
        memcpy(out, answer->paths.at, (size_t)len);
        *at = answer->next;
        free(answer->paths.at);
        free(answer);
    }
    pthread_mutex_unlock(&g_answers_mu);
    return len;
}

static void free_answers(LinuxShell *s) {
    while (s->answers) {
        OwnAnswer *answer = s->answers;
        s->answers = answer->next;
        free(answer->paths.at);
        free(answer);
    }
}

// ---- What a file is

static bool ends_in(const char *path, const char *const *endings) {
    const char *dot = strrchr(path, '.');
    if (!dot || strchr(dot, '/')) return false;
    for (; *endings; endings++) if (strcasecmp(dot + 1, *endings) == 0) return true;
    return false;
}

// UTF-8 without control characters other than tabs and line ends.
static bool is_plain_text(const uint8_t *at, size_t len) {
    if (ui_utf8_clamp(at, len, len) != len) return false;
    for (size_t i = 0u; i < len; i++) if ((at[i] < 32u && at[i] != '\n' && at[i] != '\r' && at[i] != '\t') || at[i] == 127u) return false;
    return true;
}

static void look_at_file(OwnBytes *all, const char *path) {
    static const char *const pictures[] = { "png", "jpg", "jpeg", "gif", "webp", "bmp", "tif", "tiff", "heic", "avif", "ico", NULL };
    uint32_t kind = KIND_OTHER, state = STATE_UNREADABLE, w = 0u, h = 0u;
    uint64_t bytes = 0uLL;
    struct stat info;
    if (stat(path, &info) == 0) {
        if (S_ISDIR(info.st_mode)) { kind = KIND_FOLDER; state = STATE_READY; }
        else if (S_ISREG(info.st_mode)) {
            bytes = (uint64_t)info.st_size;
            if (ends_in(path, pictures)) {
                kind = KIND_IMAGE;
                if (bytes > PARCEL_IMAGE_BYTES) state = STATE_TOO_LARGE;
                else if (picture_size(path, &w, &h)) state = w > PARCEL_IMAGE_SIDE || h > PARCEL_IMAGE_SIDE ? STATE_TOO_LARGE : STATE_READY;
            } else if (bytes > PARCEL_TEXT_BYTES) state = STATE_READY;
            else {
                int fd = open(path, O_RDONLY | O_CLOEXEC);
                uint8_t *text = fd >= 0 ? malloc((size_t)bytes + 1u) : NULL;
                size_t len = 0u;
                for (ssize_t n; text && len < bytes && (n = read(fd, text + len, (size_t)bytes - len)) > 0;) len += (size_t)n;
                if (text) { state = STATE_READY; kind = is_plain_text(text, len) ? KIND_TEXT : KIND_OTHER; }
                free(text);
                if (fd >= 0) (void)close(fd);
            }
        }
    }
    add_number(all, kind);
    add_number(all, state);
    add_number(all, w);
    add_number(all, h);
    add_number(all, bytes > UINT32_MAX ? UINT32_MAX : (uint32_t)bytes);
    add_number(all, (uint32_t)strlen(path) + 5u);
    add_bytes(all, "file:", 5u);
    add_bytes(all, path, strlen(path));
    const char *slash = strrchr(path, '/');
    const char *name = slash ? slash + 1 : path;
    add_words(all, name, strlen(name));
}

// Without `out` it looks at the files, each path after its length, and only returns the size of what it found.
uint64_t blood_ui_look_at(const uint8_t *paths, uint64_t len, uint8_t *out, uint64_t cap) {
    static _Thread_local OwnBytes looked;
    if (cap == 0uLL) {
        looked.len = 0u;
        OwnWire w = { .at = paths, .end = paths + len };
        for (uint32_t i = 0u; i < PARCELS_MAX && w.at < w.end; i++) {
            OwnWords path = wire_words(&w, 4u);
            char text[PATH_MAX];
            if (w.bad) break;
            if (path.len == 0u || path.len >= sizeof text || path.at[0] != '/') continue;
            memcpy(text, path.at, path.len);
            text[path.len] = 0;
            look_at_file(&looked, text);
        }
    } else if (out && cap >= looked.len && looked.len) memcpy(out, looked.at, looked.len);
    return looked.len;
}

// ---- Not on Linux yet: dragging in and out, pictures from the clipboard, and holding back a logout

uint64_t blood_ui_parcels(uint64_t host, uint64_t from, uint8_t *out, uint64_t cap) { (void)host; (void)from; (void)out; (void)cap; return 0uLL; }
uint64_t blood_ui_answer_drop(uint64_t host, uint64_t takes) { (void)host; (void)takes; return 0uLL; }
uint64_t blood_ui_send_parcel(uint64_t host, float x, float y, float w, float h, float radius, const uint8_t *parcel, uint64_t len) {
    (void)host; (void)x; (void)y; (void)w; (void)h; (void)radius; (void)parcel; (void)len;
    return 0uLL;
}
uint64_t blood_ui_lend_files(uint64_t host, uint64_t movable, const uint8_t *files, uint64_t len) { (void)host; (void)movable; (void)files; (void)len; return 0uLL; }
uint64_t blood_ui_lent(uint64_t host) { (void)host; return 0uLL; }
uint64_t blood_ui_save_parcel(uint64_t id, const uint8_t *path, uint64_t len) { (void)id; (void)path; (void)len; return 0uLL; }
uint64_t blood_ui_release_parcel(uint64_t id) { (void)id; return 0uLL; }
uint64_t blood_ui_refuse_quit(void) { return 0uLL; }
uint64_t blood_ui_remember_place(uint64_t host, const uint8_t *name, uint64_t len) { (void)host; (void)name; (void)len; return 0uLL; }
uint64_t blood_ui_set_text_spots(uint64_t host, const TextSpot *spots, uint64_t count) { (void)host; (void)spots; (void)count; return 0uLL; }
