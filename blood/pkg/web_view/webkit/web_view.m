// Pages of the web, in WebKit's own WKWebView, for page_views.blood. Everything runs on the main thread and nothing here
// waits: WebKit answers later, and then the window wakes and reads what changed.
//
// A page gets no way to call into the app: it has no script message handlers. Camera, microphone and location are
// refused, downloads go to the default browser, and only http, https and the empty page load. The documents of
// document.m have rules of their own.
#import "web_view.h"
#include <stdatomic.h>

// The bits of web_view_status, which page_views.blood reads.
enum {
    STATUS_LOADING = 1,
    STATUS_CAN_GO_BACK = 2,
    STATUS_CAN_GO_FORWARD = 4,
    STATUS_FAILED = 8,
    STATUS_HAS_SNAPSHOT = 16,
};
// What web_view_text reads.
enum { TEXT_TITLE = 0, TEXT_URL = 1, TEXT_OPENED = 2 };
// The code of a failure in which the page itself stopped, and no address failed.
enum { FAILURE_PAGE_STOPPED = 0 };

// Wakes the loop of the window, however often something changes. As in pkg/worker/window_wake.
static atomic_bool g_is_wake_pending;
static void wake_window(void) {
    if (atomic_exchange(&g_is_wake_pending, true)) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        atomic_store(&g_is_wake_pending, false);
        if (!NSApp) return;
        NSEvent *event = [NSEvent otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint
                                       modifierFlags:0 timestamp:0 windowNumber:0 context:nil
                                             subtype:0 data1:0 data2:0];
        [NSApp postEvent:event atStart:NO];
    });
}

static bool is_loadable_url(NSURL *url) {
    NSString *scheme = url.scheme.lowercaseString;
    if ([url.absoluteString isEqualToString:@"about:blank"]) return true;
    return ([scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"]) && url.host.length > 0;
}

@implementation MisoWebPage
- (void)changed {
    changes++;
    wake_window();
}
- (void)observeValueForKeyPath:(NSString *)path ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    (void)path; (void)object; (void)change; (void)context;
    [self changed];
}
- (void)fail:(NSError *)error {
    // A page that was left for another, or a download, is no failure.
    if ([error.domain isEqualToString:NSURLErrorDomain] && error.code == NSURLErrorCancelled) return;
    if ([error.domain isEqualToString:@"WebKitErrorDomain"] && (error.code == 102 || error.code == 204)) return;
    has_failed = true;
    failure_code = [error.domain isEqualToString:NSURLErrorDomain] ? error.code : NSURLErrorUnknown;
    [self changed];
}
- (void)webView:(WKWebView *)web didStartProvisionalNavigation:(WKNavigation *)navigation {
    (void)web; (void)navigation;
    has_failed = false;
    [self changed];
}
- (void)webView:(WKWebView *)web didFailProvisionalNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    (void)web; (void)navigation;
    [self fail:error];
}
- (void)webView:(WKWebView *)web didFailNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    (void)web; (void)navigation;
    [self fail:error];
}
- (void)webView:(WKWebView *)web didFinishNavigation:(WKNavigation *)navigation {
    (void)web; (void)navigation;
    if (document) web_view_document_loaded(self);
    [self changed];
}
- (void)webViewWebContentProcessDidTerminate:(WKWebView *)web {
    (void)web;
    has_failed = true;
    failure_code = FAILURE_PAGE_STOPPED;
    [self changed];
}
- (void)webView:(WKWebView *)web decidePolicyForNavigationAction:(WKNavigationAction *)action
    decisionHandler:(void (^)(WKNavigationActionPolicy))decide {
    (void)web;
    NSURL *url = action.request.URL;
    if (document) {
        decide(web_view_document_allows(self, action) ? WKNavigationActionPolicyAllow : WKNavigationActionPolicyCancel);
        return;
    }
    if (action.shouldPerformDownload) {
        if (is_loadable_url(url)) [[NSWorkspace sharedWorkspace] openURL:url];
        decide(WKNavigationActionPolicyCancel);
        return;
    }
    // Frames of a page may show what pages show, data and blobs too. The page itself only goes to the web.
    bool is_main = action.targetFrame == nil || action.targetFrame.isMainFrame;
    NSString *scheme = url.scheme.lowercaseString;
    bool is_inner = [scheme isEqualToString:@"data"] || [scheme isEqualToString:@"blob"]
        || [scheme isEqualToString:@"about"];
    decide(is_loadable_url(url) || (!is_main && is_inner) ? WKNavigationActionPolicyAllow : WKNavigationActionPolicyCancel);
}
- (void)webView:(WKWebView *)web decidePolicyForNavigationResponse:(WKNavigationResponse *)response
    decisionHandler:(void (^)(WKNavigationResponsePolicy))decide {
    (void)web;
    if (document) {
        decide(response.canShowMIMEType ? WKNavigationResponsePolicyAllow : WKNavigationResponsePolicyCancel);
        return;
    }
    // What the page can't show is a download, which the default browser makes.
    if (response.isForMainFrame && !response.canShowMIMEType) {
        NSURL *url = response.response.URL;
        if (is_loadable_url(url)) [[NSWorkspace sharedWorkspace] openURL:url];
        decide(WKNavigationResponsePolicyCancel);
        return;
    }
    decide(WKNavigationResponsePolicyAllow);
}
// A link for a new window becomes a tab of its own, which the app opens.
- (WKWebView *)webView:(WKWebView *)web createWebViewWithConfiguration:(WKWebViewConfiguration *)configuration
    forNavigationAction:(WKNavigationAction *)action windowFeatures:(WKWindowFeatures *)features {
    (void)web; (void)configuration; (void)features;
    NSURL *url = action.request.URL;
    if (document) {
        web_view_tell_document_link(self, url);
        return nil;
    }
    if (is_loadable_url(url) && ![url.absoluteString isEqualToString:@"about:blank"]) {
        [opened addObject:url.absoluteString];
        [self changed];
    }
    return nil;
}
- (void)webView:(WKWebView *)web requestMediaCapturePermissionForOrigin:(WKSecurityOrigin *)origin
    initiatedByFrame:(WKFrameInfo *)frame type:(WKMediaCaptureType)type
    decisionHandler:(void (^)(WKPermissionDecision))decide API_AVAILABLE(macos(12.0)) {
    (void)web; (void)origin; (void)frame; (void)type;
    decide(WKPermissionDecisionDeny);
}
- (void)webView:(WKWebView *)web runOpenPanelWithParameters:(WKOpenPanelParameters *)parameters
    initiatedByFrame:(WKFrameInfo *)frame completionHandler:(void (^)(NSArray<NSURL *> *))done {
    (void)web; (void)parameters; (void)frame;
    done(nil);
}
@end

MisoWebPage *web_view_page_at(uint64_t page) { return (__bridge MisoWebPage *)(void *)(uintptr_t)page; }

static NSArray<NSString *> *observed_keys(void) {
    return @[ @"title", @"URL", @"estimatedProgress", @"loading", @"canGoBack", @"canGoForward" ];
}

MisoWebPage *web_view_new_page(WKWebView *view) {
    MisoWebPage *p = [MisoWebPage new];
    p->opened = [NSMutableArray array];
    p->view = view;
    view.navigationDelegate = p;
    view.UIDelegate = p;
    view.allowsMagnification = YES;
    for (NSString *key in observed_keys()) [view addObserver:p forKeyPath:key options:0 context:NULL];
    return p;
}

/// A page with the empty page in it, in no window yet. `web_view_close` lets go of it.
uint64_t web_view_create(void) {
    if (![NSThread isMainThread]) return 0;
    @autoreleasepool {
        WKWebViewConfiguration *config = [WKWebViewConfiguration new];
        config.websiteDataStore = [WKWebsiteDataStore defaultDataStore];
        // Pages ask for what Safari gets.
        config.applicationNameForUserAgent = @"Version/26.0 Safari/605.1.15";
        config.preferences.javaScriptCanOpenWindowsAutomatically = NO;
        WKWebView *view = [[WKWebView alloc] initWithFrame:NSMakeRect(0, 0, 800, 600) configuration:config];
        MisoWebPage *p = web_view_new_page(view);
        view.allowsBackForwardNavigationGestures = YES;
        return (uint64_t)(uintptr_t)CFBridgingRetain(p);
    }
}

/// Stops its sound and its work, and lets go of it.
void web_view_close(uint64_t page) {
    if (page == 0) return;
    @autoreleasepool {
        MisoWebPage *p = CFBridgingRelease((void *)(uintptr_t)page);
        for (NSString *key in observed_keys()) [p->view removeObserver:p forKeyPath:key];
        p->view.navigationDelegate = nil;
        p->view.UIDelegate = nil;
        [p->view stopLoading];
        if (@available(macOS 12.0, *)) {
            [p->view pauseAllMediaPlaybackWithCompletionHandler:nil];
            [p->view closeAllMediaPresentationsWithCompletionHandler:nil];
        }
        [p->view loadHTMLString:@"" baseURL:nil];
        [p->view removeFromSuperview];
        if (p->snapshot) CVPixelBufferRelease(p->snapshot);
        p->snapshot = NULL;
    }
}

/// Its `NSView *`, for `ui.MacViewHost.attach`.
uint64_t web_view_view(uint64_t page) { return (uint64_t)(uintptr_t)(__bridge void *)web_view_page_at(page)->view; }

void web_view_load(uint64_t page, const uint8_t *url, uint64_t len) {
    @autoreleasepool {
        MisoWebPage *p = web_view_page_at(page);
        NSString *text = [[NSString alloc] initWithBytes:url length:len encoding:NSUTF8StringEncoding];
        NSURL *to = text ? [NSURL URLWithString:text] : nil;
        if (!to || !is_loadable_url(to)) return;
        p->has_failed = false;
        [p->view loadRequest:[NSURLRequest requestWithURL:to]];
        [p changed];
    }
}

/// Shows `html` as if it came from `base`, for tests.
void web_view_load_html(uint64_t page, const uint8_t *html, uint64_t html_len, const uint8_t *base, uint64_t base_len) {
    @autoreleasepool {
        MisoWebPage *p = web_view_page_at(page);
        NSString *text = [[NSString alloc] initWithBytes:html length:html_len encoding:NSUTF8StringEncoding];
        NSString *from = [[NSString alloc] initWithBytes:base length:base_len encoding:NSUTF8StringEncoding];
        [p->view loadHTMLString:text ?: @"" baseURL:from.length > 0 ? [NSURL URLWithString:from] : nil];
    }
}

void web_view_back(uint64_t page) { [web_view_page_at(page)->view goBack]; }
void web_view_forward(uint64_t page) { [web_view_page_at(page)->view goForward]; }
void web_view_reload(uint64_t page) {
    MisoWebPage *p = web_view_page_at(page);
    p->has_failed = false;
    if (p->document) return web_view_reload_document(p);
    [p->view reload];
}
void web_view_stop(uint64_t page) { [web_view_page_at(page)->view stopLoading]; }

/// Counts what changed. Another number than the last time means that the rest is to be read again.
uint64_t web_view_changes(uint64_t page) { return web_view_page_at(page)->changes; }

/// The bits of STATUS_*, with the progress from 0 to 1, the code of the failure, and the width and the height of its
/// newest picture in points in `out`.
uint64_t web_view_status(uint64_t page, double *out, uint64_t room) {
    MisoWebPage *p = web_view_page_at(page);
    if (room >= 4) {
        out[0] = p->view.estimatedProgress;
        out[1] = (double)p->failure_code;
        out[2] = p->snapshot_size.width;
        out[3] = p->snapshot_size.height;
    }
    return (p->view.loading ? STATUS_LOADING : 0) | (p->view.canGoBack ? STATUS_CAN_GO_BACK : 0)
        | (p->view.canGoForward ? STATUS_CAN_GO_FORWARD : 0) | (p->has_failed ? STATUS_FAILED : 0)
        | (p->has_snapshot ? STATUS_HAS_SNAPSHOT : 0);
}

/// Copies a text of TEXT_* into `out` and gives its whole length in bytes, which may be more than fits. TEXT_OPENED
/// is the first link that asked for a window of its own, and the next call has the one after it.
uint64_t web_view_text(uint64_t page, uint64_t which, uint8_t *out, uint64_t room) {
    @autoreleasepool {
        MisoWebPage *p = web_view_page_at(page);
        NSString *text = nil;
        if (which == TEXT_TITLE) text = p->view.title;
        else if (which == TEXT_URL) text = p->view.URL.absoluteString;
        else if (which == TEXT_OPENED && p->opened.count > 0) {
            text = p->opened.firstObject;
            const char *bytes = text.UTF8String;
            uint64_t len = bytes ? strlen(bytes) : 0;
            // Only a whole one is taken.
            if (len > room) return len;
            [p->opened removeObjectAtIndex:0];
        }
        const char *bytes = text.UTF8String;
        uint64_t len = bytes ? strlen(bytes) : 0;
        memcpy(out, bytes, len < room ? len : room);
        return len;
    }
}

// Draws `image` into a buffer that the renderer can take, off the main thread.
static CVPixelBufferRef pixel_buffer_of(CGImageRef image) {
    size_t w = CGImageGetWidth(image), h = CGImageGetHeight(image);
    if (w == 0 || h == 0) return NULL;
    NSDictionary *attributes = @{
        (id)kCVPixelBufferIOSurfacePropertiesKey: @{},
        (id)kCVPixelBufferMetalCompatibilityKey: @YES,
        (id)kCVPixelBufferCGBitmapContextCompatibilityKey: @YES,
    };
    CVPixelBufferRef buffer = NULL;
    if (CVPixelBufferCreate(kCFAllocatorDefault, w, h, kCVPixelFormatType_32BGRA, (__bridge CFDictionaryRef)attributes,
                            &buffer) != kCVReturnSuccess) {
        return NULL;
    }
    CVPixelBufferLockBaseAddress(buffer, 0);
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef context = CGBitmapContextCreate(CVPixelBufferGetBaseAddress(buffer), w, h, 8,
        CVPixelBufferGetBytesPerRow(buffer), space, kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
    if (context) {
        CGContextDrawImage(context, CGRectMake(0, 0, w, h), image);
        CGContextRelease(context);
    }
    CGColorSpaceRelease(space);
    CVPixelBufferUnlockBaseAddress(buffer, 0);
    if (!context) {
        CVPixelBufferRelease(buffer);
        return NULL;
    }
    return buffer;
}

/// Makes a picture of what it shows, for while something lies over it. One at a time.
void web_view_snapshot(uint64_t page) {
    MisoWebPage *p = web_view_page_at(page);
    if (p->is_snapshotting || p->view.window == nil || NSIsEmptyRect(p->view.bounds)) return;
    p->is_snapshotting = true;
    WKSnapshotConfiguration *config = [WKSnapshotConfiguration new];
    config.afterScreenUpdates = NO;
    __weak MisoWebPage *weak = p;
    [p->view takeSnapshotWithConfiguration:config completionHandler:^(NSImage *picture, NSError *error) {
        (void)error;
        NSSize size = picture ? picture.size : NSZeroSize;
        CGImageRef image = [picture CGImageForProposedRect:NULL context:nil hints:nil];
        if (image) CGImageRetain(image);
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            CVPixelBufferRef buffer = image ? pixel_buffer_of(image) : NULL;
            if (image) CGImageRelease(image);
            dispatch_async(dispatch_get_main_queue(), ^{
                MisoWebPage *q = weak;
                if (!q) {
                    if (buffer) CVPixelBufferRelease(buffer);
                    return;
                }
                q->is_snapshotting = false;
                if (!buffer) return;
                if (q->snapshot) CVPixelBufferRelease(q->snapshot);
                q->snapshot = buffer;
                q->snapshot_size = size;
                q->has_snapshot = true;
                [q changed];
            });
        });
    }];
}

/// The picture that came since the last call, a CVPixelBufferRef that the caller releases, or 0.
uint64_t web_view_take_snapshot(uint64_t page) {
    MisoWebPage *p = web_view_page_at(page);
    CVPixelBufferRef buffer = p->snapshot;
    p->snapshot = NULL;
    return (uint64_t)(uintptr_t)buffer;
}
void web_view_release_snapshot(uint64_t buffer) { CVPixelBufferRelease((CVPixelBufferRef)(uintptr_t)buffer); }

/// Runs the main run loop for up to `ms`, for tests without the loop of a window.
void web_view_run_loop(uint64_t ms) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        [[NSRunLoop mainRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:ms / 1000.0]];
    }
}
