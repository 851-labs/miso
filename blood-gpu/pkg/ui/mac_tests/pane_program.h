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
