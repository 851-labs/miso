// The liquid that runs down a window: that it falls, stays out of its walls, runs around them, goes along with a page
// that scrolls, and doesn't move in a window that rests.
#include "metal_mac.m"
#include "harness.h"

enum { W = 200u, H = 200u, TOP = 10u };
enum { FRAME = 0u, WALL = 1u, SOURCE = 3u, LANDING = 4u, SHIFT_ALL = 6u };

static uint8_t g_px[W * H * 4u];
static float g_number;

static QuadInst part(uint32_t kind, float a, float b, float c, float d) {
    return (QuadInst){ .rect = { a, b, c, d }, .kind = 8u, .flags = kind };
}
static const QuadInst nothing = { 0 };

// One frame after `seconds`, with a black page and up to three parts of the liquid.
static void show(UiMetal *m, float seconds, QuadInst a, QuadInst b, QuadInst c) {
    QuadInst all[5] = { { .rect = { 0, 0, W, H }, .fill = { 0, 0, 0, 1 } }, part(FRAME, W, H, TOP, seconds) };
    all[1].clip = (blood_f32x4){ 0, 0, 0, ++g_number };
    all[1].fill = (blood_f16x4){ (_Float16)0.31f, (_Float16)0.0012f, (_Float16)0.0027f, 1 };
    uint32_t n = 2u;
    const QuadInst more[3] = { a, b, c };
    for (int i = 0; i < 3; i++) if (more[i].kind) all[n++] = more[i];
    CHECK(ui_metal_render_frame(m, all, n, NULL, 0u, NULL, 0u, NULL, 0u, NULL, 0u, NULL, 0u, NULL, 0u, NULL, 0u, 0u) != 0u);
    CHECK(ui_metal_read_pixels(m, g_px, sizeof g_px) == sizeof g_px);
}
// How many points of a box are red.
static int red(int x, int y, int w, int h) {
    int n = 0;
    for (int j = y; j < y + h; j++) for (int i = x; i < x + w; i++) {
        const uint8_t *p = g_px + ((uint32_t)j * W + (uint32_t)i) * 4u;
        if (p[2] > 60u && p[2] > p[1] * 2u) n++;
    }
    return n;
}

int main(void) {
    @autoreleasepool {
        UiMetal *m = ui_metal_create(NULL, W, H, 1, true);
        CHECK(m);
        QuadInst wall = part(WALL, 60, 80, 80, 40);
        wall.clip = (blood_f32x4){ 0, 0, W, H };
        wall.radii = (blood_f16x4){ 6, 0, 0, 0 };
        QuadInst leak = part(SOURCE, 100, TOP + 2, 3, 420);

        show(m, 0.0f, wall, leak, nothing);
        CHECK(red(0, 0, W, H) == 0, "a new window is dry");
        // It hangs at first, then falls on the box, and doesn't get into it.
        for (int i = 0; i < 20; i++) show(m, 1.0f / 60.0f, wall, leak, nothing);
        CHECK(red(90, TOP, 20, 20) > 20 && red(0, 70, W, H - 70) == 0);
        for (int i = 0; i < 200; i++) show(m, 1.0f / 60.0f, wall, leak, nothing);
        CHECK(red(60, 68, 80, 12) > 100, "%d", red(60, 68, 80, 12));
        CHECK(red(62, 82, 76, 36) == 0, "%d", red(62, 82, 76, 36));
        // In time it runs around the corners and on down.
        for (int i = 0; i < 780; i++) show(m, 1.0f / 60.0f, wall, leak, nothing);
        CHECK(red(40, 90, 20, 30) + red(140, 90, 20, 30) > 60);
        CHECK(red(0, 130, W, 60) > 60, "%d", red(0, 130, W, 60));
        CHECK(red(62, 82, 76, 36) == 0);

        // The same frame again, and one after no time, change nothing.
        uint8_t before[sizeof g_px];
        memcpy(before, g_px, sizeof g_px);
        g_number--;
        show(m, 1.0f / 60.0f, wall, leak, nothing);
        CHECK(memcmp(before, g_px, sizeof g_px) == 0, "a frame that is drawn twice moved it twice");
        show(m, 0.0f, wall, leak, nothing);
        CHECK(memcmp(before, g_px, sizeof g_px) == 0, "it moved in a window that rests");

        // A page that scrolls up by 30 takes it along.
        int above = red(60, 68, 80, 12);
        QuadInst up = part(SHIFT_ALL, 0, 0, W, H);
        up.clip = (blood_f32x4){ 0, -30, 0, 0 };
        wall.rect = (blood_f32x4){ 60, 50, 80, 40 };
        show(m, 0.0f, wall, up, nothing);
        int now = red(60, 38, 80, 12);
        CHECK(abs(now - above) < above / 8 + 10, "%d and then %d", above, now);
        CHECK(red(62, 52, 76, 36) == 0);

        // One drop on the glass keeps what it has, wherever it goes.
        UiMetal *one = ui_metal_create(NULL, W, H, 1, true);
        show(one, 0.0f, part(LANDING, 100, 60, 5, 5), nothing, nothing);
        show(one, 1.0f / 60.0f, part(LANDING, 100, 60, 5, 5), nothing, nothing);
        CHECK(red(90, 50, 20, 30) > 50 && red(0, 0, 80, H) == 0);
        ui_metal_destroy(one);
        ui_metal_destroy(m);
        puts("ok");
    }
    return 0;
}
