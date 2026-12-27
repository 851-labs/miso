// For the programs that test an app in a pane. The program starts itself again as that app, which says what it was told
// in the title of its window.
#pragma once
#include "harness.h"

uint64_t blood_mac_pane_start(uint64_t host, uint64_t slot, uint64_t w, uint64_t h, const uint8_t *program, uint64_t program_len, const uint8_t *args, uint64_t args_len);
uint64_t blood_mac_pane_place(uint64_t pane, int64_t x, int64_t y, uint64_t w, uint64_t h, uint64_t shown);
uint64_t blood_mac_pane_focus(uint64_t host, uint64_t pane);
uint64_t blood_mac_pane_focused(uint64_t host);
uint64_t blood_mac_pane_over(uint64_t pane);
uint64_t blood_mac_pane_title(uint64_t pane, uint8_t *out, uint64_t cap);
uint64_t blood_mac_pane_drop(uint64_t pane);
uint64_t blood_ui_private_board(const uint8_t *type, uint64_t type_len, const uint8_t *bytes, uint64_t len, uint64_t more);

static const char *g_program;
static HostEvent g_told[64];  // What the window's own app got since `told` was last reset.
static uint64_t g_told_n;

// Opens the window, with a clipboard of its own that the apps in its panes share. The person's stays as it is.
static void start_with_board(void) {
    uint8_t nothing = 0u;
    CHECK(blood_ui_private_board((const uint8_t *)"public.data", 11u, &nothing, 1u, 0u) == 1u);
    start();
}
static void end_with_board(void) {
    blood_ui_close(g_host);
    (void)blood_ui_private_board(NULL, 0u, NULL, 0u, 0u);
    puts("ok");
}

// Starts this program as `name`, in a pane at `x`.
__attribute__((unused)) static uint64_t start_pane(uint64_t slot, const char *name, int64_t x) {
    uint64_t pane = blood_mac_pane_start(g_host, slot, 200u, 300u, (const uint8_t *)g_program, strlen(g_program), (const uint8_t *)name, strlen(name) + 1u);
    CHECK(pane != 0u);
    CHECK(blood_mac_pane_place(pane, x, 0, 200u, 300u, 1u) == 1u);
    return pane;
}

static void turn(void) {
    HostEvent some[64];
    uint64_t n = blood_ui_poll(g_host, 10u, some, 64u);
    for (uint64_t i = 0u; i < n && g_told_n < 64u; i++) g_told[g_told_n++] = some[i];
}

__attribute__((unused)) static NSString *title_of(uint64_t pane) {
    uint8_t text[256];
    uint64_t n = blood_mac_pane_title(pane, text, sizeof text);
    return [[NSString alloc] initWithBytes:text length:n encoding:NSUTF8StringEncoding];
}

// Lets everything go on until `done` or for five seconds.
static bool until(bool (^done)(void)) {
    NSDate *end = [NSDate dateWithTimeIntervalSinceNow:5];
    while (!done()) {
        if (end.timeIntervalSinceNow < 0) return false;
        @autoreleasepool { turn(); }
    }
    return true;
}

#define SAYS(pane, text) CHECK(until(^bool { return [title_of(pane) isEqualToString:text]; }), "%s", title_of(pane).UTF8String)

__attribute__((unused)) static void say(uint64_t host, NSString *text) {
    (void)blood_ui_set_title(host, (const uint8_t *)text.UTF8String, strlen(text.UTF8String));
}

// ---- The wire of a menu bar (menu_host.blood)

typedef struct Bar { uint8_t bytes[2048]; uint64_t size; } Bar;

__attribute__((unused)) static void put(Bar *b, uint32_t value, int bytes) { for (int i = 0; i < bytes; i++) b->bytes[b->size++] = (uint8_t)(value >> (8 * i)); }
__attribute__((unused)) static void put_text(Bar *b, const char *text) {
    put(b, (uint32_t)strlen(text), 2);
    for (; *text; text++) put(b, (uint8_t)*text, 1);
}
__attribute__((unused)) static void begin_menu(Bar *b, const char *title) {
    if (b->size == 0u) put(b, 2u, 1);
    put(b, 3u, 1);
    put_text(b, title);
    put_text(b, "");
}
__attribute__((unused)) static void end_menu(Bar *b) { put(b, 4u, 1); }
__attribute__((unused)) static void standard(Bar *b, uint32_t command) { put(b, 6u, 1); put(b, command, 1); }
// `flags`: 1 is on, 2 is checked, 32 works under a sheet.
__attribute__((unused)) static void put_item(Bar *b, uint32_t flags, uint32_t number, const char *title, char key) {
    put(b, 1u, 1);
    put(b, flags | (key ? 4u : 0u), 1);
    put(b, number, 4);
    put_text(b, title);
    if (key) { put(b, (uint8_t)key, 4); put(b, 8u, 2); }
}
