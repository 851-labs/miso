// What rains on the window (liquid.blood). Included by metal_mac.m.
//
// The drops and pools are the last quads of a frame. They are added up in a texture of their own, where those that
// come close run into each other. fs_pour then draws one body where there is enough, lit as something wet.

#define QUAD_DROP 8u

// How many there are at the end of a frame's quads.
static uint32_t liquid_count(const QuadInst *quads, uint32_t n) {
    uint32_t out = 0u;
    while (quads && out < n && quads[n - 1u - out].kind == QUAD_DROP) out++;
    return out;
}

static bool liquid_texture(UiMetal *m, id<MTLTexture> target) {
    if (m->liquid_tex && m->liquid_tex.width == target.width && m->liquid_tex.height == target.height) return true;
    MTLTextureDescriptor *td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA16Float
        width:target.width height:target.height mipmapped:NO];
    td.usage = MTLTextureUsageRenderTarget | MTLTextureUsageShaderRead;
    td.storageMode = MTLStorageModePrivate;
    m->liquid_tex = [m->device newTextureWithDescriptor:td];
    return m->liquid_tex != nil;
}

static bool liquid_draw(UiMetal *m, id<MTLCommandBuffer> cb, id<MTLTexture> target, const UiLastFrame *f, const UiMetalPipelines *psos) {
    if (f->drop_n == 0u) {
        // A command buffer keeps what it still reads.
        m->liquid_tex = nil;
        return true;
    }
    if (!liquid_texture(m, target)) return false;
    MTLRenderPassDescriptor *rpd = [MTLRenderPassDescriptor renderPassDescriptor];
    rpd.colorAttachments[0].texture = m->liquid_tex;
    rpd.colorAttachments[0].loadAction = MTLLoadActionClear;
    rpd.colorAttachments[0].storeAction = MTLStoreActionStore;
    id<MTLRenderCommandEncoder> enc = [cb renderCommandEncoderWithDescriptor:rpd];
    if (!enc) return false;
    id<MTLBuffer> quads = m->slots[f->ri].quads.buffer;
    NSUInteger from = (NSUInteger)f->drop_start * sizeof(QuadInst);
    [enc setRenderPipelineState:psos->state[PIPE_DROP]];
    [enc setVertexBuffer:quads offset:from atIndex:0];
    [enc setVertexBytes:&f->uniforms length:sizeof(f->uniforms) atIndex:1];
    [enc setFragmentBuffer:quads offset:from atIndex:0];
    [enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:6 instanceCount:f->drop_n];
    [enc endEncoding];

    rpd = [MTLRenderPassDescriptor renderPassDescriptor];
    rpd.colorAttachments[0].texture = target;
    rpd.colorAttachments[0].loadAction = MTLLoadActionLoad;
    rpd.colorAttachments[0].storeAction = MTLStoreActionStore;
    enc = [cb renderCommandEncoderWithDescriptor:rpd];
    if (!enc) return false;
    [enc setRenderPipelineState:psos->state[PIPE_POUR]];
    [enc setFragmentTexture:m->liquid_tex atIndex:0];
    [enc setFragmentBuffer:quads offset:from atIndex:0];
    [enc setFragmentBytes:&f->uniforms length:sizeof(f->uniforms) atIndex:1];
    [enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
    [enc endEncoding];
    return true;
}
