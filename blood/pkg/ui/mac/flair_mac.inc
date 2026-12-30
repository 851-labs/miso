// The pointers and the sounds of a theme (flair.blood). Included in shell_mac.m before the event pump.

#define FLAIR_CURSOR_MOST 64.0
#define FLAIR_SOUNDS_MOST 32u

// `bytes`: [x: f32][y: f32][an SVG as text, or a path]. Nothing gives the pointer back to macOS.
static uint64_t flair_cursor(uint64_t host, uint64_t kind, const uint8_t *bytes, uint64_t len) {
    if (kind >= 5uLL || !NSThread.isMainThread) return 0;
    float at[2];
    NSCursor *cursor = nil;
    if (bytes && len > sizeof at) {
        memcpy(at, bytes, sizeof at);
        NSData *art = [NSData dataWithBytes:bytes + sizeof at length:(NSUInteger)(len - sizeof at)];
        NSString *path = bytes[sizeof at] == '/' ? [[NSString alloc] initWithData:art encoding:NSUTF8StringEncoding] : nil;
        NSImage *img = path ? [[NSImage alloc] initWithContentsOfFile:path] : [[NSImage alloc] initWithData:art];
        NSSize size = img.size;
        bool fits = size.width > 0.0 && size.height > 0.0 && size.width <= FLAIR_CURSOR_MOST && size.height <= FLAIR_CURSOR_MOST;
        if (fits && isfinite(at[0]) && isfinite(at[1])) cursor = [[NSCursor alloc] initWithImage:img hotSpot:NSMakePoint(at[0], at[1])];
    }
    if (cursor == g_own_cursors[kind]) return 1;
    g_own_cursors[kind] = cursor;
    NSView *view = nil;
    {
        BORROW_SHELL(s, host);
        if (s && !s->headless) view = s->metal_view;
    }
    if (view) [view.window invalidateCursorRectsForView:view];
    return 1;
}

static uint64_t flair_sound(uint64_t host, const uint8_t *bytes, uint64_t len) {
    {
        BORROW_SHELL(s, host);
        if (!s || s->headless || !bytes || len == 0uLL || !NSThread.isMainThread || getenv("MISO_BACKGROUND")) return 0;
    }
    // "Play user interface sound effects" in the Sound settings. Without a word there it is on.
    id wish = [NSUserDefaults.standardUserDefaults objectForKey:@"com.apple.sound.uiaudio.enabled"];
    if (wish && ![wish boolValue]) return 0;
    NSString *name = [[NSString alloc] initWithBytes:bytes length:(NSUInteger)len encoding:NSUTF8StringEncoding];
    if (!name) return 0;
    static NSMutableDictionary<NSString *, NSSound *> *kept;
    if (!kept) kept = [NSMutableDictionary new];
    NSSound *sound = kept[name];
    if (!sound) {
        sound = [name hasPrefix:@"/"] ? [[NSSound alloc] initWithContentsOfFile:name byReference:YES] : [[NSSound soundNamed:name] copy];
        if (!sound) return 0;
        if (kept.count >= FLAIR_SOUNDS_MOST) [kept removeAllObjects];
        kept[name] = sound;
    }
    [sound stop];
    return [sound play] ? 1u : 0u;
}
