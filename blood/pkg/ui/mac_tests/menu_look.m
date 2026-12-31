// The menu of Pixelbook's "Custom menu" as AppKit draws it. Opens it in a corner of the screen for a moment, over a
// ground of its own, captures both windows of this process and closes it again.
//
//     menu_look FOLDER light|dark white|dark|colors full|icons|check|bare|shortcuts STEP...
//
// `full` has icons and a check mark, `bare` neither. A step is `waitN` in milliseconds, `itemN` or `none` to highlight,
// `open` for the submenu of what is highlighted, `overN` for the pointer N points under the top, or the name of a
// picture to take: FOLDER/light-white-full-NAME.native.bgra. The menu fades in, so wait 150 ms before the first. It
// closes after half a second whatever happens. `menu_look_tests.blood` in pkg/kit says how to compare it with ours.
//
// Capturing the windows of one's own process needs no permission, and nothing here moves the pointer or sends an event
// to anybody else. While the menu is open it takes the person's clicks, so no test runs this by itself.
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#include <dlfcn.h>

#define CHECK(what, ...) do { if (!(what)) { fprintf(stderr, "%s:%d: %s ", __FILE__, __LINE__, #what); \
    fprintf(stderr, "" __VA_ARGS__); fputc('\n', stderr); exit(1); } } while (0)

enum { W = 640, H = 420, PW = W * 2, PH = H * 2 };

@interface Ground : NSView
@property NSString *kind;
@end
@implementation Ground
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)r {
    (void)r;
    if ([self.kind isEqual:@"white"]) { [NSColor.whiteColor set]; NSRectFill(self.bounds); return; }
    if ([self.kind isEqual:@"dark"]) {
        [[NSColor colorWithSRGBRed:30/255. green:30/255. blue:30/255. alpha:1] set];
        NSRectFill(self.bounds);
        return;
    }
    // Stripes of 40 points in six hues.
    static const uint32_t hues[6] = { 0xE5484D, 0xF5A623, 0x3FB950, 0x2F81F7, 0x8957E5, 0xDB61A2 };
    for (int i = 0; i * 40 < W; i++) {
        uint32_t c = hues[i % 6];
        [[NSColor colorWithSRGBRed:(c >> 16) / 255. green:(c >> 8 & 255) / 255. blue:(c & 255) / 255. alpha:1] set];
        NSRectFill(NSMakeRect(i * 40, 0, 40, H));
    }
}
@end

@interface Target : NSObject <NSMenuDelegate>
@property NSMenuItem *red;
@end
static void paint_red(NSMenuItem *item, bool lit);
@implementation Target
- (void)menu:(NSMenu *)menu willHighlightItem:(NSMenuItem *)item { if (menu == self.red.menu) paint_red(self.red, item == self.red); }
- (void)choose:(id)sender { (void)sender; }
@end
static Target *target;

static NSMenuItem *add(NSMenu *m, NSString *title, NSString *symbol, bool icons) {
    NSMenuItem *i = [m addItemWithTitle:title action:@selector(choose:) keyEquivalent:@""];
    i.target = target;
    if (symbol && icons) {
        i.image = [NSImage imageWithSystemSymbolName:symbol accessibilityDescription:nil];
        i.preferredImageVisibility = NSMenuItemImageVisibilityVisible;
    }
    return i;
}
// As the shell of the engine has it (`paint_menu_item`): AppKit has no red items, and red is hard to read on blue.
static void paint_red(NSMenuItem *item, bool lit) {
    bool icon = item.image != nil;
    item.attributedTitle = [[NSAttributedString alloc] initWithString:item.title attributes:@{
        NSForegroundColorAttributeName: lit ? NSColor.selectedMenuItemTextColor : NSColor.systemRedColor,
        NSFontAttributeName: [NSFont menuFontOfSize:0] }];
    if (!icon) return;
    NSImage *image = [NSImage imageWithSystemSymbolName:@"trash" accessibilityDescription:nil];
    item.image = lit ? image : [image imageWithSymbolConfiguration:
        [NSImageSymbolConfiguration configurationWithHierarchicalColor:NSColor.systemRedColor]];
}
// One of each kind.
static NSMenu *shortcuts(void) {
    NSMenu *m = [NSMenu new];
    m.autoenablesItems = NO;
    enum { C = NSEventModifierFlagCommand, S = NSEventModifierFlagShift, O = NSEventModifierFlagOption, T = NSEventModifierFlagControl };
    const struct { const char *name; unichar key; NSUInteger mods; } all[] = {
        { "Return", '\r', C }, { "D", 'd', C | S }, { "Left", NSLeftArrowFunctionKey, C | O }, { "1", '1', C },
        { "I", 'i', C | T }, { "Backspace", NSBackspaceCharacter, C }, { "M", 'm', C }, { "Comma", ',', C },
        { "Delete", NSDeleteFunctionKey, C }, { "Up", NSUpArrowFunctionKey, C }, { "Space", ' ', O }, { "F5", NSF5FunctionKey, 0 },
        { "F12", NSF12FunctionKey, S },
    };
    for (size_t i = 0; i < sizeof all / sizeof *all; i++) {
        NSMenuItem *k = add(m, @(all[i].name), nil, false);
        k.keyEquivalent = [NSString stringWithCharacters:&all[i].key length:1];
        k.keyEquivalentModifierMask = all[i].mods;
    }
    return m;
}
static NSMenu *make(bool icons, bool check) {
    NSMenu *m = [NSMenu new];
    m.autoenablesItems = NO;
    [m addItem:[NSMenuItem sectionHeaderWithTitle:@"Conversation"]];
    add(m, @"Rename…", @"pencil", icons);
    NSMenuItem *d = add(m, @"Duplicate", @"plus.square.on.square", icons);
    d.keyEquivalent = @"d";
    d.keyEquivalentModifierMask = NSEventModifierFlagCommand;
    add(m, @"Archive", @"archivebox", icons).enabled = NO;
    [m addItem:NSMenuItem.separatorItem];
    NSMenuItem *move = add(m, @"Move To", @"folder", icons);
    move.submenu = [NSMenu new];
    add(move.submenu, @"Work", nil, false);
    add(move.submenu, @"Home", nil, false);
    NSMenuItem *other = add(move.submenu, @"Other", nil, false);
    other.submenu = [NSMenu new];
    add(other.submenu, @"Travel", nil, false);
    NSMenuItem *wrap = add(m, @"Wrap Lines", nil, false);
    wrap.state = check ? NSControlStateValueOn : NSControlStateValueOff;
    wrap.keyEquivalent = @"z";
    wrap.keyEquivalentModifierMask = NSEventModifierFlagOption;
    [m addItem:NSMenuItem.separatorItem];
    NSMenuItem *del = add(m, @"Delete", @"trash", icons);
    target.red = del;
    paint_red(del, false);
    m.delegate = target;
    return m;
}

typedef CGImageRef (*ListImage)(CGRect, CFArrayRef, CGWindowImageOption);
static NSMutableArray *shots;
static NSWindow *ground;
static CFAbsoluteTime opened;

static void shoot(NSString *name) {
    static ListImage image;
    if (!image) image = (ListImage)dlsym(RTLD_DEFAULT, "CGWindowListCreateImageFromArray");
    CHECK(image);
    const void *ids[8];
    CFIndex n = 0;
    NSMutableString *frames = [NSMutableString new];
    CGFloat top = NSMaxY(NSScreen.screens[0].frame);
    for (NSWindow *w in [NSApp orderedWindows].count ? NSApp.windows : @[]) {
        if (!w.isVisible || w == ground || n == 7) continue;
        ids[n++] = (void *)(uintptr_t)w.windowNumber;
        [frames appendFormat:@" %@ %g,%g %gx%g", w.className, w.frame.origin.x - ground.frame.origin.x,
            NSMaxY(ground.frame) - NSMaxY(w.frame), w.frame.size.width, w.frame.size.height];
    }
    ids[n++] = (void *)(uintptr_t)ground.windowNumber;
    CFArrayRef list = CFArrayCreate(NULL, ids, n, NULL);
    CGRect at = CGRectMake(ground.frame.origin.x, top - NSMaxY(ground.frame), W, H);
    CGImageRef got = image(at, list, kCGWindowImageBoundsIgnoreFraming | kCGWindowImageBestResolution);
    CFRelease(list);
    printf("%s %.0f ms %s %zux%zu\n", name.UTF8String, (CFAbsoluteTimeGetCurrent() - opened) * 1000, frames.UTF8String,
           got ? CGImageGetWidth(got) : 0, got ? CGImageGetHeight(got) : 0);
    if (!got) return;
    // The picture that this gives is only taken when somebody reads it.
    NSMutableData *pixels = [NSMutableData dataWithLength:PW * PH * 4];
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef c = CGBitmapContextCreate(pixels.mutableBytes, PW, PH, 8, PW * 4, space, 
        (CGBitmapInfo)(kCGBitmapByteOrder32Little | kCGImageAlphaNoneSkipFirst));
    CGContextDrawImage(c, CGRectMake(0, 0, PW, PH), got);
    [shots addObject:@[name, pixels]];
    CGContextRelease(c); CGColorSpaceRelease(space); CGImageRelease(got);
}

// What AppKit calls when an arrow key was pressed. No event is made, so nothing else hears of it.
@interface NSMenu (Tracking)
- (void)highlightItem:(NSMenuItem *)item;
- (id)_menuImpl;
@end
@interface NSObject (Tracking)
- (BOOL)openSubmenuFromHighlightedItem;
@end

// Moves no pointer: only the menu of this process hears it. The point is in the menu, from its top left.
static void hover(CGFloat x, CGFloat y) {
    for (NSWindow *w in NSApp.windows) {
        if (!w.isVisible || ![w.className isEqual:@"NSPopupMenuWindow"]) continue;
        [NSApp postEvent:[NSEvent mouseEventWithType:NSEventTypeMouseMoved location:NSMakePoint(x, w.frame.size.height - y)
            modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:w.windowNumber context:nil
            eventNumber:0 clickCount:0 pressure:0] atStart:NO];
        return;
    }
}

static void run(NSArray<NSString *> *steps, NSUInteger i, NSMenu *menu, NSString *prefix) {
    if (i == steps.count) { [menu cancelTrackingWithoutAnimation]; return; }
    NSString *s = steps[i];
    double wait = 0;
    if ([s hasPrefix:@"wait"]) wait = [s substringFromIndex:4].doubleValue / 1000;
    else if ([s hasPrefix:@"item"]) [menu highlightItem:[menu itemAtIndex:[s substringFromIndex:4].integerValue]];
    else if ([s isEqual:@"none"]) [menu highlightItem:nil];
    else if ([s isEqual:@"open"]) printf("submenu %d\n", [[menu _menuImpl] openSubmenuFromHighlightedItem]);
    else if ([s hasPrefix:@"over"]) { hover(90, [s substringFromIndex:4].doubleValue); }
    else shoot([prefix stringByAppendingString:s]);
    [CATransaction flush];
    NSTimer *t = [NSTimer timerWithTimeInterval:wait repeats:NO block:^(NSTimer *x) { (void)x; run(steps, i + 1, menu, prefix); }];
    [NSRunLoop.currentRunLoop addTimer:t forMode:NSRunLoopCommonModes];
}

int main(int argc, char **argv) {
    @autoreleasepool {
        CHECK(argc >= 5);
        NSString *out = @(argv[1]), *look = @(argv[2]), *over = @(argv[3]), *kind = @(argv[4]);
        [NSApplication sharedApplication];
        NSApp.activationPolicy = NSApplicationActivationPolicyAccessory;
        NSApp.appearance = [NSAppearance appearanceNamed:[look isEqual:@"dark"] ? NSAppearanceNameDarkAqua : NSAppearanceNameAqua];
        target = [Target new];
        shots = [NSMutableArray new];
        NSRect screen = NSScreen.screens[0].visibleFrame;
        NSPoint mouse = NSEvent.mouseLocation;
        // The lower corner that the pointer isn't in.
        CGFloat x = mouse.x > NSMidX(screen) ? NSMinX(screen) : NSMaxX(screen) - W;
        ground = [[NSWindow alloc] initWithContentRect:NSMakeRect(x, NSMinY(screen), W, H) styleMask:NSWindowStyleMaskBorderless
            backing:NSBackingStoreBuffered defer:NO];
        ground.releasedWhenClosed = NO;
        ground.ignoresMouseEvents = YES;
        ground.colorSpace = NSColorSpace.sRGBColorSpace;
        ground.level = NSNormalWindowLevel;
        Ground *g = [[Ground alloc] initWithFrame:NSMakeRect(0, 0, W, H)];
        g.kind = over;
        ground.contentView = g;
        [ground orderFrontRegardless];
        [ground display];
        [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
        bool icons = [@[@"full", @"icons"] containsObject:kind], check = [@[@"full", @"check"] containsObject:kind];
        NSMenu *menu = [kind isEqual:@"shortcuts"] ? shortcuts() : make(icons, check);
        printf("size %g x %g\n", menu.size.width, menu.size.height);
        NSMutableArray *steps = [NSMutableArray new];
        for (int i = 5; i < argc; i++) [steps addObject:@(argv[i])];
        NSString *prefix = [NSString stringWithFormat:@"%@-%@-%@-", look, over, kind];
        // Whatever happens, it doesn't stay open.
        NSTimer *stop = [NSTimer timerWithTimeInterval:0.46 repeats:NO block:^(NSTimer *t) { (void)t; [menu cancelTrackingWithoutAnimation]; }];
        [NSRunLoop.currentRunLoop addTimer:stop forMode:NSRunLoopCommonModes];
        opened = CFAbsoluteTimeGetCurrent();
        run([@[@"wait1"] arrayByAddingObjectsFromArray:steps], 0, menu, prefix);
        [menu popUpMenuPositioningItem:nil atLocation:NSMakePoint(40, 40) inView:g];
        printf("open for %.0f ms\n", (CFAbsoluteTimeGetCurrent() - opened) * 1000);
        [ground orderOut:nil];
        for (NSArray *s in shots) {
            [s[1] writeToFile:[NSString stringWithFormat:@"%@/%@.native.bgra", out, s[0]] atomically:YES];
        }
        puts("ok");
    }
    return 0;
}
