// A document of the app's own, such as the preview of a file, in WebKit. Whoever wrote it isn't trusted:
//
// - It keeps nothing. Its data store is its own and only in memory.
// - It comes from text, under DOCUMENT_SCHEME, and never from a file. Other files come only from one folder, by their
//   real path, after links were followed. Nothing whose name begins with a dot is given out, such as .env or .git.
// - Its scripts can't fetch those files. What a script could read it could also send away.
// - It never goes anywhere else. A click on a link is told to the app, and only a click or a key of the person counts.
#import "web_view.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#include <fcntl.h>
#include <limits.h>
#include <sys/stat.h>
#include <unistd.h>

static NSString *const DOCUMENT_SCHEME = @"miso-preview";
// The host of a document in a folder whose files it may show, and of one that stands alone.
static NSString *const FOLDER_HOST = @"project";
static NSString *const SINGLE_HOST = @"page";
// The largest file that a document gets.
enum { MAX_RESOURCE_BYTES = 64 * 1024 * 1024 };
// A link opens this long after the person clicked or pressed a key, and one for each time.
static const NSTimeInterval CLICK_TIMEOUT_S = 1.0;

// `connect-src` and `frame-src` have no DOCUMENT_SCHEME, so that no script reads a file of the folder.
static NSString *const CONTENT_POLICY =
    @"connect-src http: https: ws: wss: data: blob:; frame-src http: https: data: blob:; object-src 'none'; "
    @"worker-src blob:; base-uri 'self'; form-action 'none'";

@interface MisoDocumentView : WKWebView {
@public
    NSTimeInterval input_at;
}
@end
@implementation MisoDocumentView
- (void)noteInput { input_at = NSProcessInfo.processInfo.systemUptime; }
- (void)mouseDown:(NSEvent *)event { [self noteInput]; [super mouseDown:event]; }
- (void)mouseUp:(NSEvent *)event { [self noteInput]; [super mouseUp:event]; }
- (void)keyDown:(NSEvent *)event { [self noteInput]; [super keyDown:event]; }
@end

@interface MisoDocument : NSObject <WKURLSchemeHandler> {
@public
    NSData *html;
    NSURL *url;
    // The folder whose files it may show, as the app names it and by its real path. Both are nil if it stands alone.
    NSString *named_folder;
    NSString *folder;
    // Where it was scrolled to before its newer text, as two numbers.
    NSArray *scroll_to;
    // The tasks that WebKit still waits for. Only the main thread has them.
    NSMutableSet<id<WKURLSchemeTask>> *tasks;
}
@end

// The same address without what follows "#" or "?".
static bool is_same_place(NSURL *a, NSURL *b) {
    return a && b && [a.scheme isEqualToString:b.scheme] && [a.host isEqualToString:b.host] && [a.path isEqualToString:b.path];
}
static bool is_inside(NSString *path, NSString *folder) {
    NSString *start = [folder hasSuffix:@"/"] ? folder : [folder stringByAppendingString:@"/"];
    return [path hasPrefix:start];
}
static bool has_hidden_part(NSString *path) {
    for (NSString *part in path.pathComponents) if ([part hasPrefix:@"."]) return true;
    return false;
}
static NSString *real_path(NSString *path) {
    char real[PATH_MAX];
    if (path.length == 0 || !realpath(path.fileSystemRepresentation, real)) return nil;
    return [NSFileManager.defaultManager stringWithFileSystemRepresentation:real length:strlen(real)];
}
/// Reads a file of `folder`, or gives nil. What was opened says itself where it is, so nothing can be put in its place
/// after a look at the path.
static NSData *read_resource(NSString *folder, NSString *relative) {
    if (folder.length == 0 || has_hidden_part(relative)) return nil;
    NSString *asked = real_path([folder stringByAppendingPathComponent:relative]);
    if (!asked || !is_inside(asked, folder)) return nil;
    // A pipe would wait for somebody to write.
    int fd = open(asked.fileSystemRepresentation, O_RDONLY | O_NONBLOCK | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) return nil;
    NSData *data = nil;
    struct stat info;
    char place[PATH_MAX];
    if (fstat(fd, &info) == 0 && S_ISREG(info.st_mode) && info.st_size <= MAX_RESOURCE_BYTES
        && fcntl(fd, F_GETPATH, place) == 0) {
        NSString *opened = [NSFileManager.defaultManager stringWithFileSystemRepresentation:place length:strlen(place)];
        if (is_inside(opened, folder) && !has_hidden_part([opened substringFromIndex:folder.length])) {
            NSFileHandle *file = [[NSFileHandle alloc] initWithFileDescriptor:fd closeOnDealloc:NO];
            data = [file readDataUpToLength:(NSUInteger)info.st_size error:nil];
            if (!data && info.st_size == 0) data = [NSData data];
        }
    }
    close(fd);
    return data;
}
static NSString *mime_type_of(NSString *name) {
    NSString *type = [UTType typeWithFilenameExtension:name.pathExtension].preferredMIMEType;
    return type ?: @"application/octet-stream";
}

@implementation MisoDocument
- (void)answer:(id<WKURLSchemeTask>)task data:(NSData *)data type:(NSString *)type {
    if (![tasks containsObject:task]) return;
    [tasks removeObject:task];
    if (!data) {
        [task didFailWithError:[NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorFileDoesNotExist userInfo:nil]];
        return;
    }
    NSDictionary *headers = @{
        @"Content-Type": type, @"Content-Length": @(data.length).stringValue, @"Cache-Control": @"no-store",
        @"X-Content-Type-Options": @"nosniff", @"Content-Security-Policy": CONTENT_POLICY,
    };
    [task didReceiveResponse:[[NSHTTPURLResponse alloc] initWithURL:task.request.URL statusCode:200
                                                        HTTPVersion:@"HTTP/1.1" headerFields:headers]];
    [task didReceiveData:data];
    [task didFinish];
}
- (void)webView:(WKWebView *)web startURLSchemeTask:(id<WKURLSchemeTask>)task {
    (void)web;
    [tasks addObject:task];
    NSURL *asked = task.request.URL;
    if (is_same_place(asked, url)) {
        [self answer:task data:html type:@"text/html; charset=utf-8"];
        return;
    }
    NSString *root = [asked.host isEqualToString:FOLDER_HOST] ? folder : nil;
    NSString *path = asked.path;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSData *data = read_resource(root, path);
        NSString *type = mime_type_of(path);
        dispatch_async(dispatch_get_main_queue(), ^{ [self answer:task data:data type:type]; });
    });
}
- (void)webView:(WKWebView *)web stopURLSchemeTask:(id<WKURLSchemeTask>)task {
    (void)web;
    [tasks removeObject:task];
}
@end

/// A page for a document, in no window yet. `web_view_close` lets go of it.
uint64_t web_view_create_document(void) {
    if (![NSThread isMainThread]) return 0;
    @autoreleasepool {
        MisoDocument *d = [MisoDocument new];
        d->tasks = [NSMutableSet set];
        WKWebViewConfiguration *config = [WKWebViewConfiguration new];
        config.websiteDataStore = [WKWebsiteDataStore nonPersistentDataStore];
        config.preferences.javaScriptCanOpenWindowsAutomatically = NO;
        [config setURLSchemeHandler:d forURLScheme:DOCUMENT_SCHEME];
        MisoDocumentView *view = [[MisoDocumentView alloc] initWithFrame:NSMakeRect(0, 0, 800, 600) configuration:config];
        MisoWebPage *p = web_view_new_page(view);
        p->document = d;
        view.allowsBackForwardNavigationGestures = NO;
        return (uint64_t)(uintptr_t)CFBridgingRetain(p);
    }
}

static NSString *text_of(const uint8_t *bytes, uint64_t len) {
    return [[NSString alloc] initWithBytes:bytes length:len encoding:NSUTF8StringEncoding] ?: @"";
}
/// Shows `html` as the file at `path`. Files next to it load from `folder`, or none at all if that is empty: then the
/// file isn't on this Mac, and another one could be in its place. A new text of the same file stays where it was
/// scrolled to.
void web_view_show_document(uint64_t page, const uint8_t *html, uint64_t html_len, const uint8_t *path, uint64_t path_len,
                            const uint8_t *folder, uint64_t folder_len) {
    @autoreleasepool {
        MisoWebPage *p = web_view_page_at(page);
        MisoDocument *d = p->document;
        if (!d) return;
        NSString *file = text_of(path, path_len), *root = text_of(folder, folder_len);
        bool is_in_folder = root.length > 0 && is_inside(file, root);
        NSURLComponents *parts = [NSURLComponents new];
        parts.scheme = DOCUMENT_SCHEME;
        parts.host = is_in_folder ? FOLDER_HOST : SINGLE_HOST;
        NSUInteger start = [root hasSuffix:@"/"] ? root.length : root.length + 1;
        parts.path = [@"/" stringByAppendingString:is_in_folder ? [file substringFromIndex:start] : file.lastPathComponent];
        NSURL *to = parts.URL;
        if (!to) return;
        bool was_there = is_same_place(d->url, to) && is_same_place(p->view.URL, to);
        d->html = [NSData dataWithBytes:html length:html_len];
        d->url = to;
        d->folder = is_in_folder ? real_path(root) : nil;
        d->named_folder = is_in_folder ? root : nil;
        p->has_failed = false;
        void (^load)(void) = ^{ [p->view loadRequest:[NSURLRequest requestWithURL:to]]; };
        if (!was_there) d->scroll_to = nil;
        if (!was_there || p->view.loading) {
            load();
            return;
        }
        // In a world of its own, so the page's scripts have no say in it.
        [p->view evaluateJavaScript:@"[window.scrollX, window.scrollY]" inFrame:nil
                     inContentWorld:WKContentWorld.defaultClientWorld completionHandler:^(id at, NSError *error) {
            (void)error;
            if (!p->view.navigationDelegate) return;
            d->scroll_to = [at isKindOfClass:NSArray.class] && [at count] == 2 ? at : nil;
            load();
        }];
    }
}
/// After a document loaded: scrolls to where the one before it was.
void web_view_document_loaded(MisoWebPage *p) {
    NSArray *at = p->document->scroll_to;
    p->document->scroll_to = nil;
    if (!at) return;
    NSString *script = [NSString stringWithFormat:@"window.scrollTo(%f, %f)", [at[0] doubleValue], [at[1] doubleValue]];
    [p->view evaluateJavaScript:script inFrame:nil inContentWorld:WKContentWorld.defaultClientWorld completionHandler:nil];
}
/// What the app is told of a link that the person followed: an address of the web, or the whole path of a file of the
/// folder. Nil for everything else, and when nobody clicked.
static NSString *link_told(MisoWebPage *p, NSURL *url) {
    MisoDocumentView *view = (MisoDocumentView *)p->view;
    if (NSProcessInfo.processInfo.systemUptime - view->input_at > CLICK_TIMEOUT_S) return nil;
    view->input_at = 0;
    if ([url.scheme isEqualToString:DOCUMENT_SCHEME]) {
        NSString *folder = p->document->named_folder;
        if (!folder || ![url.host isEqualToString:FOLDER_HOST]) return nil;
        NSString *path = [folder stringByAppendingPathComponent:url.path].stringByStandardizingPath;
        return is_inside(path, folder) ? path : nil;
    }
    bool is_web = ([url.scheme.lowercaseString isEqualToString:@"http"] || [url.scheme.lowercaseString isEqualToString:@"https"])
        && url.host.length > 0;
    return is_web ? url.absoluteString : nil;
}
/// Tells the app of a link, if it may open.
void web_view_tell_document_link(MisoWebPage *p, NSURL *url) {
    NSString *link = link_told(p, url);
    if (!link) return;
    [p->opened addObject:link];
    [p changed];
}
/// Whether a document may go where `action` leads. Only its own text shows, and its frames may show pages of the web.
bool web_view_document_allows(MisoWebPage *p, WKNavigationAction *action) {
    NSURL *url = action.request.URL;
    if (action.shouldPerformDownload) return false;
    if (action.targetFrame && !action.targetFrame.isMainFrame) {
        NSString *scheme = url.scheme.lowercaseString;
        return [@[ @"http", @"https", @"data", @"blob", @"about" ] containsObject:scheme ?: @""];
    }
    if (action.targetFrame && is_same_place(url, p->document->url)) return true;
    // `webView:createWebViewWithConfiguration:` gets what asks for a window.
    if (action.targetFrame && action.navigationType == WKNavigationTypeLinkActivated) web_view_tell_document_link(p, url);
    return action.targetFrame == nil;
}
/// Loads its text again, also after the page stopped.
void web_view_reload_document(MisoWebPage *p) {
    if (p->document->url) [p->view loadRequest:[NSURLRequest requestWithURL:p->document->url]];
}
/// Clicks at this place of the page, from its top left, as the mouse does, for tests.
void web_view_click(uint64_t page, double x, double y) {
    @autoreleasepool {
        WKWebView *view = web_view_page_at(page)->view;
        NSPoint at = [view convertPoint:NSMakePoint(x, view.isFlipped ? y : view.bounds.size.height - y) toView:nil];
        for (int i = 0; i < 2; i++) {
            NSEvent *event = [NSEvent mouseEventWithType:i == 0 ? NSEventTypeLeftMouseDown : NSEventTypeLeftMouseUp
                                                location:at modifierFlags:0
                                               timestamp:NSProcessInfo.processInfo.systemUptime
                                            windowNumber:view.window.windowNumber context:nil eventNumber:i clickCount:1
                                                pressure:i == 0 ? 1 : 0];
            if (i == 0) [view mouseDown:event]; else [view mouseUp:event];
        }
    }
}
