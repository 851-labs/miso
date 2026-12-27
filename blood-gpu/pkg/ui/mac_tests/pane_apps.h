// For the programs that test panes. Each starts itself again as the app in the pane, with the name of what that does.
#include "harness.h"
#include <mach-o/dyld.h>
#include <signal.h>

uint64_t blood_mac_pane_start(uint64_t host, uint64_t slot, uint64_t w, uint64_t h, const uint8_t *program, uint64_t program_len,
                              const uint8_t *args, uint64_t args_len);
uint64_t blood_mac_pane_place(uint64_t pane, int64_t x, int64_t y, uint64_t w, uint64_t h, uint64_t shown);
uint64_t blood_mac_pane_focus(uint64_t host, uint64_t pane);
uint64_t blood_mac_pane_focused(uint64_t host);
uint64_t blood_mac_pane_keys(uint64_t host, const uint8_t *bytes, uint64_t len);
uint64_t blood_mac_pane_picture(uint64_t pane);
uint64_t blood_mac_pane_over(uint64_t pane);
uint64_t blood_mac_pane_title(uint64_t pane, uint8_t *out, uint64_t cap);
uint64_t blood_mac_pane_ask_close(uint64_t pane);
uint64_t blood_mac_pane_drop(uint64_t pane);

static uint64_t start_pane(uint64_t host, uint64_t slot, uint64_t w, uint64_t h, const char *role) {
    char path[4096];
    uint32_t cap = sizeof path;
    CHECK(_NSGetExecutablePath(path, &cap) == 0);
    return blood_mac_pane_start(host, slot, w, h, (const uint8_t *)path, strlen(path), (const uint8_t *)role, strlen(role) + 1);
}

// Lets the window go on until `done`, or fails.
__attribute__((unused)) static bool wait_for(bool (^done)(void), double seconds) {
    HostEvent some[64];
    for (double end = NSProcessInfo.processInfo.systemUptime + seconds; NSProcessInfo.processInfo.systemUptime < end;) {
        if (done()) return true;
        @autoreleasepool { (void)blood_ui_poll(g_host, 5u, some, 64u); }
    }
    return done();
}

__attribute__((unused)) static NSString *title_of(uint64_t pane) {
    uint8_t text[256];
    uint64_t n = blood_mac_pane_title(pane, text, sizeof text);
    return [[NSString alloc] initWithBytes:text length:n encoding:NSUTF8StringEncoding];
}

// Waits until the app in a pane calls itself this.
__attribute__((unused)) static void expect_title(uint64_t pane, NSString *title) {
    bool same = wait_for(^{ return (bool)[title_of(pane) isEqualToString:title]; }, 10.0);
    CHECK(same, "\"%s\" and not \"%s\"", title_of(pane).UTF8String, title.UTF8String);
}

// The app in a pane: its window is the pane.
__attribute__((unused)) static void say(NSString *title) {
    CHECK(blood_ui_set_title(g_host, (const uint8_t *)title.UTF8String, strlen(title.UTF8String)) == 1u);
}

__attribute__((unused)) static NSString *text_of(const uint8_t *bytes, uint64_t n) {
    return [[NSString alloc] initWithBytes:bytes length:n encoding:NSUTF8StringEncoding];
}

// An app that says what it hears: k a key, t typed text, u a key let go of, d and l a button, m the pointer, s a
// scroll, c a commit, p marked text, f the keyboard, b that it lost it. A typed 0 makes it forget
// that. Each size gets a frame.
__attribute__((unused)) static int echo_app(void) {
    g_host = open_window();
    CHECK(g_host != 0u);
    NSMutableString *heard = [NSMutableString stringWithString:@"-"];
    say(heard);
    (void)blood_ui_present_frame(g_host, NULL, 0u, NULL, 0u, NULL, 0u, NULL, 0u, NULL, 0u, NULL, 0u, NULL, 0u, NULL, 0u, 0u);
    for (;;) @autoreleasepool {
        HostEvent some[64];
        uint64_t n = blood_ui_poll(g_host, 1000u, some, 64u);
        NSUInteger was = heard.length;
        bool draws = false;
        for (uint64_t i = 0u; i < n; i++) {
            HostEvent ev = some[i];
            int x = ev.a / 16, y = ev.b / 16;
            uint8_t text[UI_IME_BUF_CAP];
            switch (ev.kind) {
                case GOT_QUIT: blood_ui_close(g_host); return 0;
                case GOT_KEY: [heard appendFormat:@" k%u:%x", ev.mods, (unsigned)ev.a]; break;
                case GOT_TEXT:
                    if (ev.b == '0') [heard setString:@"-"];
                    else [heard appendFormat:@" t%c", (char)ev.b];
                    break;
                case UI_EV_KEY_UP: [heard appendFormat:@" u%x", (unsigned)ev.a]; break;
                case 2u: draws = true; break;
                case 3u: [heard appendFormat:@" m%d,%d", x, y]; break;
                case 4u: [heard appendFormat:@" d%d,%d", x, y]; break;
                case 5u: [heard appendFormat:@" l%d,%d", x, y]; break;
                case 6u: [heard appendFormat:@" s%d", y]; break;
                case UI_EV_FOCUS: [heard appendString:@" f"]; break;
                case UI_EV_BLUR: [heard appendString:@" b"]; break;
                case UI_EV_COMMIT: {
                    uint8_t *all = malloc((size_t)ev.a + 1u);
                    uint64_t got = blood_ui_ime_commit(g_host, all, (uint64_t)ev.a + 1u);
                    if (got > 20u) [heard appendFormat:@" c#%llu", got];
                    else [heard appendFormat:@" c%@", text_of(all, got)];
                    free(all);
                    break;
                }
                case UI_EV_PREEDIT: [heard appendFormat:@" p%@", text_of(text, ev.mods ? blood_ui_ime_preedit(g_host, text, sizeof text) : 0u)]; break;
                default: break;
            }
        }
        if (draws) (void)blood_ui_present_frame(g_host, NULL, 0u, NULL, 0u, NULL, 0u, NULL, 0u, NULL, 0u, NULL, 0u, NULL, 0u, NULL, 0u, 0u);
        if (heard.length != was) say(heard);
    }
}

// Draws the window with the pictures of the slots up to `slots`, side by side in squares of 200 points.
__attribute__((unused)) static void draw_panes(uint32_t slots) {
    ImageInst all[4] = { 0 };
    for (uint32_t i = 0u; i < slots && i < 4u; i++) {
        all[i].rect = (typeof(all[i].rect)){ (float)i * 200.0f, 0.0f, 200.0f, 200.0f };
        all[i].uv = (typeof(all[i].uv)){ 0.0f, 0.0f, 1.0f, 1.0f };
        all[i].tint = (typeof(all[i].tint)){ 1, 1, 1, 1 };
        all[i].image = 0x80000000u | (i + 1u);
    }
    (void)blood_ui_present_frame(g_host, NULL, 0u, NULL, 0u, NULL, 0u, NULL, 0u, NULL, 0u, NULL, 0u, all, slots, NULL, 0u, 0u);
}
