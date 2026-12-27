// Frames for a window of another process. Included by metal_mac.m.
//
// An app in a pane has no layer. It draws into a surface that the GPU can read from both processes, says when the
// picture is finished, and draws the next into another one until the window has let go of this.

enum { SHARED_SURFACES = 4 };

typedef struct SharedSurface {
    IOSurfaceRef surface;
    id<MTLTexture> tex;
    bool lent;  // The window has yet to say that it took it.
} SharedSurface;

struct UiShare {
    SharedSurface all[SHARED_SURFACES];
    UiSharedFrameFn fn;
    void *ctx;
    uint32_t next;
};

bool ui_metal_share_frames(UiMetal *m, UiSharedFrameFn fn, void *ctx) {
    if (!m || m->layer || m->share || !fn) return false;
    m->share = calloc(1, sizeof *m->share);
    if (!m->share) return false;
    m->share->fn = fn;
    m->share->ctx = ctx;
    m->headless = false;
    return true;
}

static void shared_drop(SharedSurface *s) {
    s->tex = nil;
    if (s->surface) CFRelease(s->surface);
    s->surface = NULL;
}

static void share_destroy(UiMetal *m) {
    if (!m->share) return;
    for (uint32_t i = 0; i < SHARED_SURFACES; i++) shared_drop(&m->share->all[i]);
    free(m->share);
    m->share = NULL;
}

void ui_metal_share_took(UiMetal *m, uint32_t ix) {
    if (m && m->share && ix < SHARED_SURFACES) m->share->all[ix].lent = false;
}

// A surface that nobody looks at, in the size of the frame. Gives none while the window is behind.
static id<MTLTexture> share_next(UiMetal *m, uint32_t *ix_out) {
    uint32_t w, h;
    offscreen_target_dims(m, &w, &h);
    if (w == 0u || h == 0u) return nil;
    for (uint32_t k = 0; k < SHARED_SURFACES; k++) {
        uint32_t ix = (m->share->next + k) % SHARED_SURFACES;
        SharedSurface *s = &m->share->all[ix];
        if (s->lent) continue;
        bool fits = s->tex && s->tex.width == w && s->tex.height == h;
        if (fits && IOSurfaceIsInUse(s->surface)) continue;
        if (!fits) {
            shared_drop(s);
            s->surface = IOSurfaceCreate((__bridge CFDictionaryRef)@{
                (id)kIOSurfaceWidth: @(w), (id)kIOSurfaceHeight: @(h), (id)kIOSurfaceBytesPerElement: @4,
                (id)kIOSurfaceBytesPerRow: @(IOSurfaceAlignProperty(kIOSurfaceBytesPerRow, (size_t)w * 4u)),
                (id)kIOSurfacePixelFormat: @((uint32_t)kCVPixelFormatType_32BGRA),
            });
            if (!s->surface) return nil;
            MTLTextureDescriptor *td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:UI_TARGET_FORMAT width:w height:h mipmapped:NO];
            td.usage = MTLTextureUsageRenderTarget | MTLTextureUsageShaderRead;
            td.storageMode = cpu_tex_storage_mode(m->device);
            s->tex = [m->device newTextureWithDescriptor:td iosurface:s->surface plane:0];
            if (!s->tex) { shared_drop(s); return nil; }
        }
        *ix_out = ix;
        return s->tex;
    }
    return nil;
}

// Lends the surface to the window once the GPU has finished it. Goes before `commit`.
static void share_present(UiMetal *m, id<MTLCommandBuffer> cb, uint32_t ix) {
    SharedSurface *s = &m->share->all[ix];
    s->lent = true;
    m->share->next = (ix + 1u) % SHARED_SURFACES;
    UiSharedFrameFn fn = m->share->fn;
    void *ctx = m->share->ctx;
    // The app may go before the GPU is done, and the block keeps the surface until then.
    id surface = (__bridge id)s->surface;
    [cb addCompletedHandler:^(id<MTLCommandBuffer> done) {
        (void)done;
        fn(ctx, ix, (__bridge void *)surface);
    }];
}

// ---- The window's end

// Shows a finished picture in an external slot from the next frame on. The frame on screen stays good to draw again.
bool ui_metal_show_surface(UiMetal *m, uint32_t slot, void *surface) {
    if (!m) return false;
    bool valid = m->last_frame.valid;
    bool ok = ui_metal_set_external(m, slot, ExternalSource_Surface, surface, UI_EXT_PREMULTIPLIED);
    m->last_frame.valid = valid;
    return ok;
}

// The same frame with what the slots have now, without asking the app. False when there is none or the display is behind.
bool ui_metal_draw_again(UiMetal *m) {
    if (!m || !m->last_frame.valid || m->headless) return false;
    if (dispatch_semaphore_wait(m->inflight, DISPATCH_TIME_NOW) != 0) return false;
    return replay_frame(m);
}
