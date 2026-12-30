// The liquid that runs down the window (fluid.blood). Included by metal_mac.m.
//
// The last quads of a frame say where its walls are and where more comes in. The fluid itself is a grid of thickness
// and speed that stays on the GPU. fluid_draw moves it on by the time that passed, in steps that are short enough for
// its surface tension, and draws the tiles where there is something to see.

#define QUAD_FLUID 8u
#define FLUID_TILE 16u
// The kind of the first quad, and of those that a frame's preparation has to look for.
enum { FLUID_Q_FRAME = 0u, FLUID_Q_WALL = 1u, FLUID_Q_BAR = 2u, FLUID_Q_FLYING = 5u, FLUID_Q_SHIFT = 6u };

static const float FLUID_STEP_SECONDS = 1.0f / 3600.0f;
// How much comes in at once, and after how many steps the tiles are looked for anew.
static const float FLUID_INFLOW_SECONDS = 1.0f / 60.0f;
enum { FLUID_STEPS_PER_LIST = 8 };
static const float FLUID_MIN_CELL_PT = 0.75f;
static const float FLUID_MAX_CELLS = 3.0e6f;
// How long a stain can be seen.
static const float FLUID_STAIN_SECONDS = 38.0f;

// As in shaders.metal.inc.
typedef struct FluidUniforms {
    uint32_t grid[2];
    uint32_t quads;
    float    cell, dt, top, fade, dim, inflow;
    uint32_t lands, air, airs;
} FluidUniforms;

// How many there are at the end of a frame's quads.
static uint32_t fluid_count(const QuadInst *quads, uint32_t n) {
    uint32_t out = 0u;
    while (quads && out < n && quads[n - 1u - out].kind == QUAD_FLUID) out++;
    return out;
}

static bool fluid_kernels(FluidState *l, id<MTLLibrary> library) {
    if (l->library == library) return true;
    static NSString *const names[FLUID_KERNEL_COUNT] = {
        @"fluid_clear", @"fluid_walls", @"fluid_shift", @"fluid_settle", @"fluid_mark", @"fluid_mark_tile", @"fluid_no_tiles",
        @"fluid_list", @"fluid_land", @"fluid_press", @"fluid_push", @"fluid_flow", @"fluid_limit", @"fluid_move", @"fluid_show_dry", @"fluid_show",
    };
    for (int i = 0; i < FLUID_KERNEL_COUNT; i++) {
        NSError *err = nil;
        id<MTLFunction> f = [library newFunctionWithName:names[i]];
        l->kernels[i] = f ? [library.device newComputePipelineStateWithFunction:f error:&err] : nil;
        if (l->kernels[i]) continue;
        fprintf(stderr, "ui metal fluid error: %s: %s\n", names[i].UTF8String, err.localizedDescription.UTF8String ?: "missing");
        return false;
    }
    l->library = library;
    return true;
}

// Makes room for a window of this size. What was there stays where it was. Says whether all of it is new.
static bool fluid_room(FluidState *l, id<MTLDevice> device, id<MTLCommandBuffer> cb, float w, float h, bool *fresh) {
    float cell = fmaxf(FLUID_MIN_CELL_PT, sqrtf(w * h / FLUID_MAX_CELLS));
    if (cell > FLUID_MIN_CELL_PT) cell = ceilf(cell * 8.0f) / 8.0f;
    // A window that is being resized doesn't need a new one for each size.
    uint32_t wide = (uint32_t)ceilf(ceilf(w / 192.0f) * 192.0f / cell / FLUID_TILE) * FLUID_TILE;
    uint32_t high = (uint32_t)ceilf(ceilf(h / 192.0f) * 192.0f / cell / FLUID_TILE) * FLUID_TILE;
    *fresh = false;
    if (l->height[0] && l->cell == cell && l->wide >= wide && l->high >= high && l->wide <= wide * 2u && l->high <= high * 2u) return true;
    FluidState old = *l;
    NSUInteger n = (NSUInteger)wide * high, tiles = n / (FLUID_TILE * FLUID_TILE);
    MTLResourceOptions gpu = MTLResourceStorageModePrivate;
    for (int i = 0; i < 2; i++) {
        l->height[i] = [device newBufferWithLength:n * sizeof(float) options:gpu];
        l->speed[i] = [device newBufferWithLength:n * 4u options:gpu];
        l->wet[i] = [device newBufferWithLength:n * 2u options:gpu];
    }
    l->walls = [device newBufferWithLength:n * 4u options:gpu];
    l->scratch = [device newBufferWithLength:n * sizeof(float) options:gpu];
    l->flow = [device newBufferWithLength:n * 4u options:gpu];
    l->tiles = [device newBufferWithLength:tiles * 2u * sizeof(uint32_t) options:gpu];
    l->marks = [device newBufferWithLength:tiles * sizeof(uint32_t) options:gpu];
    l->counts = [device newBufferWithLength:12u * sizeof(uint32_t) options:gpu];
    if (!l->height[0] || !l->height[1] || !l->speed[0] || !l->speed[1] || !l->wet[0] || !l->wet[1] || !l->walls || !l->scratch
        || !l->flow || !l->tiles || !l->marks || !l->counts) {
        l->height[0] = nil;
        return false;
    }
    l->wide = wide;
    l->high = high;
    l->cell = cell;
    l->at = 0u;
    l->walls_hash = 0u;
    *fresh = true;

    id<MTLComputeCommandEncoder> enc = [cb computeCommandEncoder];
    [enc setComputePipelineState:l->kernels[FLUID_KERNEL_CLEAR]];
    for (NSUInteger i = 0; i < 2; i++) {
        [enc setBuffer:l->height[i] offset:0 atIndex:2u + i];
        [enc setBuffer:l->speed[i] offset:0 atIndex:4u + i];
        [enc setBuffer:l->wet[i] offset:0 atIndex:6u + i];
    }
    [enc dispatchThreads:MTLSizeMake(n, 1, 1) threadsPerThreadgroup:MTLSizeMake(256, 1, 1)];
    [enc endEncoding];
    id<MTLBlitCommandEncoder> blit = [cb blitCommandEncoder];
    [blit fillBuffer:l->marks range:NSMakeRange(0, l->marks.length) value:0];
    if (old.height[0] && old.cell == cell) {
        *fresh = false;
        uint32_t w_both = MIN(old.wide, wide), h_both = MIN(old.high, high);
        id<MTLBuffer> from[3] = { old.height[old.at], old.speed[old.at], old.wet[old.at] };
        const NSUInteger size[3] = { 4u, 4u, 2u };
        for (int f = 0; f < 3; f++) for (int i = 0; i < 2; i++) for (uint32_t y = 0; y < h_both; y++) {
            id<MTLBuffer> to = f == 0 ? l->height[i] : f == 1 ? l->speed[i] : l->wet[i];
            [blit copyFromBuffer:from[f] sourceOffset:(NSUInteger)y * old.wide * size[f] toBuffer:to
               destinationOffset:(NSUInteger)y * wide * size[f] size:w_both * size[f]];
        }
    }
    [blit endEncoding];
    return true;
}

static void fluid_bind(const FluidState *l, id<MTLComputeCommandEncoder> enc) {
    [enc setBuffer:l->height[l->at] offset:0 atIndex:2];
    [enc setBuffer:l->height[1u - l->at] offset:0 atIndex:3];
    [enc setBuffer:l->speed[l->at] offset:0 atIndex:4];
    [enc setBuffer:l->speed[1u - l->at] offset:0 atIndex:5];
    [enc setBuffer:l->wet[0] offset:0 atIndex:6];
    [enc setBuffer:l->wet[1] offset:0 atIndex:7];
}
static void fluid_cells(const FluidState *l, id<MTLComputeCommandEncoder> enc, int kernel) {
    [enc setComputePipelineState:l->kernels[kernel]];
    [enc dispatchThreads:MTLSizeMake(l->wide, l->high, 1) threadsPerThreadgroup:MTLSizeMake(16, 16, 1)];
}
static void fluid_row(const FluidState *l, id<MTLComputeCommandEncoder> enc, int kernel, NSUInteger n) {
    [enc setComputePipelineState:l->kernels[kernel]];
    [enc dispatchThreads:MTLSizeMake(n, 1, 1) threadsPerThreadgroup:MTLSizeMake(64, 1, 1)];
}
// `seen` is for the tiles with something to see, and otherwise it is those with fluid.
static void fluid_tiles(const FluidState *l, id<MTLComputeCommandEncoder> enc, int kernel, bool seen) {
    NSUInteger all = (NSUInteger)l->wide * l->high / (FLUID_TILE * FLUID_TILE);
    [enc setComputePipelineState:l->kernels[kernel]];
    [enc setBuffer:l->tiles offset:seen ? all * sizeof(uint32_t) : 0u atIndex:11];
    [enc dispatchThreadgroupsWithIndirectBuffer:l->counts indirectBufferOffset:seen ? 16u : 0u threadsPerThreadgroup:MTLSizeMake(FLUID_TILE, FLUID_TILE, 1)];
    [enc setBuffer:l->tiles offset:0 atIndex:11];
}
static void fluid_list(const FluidState *l, id<MTLComputeCommandEncoder> enc, bool all) {
    if (all) fluid_cells(l, enc, FLUID_KERNEL_MARK);
    else fluid_tiles(l, enc, FLUID_KERNEL_MARK_TILE, false);
    fluid_row(l, enc, FLUID_KERNEL_NO_TILES, 12u);
    fluid_row(l, enc, FLUID_KERNEL_LIST, (NSUInteger)l->wide * l->high / (FLUID_TILE * FLUID_TILE));
}

static uint64_t fluid_walls_hash(const QuadInst *quads, uint32_t n) {
    uint64_t hash = 14695981039346656037ull;
    for (uint32_t i = 0; i < n; i++) {
        const QuadInst *q = &quads[i];
        if (q->flags != FLUID_Q_WALL && q->flags != FLUID_Q_BAR) continue;
        const uint8_t *bytes = (const uint8_t *)q;
        for (size_t b = 0; b < sizeof(QuadInst); b++) hash = (hash ^ bytes[b]) * 1099511628211ull;
    }
    return hash;
}

static bool fluid_draw(UiMetal *m, id<MTLCommandBuffer> cb, id<MTLTexture> target, const UiLastFrame *f, const UiMetalPipelines *psos) {
    FluidState *l = &m->fluid;
    if (f->fluid_n == 0u) {
        // A command buffer keeps what it still reads.
        if (l->height[0]) *l = (FluidState){ 0 };
        return true;
    }
    const QuadInst *quads = (const QuadInst *)m->slots[f->ri].quads.items + f->fluid_start;
    NSUInteger from = (NSUInteger)f->fluid_start * sizeof(QuadInst);
    float w = quads[0].rect.x, h = quads[0].rect.y, top = quads[0].rect.z, passed = quads[0].rect.w;
    if (quads[0].flags != FLUID_Q_FRAME || !(w > 0.0f) || !(h > 0.0f)) return true;
    bool fresh = false;
    if (!fluid_kernels(l, psos->library) || !fluid_room(l, m->device, cb, w, h, &fresh)) return false;

    // The same frame can be drawn more than once, as for a screenshot.
    bool again = l->frame == quads[0].clip.w && !fresh;
    l->frame = quads[0].clip.w;
    if (again) passed = 0.0f;
    FluidUniforms u = {
        .grid = { l->wide, l->high }, .quads = f->fluid_n, .cell = l->cell, .dt = FLUID_STEP_SECONDS, .top = top,
        .fade = expf(-passed / FLUID_STAIN_SECONDS), .dim = quads[0].clip.x, .lands = again ? 0u : 1u,
    };
    for (uint32_t i = 0; i < f->fluid_n; i++) {
        if (quads[i].flags != FLUID_Q_FLYING) continue;
        if (u.airs++ == 0u) u.air = i;
    }
    id<MTLComputeCommandEncoder> enc = [cb computeCommandEncoder];
    if (!enc) return false;
    [enc setBytes:&u length:sizeof(u) atIndex:0];
    [enc setBuffer:m->slots[f->ri].quads.buffer offset:from atIndex:1];
    fluid_bind(l, enc);
    id<MTLBuffer> const kept[6] = { l->walls, l->scratch, l->flow, l->tiles, l->marks, l->counts };
    for (NSUInteger i = 0; i < 6; i++) [enc setBuffer:kept[i] offset:0 atIndex:8u + i];

    bool shifts = false;
    for (uint32_t i = 0; i < f->fluid_n && !again; i++) shifts = shifts || quads[i].flags == FLUID_Q_SHIFT;
    if (shifts) {
        fluid_cells(l, enc, FLUID_KERNEL_SHIFT);
        fluid_row(l, enc, FLUID_KERNEL_SETTLE, (NSUInteger)l->wide * l->high);
    }
    uint64_t hash = (fluid_walls_hash(quads, f->fluid_n) ^ (uint64_t)(top * 16.0f) << 1) | 1u;
    if (hash != l->walls_hash) fluid_cells(l, enc, FLUID_KERNEL_WALLS);
    l->walls_hash = hash;

    bool all = true;
    while (passed > 0.0f) {
        u.inflow = fminf(passed, FLUID_INFLOW_SECONDS);
        passed -= u.inflow;
        [enc setBytes:&u length:sizeof(u) atIndex:0];
        l->rest += u.inflow;
        int steps = (int)(l->rest / FLUID_STEP_SECONDS);
        l->rest -= (float)steps * FLUID_STEP_SECONDS;
        fluid_list(l, enc, all);
        all = false;
        fluid_tiles(l, enc, FLUID_KERNEL_LAND, false);
        u.lands = 0u;
        for (int i = 0; i < steps; i++) {
            if (i > 0 && i % FLUID_STEPS_PER_LIST == 0) fluid_list(l, enc, false);
            for (int k = FLUID_KERNEL_PRESS; k <= FLUID_KERNEL_MOVE; k++) fluid_tiles(l, enc, k, false);
            l->at = 1u - l->at;
            fluid_bind(l, enc);
        }
    }
    fluid_list(l, enc, true);
    fluid_row(l, enc, FLUID_KERNEL_SHOW_DRY, (NSUInteger)l->wide * l->high);
    fluid_tiles(l, enc, FLUID_KERNEL_SHOW, true);
    [enc endEncoding];

    MTLRenderPassDescriptor *rpd = [MTLRenderPassDescriptor renderPassDescriptor];
    rpd.colorAttachments[0].texture = target;
    rpd.colorAttachments[0].loadAction = MTLLoadActionLoad;
    rpd.colorAttachments[0].storeAction = MTLStoreActionStore;
    id<MTLRenderCommandEncoder> draw = [cb renderCommandEncoderWithDescriptor:rpd];
    if (!draw) return false;
    [draw setRenderPipelineState:psos->state[PIPE_FLUID]];
    [draw setVertexBytes:&u length:sizeof(u) atIndex:0];
    [draw setVertexBuffer:l->tiles offset:0 atIndex:1];
    [draw setVertexBytes:&f->uniforms length:sizeof(f->uniforms) atIndex:2];
    [draw setFragmentBytes:&u length:sizeof(u) atIndex:0];
    [draw setFragmentBuffer:m->slots[f->ri].quads.buffer offset:from atIndex:1];
    [draw setFragmentBuffer:l->scratch offset:0 atIndex:2];
    [draw setFragmentBuffer:l->wet[0] offset:0 atIndex:3];
    [draw setFragmentBuffer:l->walls offset:0 atIndex:4];
    [draw drawPrimitives:MTLPrimitiveTypeTriangle indirectBuffer:l->counts indirectBufferOffset:32u];
    [draw endEncoding];
    return true;
}
