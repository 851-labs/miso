// A held shortcut comes again every 30 ms, and AppKit lights its menu for 50 ms each time. The app has to get its turn
// between two of them, and nothing may be left to do once the key is up.
#include "harness.h"
#import <objc/runtime.h>

enum { REPEATS = 40, REPEAT_US = 30000, LIT_US = 50000 };

static int g_lit, g_runs;
static bool g_allowed = true;

// Answers as the target of the app's own items does.
@interface Target : NSObject @end
@implementation Target
- (void)choose:(id)sender { (void)sender; g_runs++; }
- (void)other:(id)sender { (void)sender; g_runs++; }
- (BOOL)validateMenuItem:(NSMenuItem *)item { (void)item; return g_allowed; }
@end

static void post(bool repeats) {
    NSEvent *e = [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint
        modifierFlags:NSEventModifierFlagCommand | NSEventModifierFlagShift timestamp:NSProcessInfo.processInfo.systemUptime
        windowNumber:g_window.windowNumber context:nil characters:@"]" charactersIgnoringModifiers:@"]" isARepeat:repeats
        keyCode:kVK_ANSI_RightBracket];
    [NSApp postEvent:e atStart:NO];
}

// Holds the key as the keyboard does, and gives the longest time in ms that the app had no turn.
static double hold(int *after_release) {
    HostEvent some[64];
    __block _Atomic bool is_held = true;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE, 0), ^{
        for (int i = 0; i < REPEATS; i++) { post(i > 0); usleep(REPEAT_US); }
        is_held = false;
    });
    double longest = 0, last = CACurrentMediaTime();
    while (is_held) {
        (void)blood_ui_poll(g_host, 5u, some, 64u);
        double now = CACurrentMediaTime();
        longest = MAX(longest, now - last);
        last = now;
    }
    int before = g_runs;
    for (int i = 0; i < 100; i++) (void)blood_ui_poll(g_host, 5u, some, 64u);
    *after_release = g_runs - before;
    return longest * 1000;
}

int main(void) {
    @autoreleasepool {
        start();
        Target *target = [[Target alloc] init];
        NSMenuItem *item = [NSApp.mainMenu.itemArray.lastObject.submenu addItemWithTitle:@"Next" action:@selector(choose:) keyEquivalent:@"]"];
        item.target = target;
        item.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagShift;
        // AppKit lights menus only in the app in front, so this does what it does there: the action, and then the wait.
        Method perform = class_getInstanceMethod(NSMenu.class, @selector(performKeyEquivalent:));
        method_setImplementation(perform, imp_implementationWithBlock(^BOOL(NSMenu *menu, NSEvent *e) {
            if (menu != NSApp.mainMenu || e.keyCode != kVK_ANSI_RightBracket || !g_allowed) return NO;
            g_lit++;
            [NSApp sendAction:item.action to:item.target from:item];
            usleep(LIT_US);
            return YES;
        }));

        int late = 0;
        double longest = hold(&late);
        CHECK(g_lit == 1, "%d", g_lit);
        CHECK(g_runs == REPEATS && late <= 1, "%d, %d late", g_runs, late);
        CHECK(longest < 120, "%.0f ms", longest);

        // One that only AppKit finds is slower, and steps less often for it.
        item.action = @selector(other:);
        g_runs = 0;
        longest = hold(&late);
        CHECK(longest < 160, "%.0f ms", longest);
        CHECK(g_runs > 8 && g_runs < REPEATS && late <= 1, "%d, %d late", g_runs, late);

        // What is off doesn't run, held or not.
        item.action = @selector(choose:);
        g_allowed = false;
        g_runs = 0;
        (void)hold(&late);
        CHECK(g_runs == 0, "%d", g_runs);
        blood_ui_close(g_host);
        puts("ok");
    }
    return 0;
}
