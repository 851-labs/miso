// The picture that stands for a video until it plays: `View.picture` with "video:" and the path of the file.
#import <AVFoundation/AVFoundation.h>
#include <math.h>
#include <string.h>
#include "../../upstream/ui/mac/ui_pictures.h"
#include "sample_film.h"

// A file on a slow disk may take a while. The picture stays empty after that.
#define POSTER_WAIT_NS (10uLL * NSEC_PER_SEC)

static CGImageRef frame_at(AVAssetImageGenerator *from, double seconds) CF_RETURNS_RETAINED {
    dispatch_semaphore_t done = dispatch_semaphore_create(0);
    __block id found = nil;
    [from generateCGImageAsynchronouslyForTime:CMTimeMakeWithSeconds(seconds, 600) completionHandler:^(CGImageRef image, CMTime time, NSError *error) {
        (void)time, (void)error;
        found = (__bridge id)image;
        dispatch_semaphore_signal(done);
    }];
    if (dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, (int64_t)POSTER_WAIT_NS)) != 0) {
        [from cancelAllCGImageGeneration];
        return NULL;
    }
    return (CGImageRef)CFBridgingRetain(found);
}

/// Many videos fade in from black, which says nothing about them.
static bool is_dark(CGImageRef image) {
    uint8_t px[16 * 16 * 4] = { 0 };
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef c = CGBitmapContextCreate(px, 16, 16, 8, 64, space, (CGBitmapInfo)kCGImageAlphaNoneSkipLast);
    CGColorSpaceRelease(space);
    if (!c) return false;
    CGContextDrawImage(c, CGRectMake(0, 0, 16, 16), image);
    CGContextRelease(c);
    unsigned sum = 0;
    for (size_t i = 0; i < sizeof px; i += 4) sum += px[i] + px[i + 1] + px[i + 2];
    return sum / (16 * 16 * 3) < 6;
}

static bool paint_poster(CGContextRef c, const char *name, uint32_t w, uint32_t h) {
    NSString *path = [NSString stringWithUTF8String:name + strlen("video:")];
    if (path.length == 0) return false;
    if ([path hasPrefix:@SAMPLE_PREFIX]) {
        CGContextTranslateCTM(c, 0, h);
        CGContextScaleCTM(c, 1, -1);
        draw_sample_film(c, 0, w, h);
        return true;
    }
    AVAssetImageGenerator *from = [AVAssetImageGenerator assetImageGeneratorWithAsset:[AVURLAsset assetWithURL:[NSURL fileURLWithPath:path]]];
    from.appliesPreferredTrackTransform = YES;
    from.maximumSize = CGSizeMake(w, h);
    CGImageRef image = frame_at(from, 0);
    if (!image) return false;
    if (is_dark(image)) {
        CGImageRef later = frame_at(from, 1);
        if (later) { CGImageRelease(image); image = later; }
    }
    // It keeps its shape in a box of another one, on black.
    CGContextSetRGBFillColor(c, 0, 0, 0, 1);
    CGContextFillRect(c, CGRectMake(0, 0, w, h));
    double iw = CGImageGetWidth(image), ih = CGImageGetHeight(image);
    double scale = fmin(w / iw, h / ih);
    CGRect at = CGRectMake(round((w - iw * scale) / 2), round((h - ih * scale) / 2), round(iw * scale), round(ih * scale));
    CGContextTranslateCTM(c, 0, h);
    CGContextScaleCTM(c, 1, -1);
    CGContextSetInterpolationQuality(c, kCGInterpolationHigh);
    CGContextDrawImage(c, at, image);
    CGImageRelease(image);
    return true;
}
UI_PICTURE_PAINTER(video_poster, "video:", paint_poster);
