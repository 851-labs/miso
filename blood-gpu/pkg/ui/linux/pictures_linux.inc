// Named pictures, for picture.blood: `View.picture` asks for each one in every frame, a thread decodes it, and the
// next frames draw it as an image. Included in shell_linux.c.
//
// Files are decoded by GdkPixbuf, which every GTK desktop has. Without it, and for what only the Mac host paints, the
// place stays empty.
#include <dlfcn.h>
#include <strings.h>

enum { PICTURE_SIDE = 4096, PICTURE_NAME = 2048, PICTURES_MAX = 512 };
#define PICTURE_BYTES (96uLL * 1024uLL * 1024uLL)
#define PICTURE_FORMAT "%u %u %u %u %f %f %f %f %u %u %n"
static const char picture_tag[] = "picture ";

typedef struct OwnPicture {
    struct OwnPicture *next;
    uint32_t id, w, h, same;
    uint64_t frame;
    char *name;
    uint8_t *pixels;    // decoded and not yet uploaded
    bool taken, done, shown; // by the thread, by the thread, by the GPU
} OwnPicture;

typedef struct OwnPictures {
    pthread_mutex_t mu;
    pthread_cond_t more;
    pthread_t thread;
    bool runs, closed;
    uint64_t frame;
    uint32_t count;
    OwnPicture *all;
    LinuxShell *shell;
} OwnPictures;

// The part of GdkPixbuf that is needed, looked up at run time.
static struct {
    void *(*load)(const char *path, int w, int h, int keep, void **error);
    void *(*turn)(void *);
    int (*width)(const void *), (*height)(const void *), (*row)(const void *), (*lanes)(const void *);
    const uint8_t *(*pixels)(const void *);
    void *(*info)(const char *path, int *w, int *h);
    void (*unref)(void *);
    void (*free_error)(void *);
} g_pixbuf;
static pthread_once_t g_pixbuf_once = PTHREAD_ONCE_INIT;

static void find_pixbuf(void) {
    void *lib = dlopen("libgdk_pixbuf-2.0.so.0", RTLD_NOW | RTLD_LOCAL);
    if (!lib) return;
    *(void **)&g_pixbuf.load = dlsym(lib, "gdk_pixbuf_new_from_file_at_scale");
    *(void **)&g_pixbuf.turn = dlsym(lib, "gdk_pixbuf_apply_embedded_orientation");
    *(void **)&g_pixbuf.width = dlsym(lib, "gdk_pixbuf_get_width");
    *(void **)&g_pixbuf.height = dlsym(lib, "gdk_pixbuf_get_height");
    *(void **)&g_pixbuf.row = dlsym(lib, "gdk_pixbuf_get_rowstride");
    *(void **)&g_pixbuf.lanes = dlsym(lib, "gdk_pixbuf_get_n_channels");
    *(void **)&g_pixbuf.pixels = dlsym(lib, "gdk_pixbuf_read_pixels");
    *(void **)&g_pixbuf.info = dlsym(lib, "gdk_pixbuf_get_file_info");
    *(void **)&g_pixbuf.unref = dlsym(lib, "g_object_unref");
    *(void **)&g_pixbuf.free_error = dlsym(lib, "g_error_free");
    if (!g_pixbuf.turn || !g_pixbuf.width || !g_pixbuf.height || !g_pixbuf.row || !g_pixbuf.lanes || !g_pixbuf.pixels || !g_pixbuf.info
        || !g_pixbuf.unref || !g_pixbuf.free_error) g_pixbuf.load = NULL;
}

// How large the picture in the file is. False if it is none.
static bool picture_size(const char *path, uint32_t *w, uint32_t *h) {
    (void)pthread_once(&g_pixbuf_once, find_pixbuf);
    int wide = 0, high = 0;
    if (!g_pixbuf.load || !g_pixbuf.info(path, &wide, &high) || wide <= 0 || high <= 0) return false;
    *w = (uint32_t)wide;
    *h = (uint32_t)high;
    return true;
}

// Fills `w` by `h` with the middle of the file's picture, as straight RGBA. The caller frees it.
static uint8_t *picture_file(const char *path, uint32_t w, uint32_t h) {
    uint32_t wide = 0u, high = 0u;
    if (!picture_size(path, &wide, &high)) return NULL;
    // The header may count the sides before the picture is turned, so it has to cover either way.
    double by = fmax(fmax((double)w / wide, (double)h / high), fmax((double)w / high, (double)h / wide));
    if (by > 1.0) by = 1.0;
    void *error = NULL;
    void *image = g_pixbuf.load(path, (int)fmax(1.0, ceil(wide * by)), (int)fmax(1.0, ceil(high * by)), 1, &error);
    if (!image) { if (error) g_pixbuf.free_error(error); return NULL; }
    void *turned = g_pixbuf.turn(image);
    if (turned) { g_pixbuf.unref(image); image = turned; }
    int iw = g_pixbuf.width(image), ih = g_pixbuf.height(image), row = g_pixbuf.row(image), lanes = g_pixbuf.lanes(image);
    const uint8_t *from = g_pixbuf.pixels(image);
    uint8_t *out = iw > 0 && ih > 0 && lanes >= 3 && from ? malloc((size_t)w * h * 4u) : NULL;
    if (out) {
        double fit = fmax((double)w / iw, (double)h / ih), x0 = (iw - w / fit) / 2.0, y0 = (ih - h / fit) / 2.0;
        for (uint32_t y = 0u; y < h; y++) {
            double sy = fmin(fmax(y0 + (y + 0.5) / fit - 0.5, 0.0), ih - 1.0);
            int ya = (int)sy, yb = ya + 1 < ih ? ya + 1 : ya;
            for (uint32_t x = 0u; x < w; x++) {
                double sx = fmin(fmax(x0 + (x + 0.5) / fit - 0.5, 0.0), iw - 1.0);
                int xa = (int)sx, xb = xa + 1 < iw ? xa + 1 : xa;
                double fx = sx - xa, fy = sy - ya;
                uint8_t *to = out + ((size_t)y * w + x) * 4u;
                for (int c = 0; c < 4; c++) {
                    if (c >= lanes) { to[c] = 255u; continue; }
                    double top = from[(size_t)ya * row + xa * lanes + c] * (1.0 - fx) + from[(size_t)ya * row + xb * lanes + c] * fx;
                    double low = from[(size_t)yb * row + xa * lanes + c] * (1.0 - fx) + from[(size_t)yb * row + xb * lanes + c] * fx;
                    to[c] = (uint8_t)lround(top * (1.0 - fy) + low * fy);
                }
            }
        }
    }
    g_pixbuf.unref(image);
    return out;
}

static uint8_t *paint_picture(const char *name, uint32_t w, uint32_t h) {
    return strncmp(name, "file:", 5u) == 0 ? picture_file(name + 5, w, h) : NULL;
}

static void *picture_thread(void *ctx) {
    OwnPictures *all = ctx;
    pthread_mutex_lock(&all->mu);
    while (!all->closed) {
        OwnPicture *p = all->all;
        while (p && p->taken) p = p->next;
        if (!p) { pthread_cond_wait(&all->more, &all->mu); continue; }
        // A picture that is taken and not done is never freed.
        p->taken = true;
        pthread_mutex_unlock(&all->mu);
        uint8_t *pixels = paint_picture(p->name, p->w, p->h);
        pthread_mutex_lock(&all->mu);
        p->pixels = pixels;
        p->done = true;
        if (pixels && !all->closed) {
            pthread_mutex_unlock(&all->mu);
            ui_linux_request_repaint(all->shell);
            pthread_mutex_lock(&all->mu);
        }
    }
    pthread_mutex_unlock(&all->mu);
    return NULL;
}

static void free_picture(OwnPicture *p) {
    free(p->pixels);
    free(p->name);
    free(p);
}

// Lets go of what no frame has shown lately, once all of them take too much.
static void trim_pictures(LinuxShell *s, OwnPictures *all) {
    uint64_t bytes = 0uLL;
    for (OwnPicture *p = all->all; p; p = p->next) bytes += (uint64_t)p->w * p->h * 4u;
    while (bytes > PICTURE_BYTES || all->count >= PICTURES_MAX) {
        OwnPicture **oldest = NULL;
        for (OwnPicture **at = &all->all; *at; at = &(*at)->next) {
            if ((*at)->frame + 1u >= all->frame || ((*at)->taken && !(*at)->done)) continue;
            if (!oldest || (*at)->frame < (*oldest)->frame) oldest = at;
        }
        if (!oldest) return;
        OwnPicture *p = *oldest;
        *oldest = p->next;
        bytes -= (uint64_t)p->w * p->h * 4u;
        all->count--;
        if (p->shown) ui_gpu_release_image(s->gpu, p->id | UI_IMAGE_PICTURE);
        free_picture(p);
    }
}

static void want_picture(LinuxShell *s, OwnPictures *all, const uint8_t *bytes, uint32_t len) {
    char text[PICTURE_NAME];
    if (len >= sizeof text) return;
    memcpy(text, bytes, len);
    text[len] = 0;
    uint32_t id, w, h, hold, until, same;
    float n[4];
    int at = 0;
    if (sscanf(text + sizeof picture_tag - 1u, PICTURE_FORMAT, &id, &w, &h, &hold, &n[0], &n[1], &n[2], &n[3], &until, &same, &at) != 10 || at == 0) return;
    const char *name = text + sizeof picture_tag - 1u + at;
    if (w == 0u || h == 0u || w > PICTURE_SIDE || h > PICTURE_SIDE || !*name) return;
    OwnPicture *p = all->all;
    while (p && p->id != id) p = p->next;
    if (!p) {
        trim_pictures(s, all);
        if (all->count >= PICTURES_MAX || !(p = calloc(1u, sizeof *p))) return;
        *p = (OwnPicture){ .next = all->all, .id = id, .w = w, .h = h, .same = same, .name = strdup(name) };
        if (!p->name) { free(p); return; }
        all->all = p;
        all->count++;
        if (s->kind == UI_SURFACE_HEADLESS) {
            // A window without a screen draws each frame once, so the picture has to be there.
            p->pixels = paint_picture(p->name, w, h);
            p->taken = p->done = true;
        } else {
            if (!all->runs) all->runs = pthread_create(&all->thread, NULL, picture_thread, all) == 0;
            pthread_cond_signal(&all->more);
        }
    }
    p->frame = all->frame;
    if (p->done && p->pixels) {
        p->shown = ui_gpu_upload_texels(s->gpu, id | UI_IMAGE_PICTURE, p->pixels, (uint64_t)w * h * 4u, w, h, 0u) != 0u;
        free(p->pixels);
        p->pixels = NULL;
    }
}

static void pictures_collect(LinuxShell *s, const UiLinuxScene *scene) {
    if (!scene->icons || !scene->text) return;
    bool counted = false;
    for (uint32_t i = 0u; i < scene->icon_count; i++) {
        const IconRun *run = &scene->icons[i];
        if ((run->kind & UI_ICON_KIND_MASK) != UI_ICON_PREWARM || (uint64_t)run->byte_off + run->byte_len > scene->text_len) continue;
        const uint8_t *text = scene->text + run->byte_off;
        if (run->byte_len < sizeof picture_tag || memcmp(text, picture_tag, sizeof picture_tag - 1u) != 0) continue;
        if (!s->pictures) {
            if (!(s->pictures = calloc(1u, sizeof *s->pictures))) return;
            s->pictures->shell = s;
            pthread_mutex_init(&s->pictures->mu, NULL);
            pthread_cond_init(&s->pictures->more, NULL);
        }
        pthread_mutex_lock(&s->pictures->mu);
        if (!counted) { s->pictures->frame++; counted = true; }
        want_picture(s, s->pictures, text, run->byte_len);
        pthread_mutex_unlock(&s->pictures->mu);
    }
}

static void pictures_close(LinuxShell *s) {
    OwnPictures *all = s->pictures;
    if (!all) return;
    pthread_mutex_lock(&all->mu);
    all->closed = true;
    pthread_cond_signal(&all->more);
    pthread_mutex_unlock(&all->mu);
    if (all->runs) (void)pthread_join(all->thread, NULL);
    while (all->all) {
        OwnPicture *p = all->all;
        all->all = p->next;
        free_picture(p);
    }
    pthread_cond_destroy(&all->more);
    pthread_mutex_destroy(&all->mu);
    free(all);
    s->pictures = NULL;
}
