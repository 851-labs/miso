// What web_view.m and document.m share: the page that page_views.blood has by its number.
#pragma once
#import <AppKit/AppKit.h>
#import <CoreVideo/CoreVideo.h>
#import <WebKit/WebKit.h>
#include <stdbool.h>
#include <stdint.h>

@class MisoDocument;

@interface MisoWebPage : NSObject <WKNavigationDelegate, WKUIDelegate> {
@public
    WKWebView *view;
    uint64_t changes;
    bool has_failed;
    int64_t failure_code;
    // Links for the app to open, the first first: those that asked for a window of their own, and all of a document.
    NSMutableArray<NSString *> *opened;
    // The newest picture of the page, which the window takes, and whether one is being made.
    CVPixelBufferRef snapshot;
    // How large the page was in it, in points. The page may have another size by now.
    NSSize snapshot_size;
    bool is_snapshotting;
    bool has_snapshot;
    // What a page of document.m shows. Nil for a page of the web.
    MisoDocument *document;
}
/// Something is new, so the window reads it.
- (void)changed;
@end

MisoWebPage *web_view_page_at(uint64_t page);
/// A page around `view`, which it watches from now on.
MisoWebPage *web_view_new_page(WKWebView *view);

bool web_view_document_allows(MisoWebPage *p, WKNavigationAction *action);
void web_view_tell_document_link(MisoWebPage *p, NSURL *url);
void web_view_document_loaded(MisoWebPage *p);
void web_view_reload_document(MisoWebPage *p);
