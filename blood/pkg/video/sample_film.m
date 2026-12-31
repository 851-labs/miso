// A made-up film: a sun goes over three ridges. Our own code draws it, so nothing has to be bundled.
#import <AVFoundation/AVFoundation.h>
#include <math.h>
#include <stdlib.h>
#include "sample_film.h"

enum { FILM_WIDTH = 640, FILM_HEIGHT = 360, FILM_FPS = 24, FILM_SECONDS = 12 };

static void set_color(CGContextRef c, unsigned rgb) {
    CGContextSetRGBFillColor(c, ((rgb >> 16) & 255) / 255.0, ((rgb >> 8) & 255) / 255.0, (rgb & 255) / 255.0, 1);
}
static void draw_ridge(CGContextRef c, unsigned rgb, double base, double height, double shift, CGFloat w, CGFloat h) {
    CGContextBeginPath(c);
    CGContextMoveToPoint(c, 0, 0);
    for (int i = 0; i <= 80; i++) {
        double x = i / 80.0, at = x * 9 + shift;
        CGContextAddLineToPoint(c, x * w, (base + height * (sin(at) * 0.6 + sin(at * 2.3 + 1) * 0.3)) * h);
    }
    CGContextAddLineToPoint(c, w, 0);
    CGContextClosePath(c);
    set_color(c, rgb);
    CGContextFillPath(c);
}

void draw_sample_film(CGContextRef c, double seconds, size_t width, size_t height) {
    CGFloat w = width, h = height;
    double t = seconds / FILM_SECONDS;
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGFloat sky[] = { 0.98, 0.84, 0.65, 1, 0.33, 0.52, 0.65, 1 };
    CGGradientRef g = CGGradientCreateWithColorComponents(space, sky, NULL, 2);
    CGContextDrawLinearGradient(c, g, CGPointMake(0, h * 0.2), CGPointMake(0, h), kCGGradientDrawsBeforeStartLocation);
    CGGradientRelease(g);
    CGColorSpaceRelease(space);
    CGFloat side = h * 0.16, x = w * (0.12 + 0.76 * t), y = h * (0.42 + 0.36 * sin(t * M_PI));
    set_color(c, 0xFFF1C6);
    CGContextFillEllipseInRect(c, CGRectMake(x - side / 2, y - side / 2, side, side));
    draw_ridge(c, 0x8A9CA9, 0.42, 0.12, 0.5 + t * 0.8, w, h);
    draw_ridge(c, 0x476E85, 0.28, 0.12, 2.4 + t * 1.8, w, h);
    draw_ridge(c, 0x1E455D, 0.14, 0.10, 4.1 + t * 3.2, w, h);
}

static bool write_film(NSURL *to) {
    NSError *error = nil;
    AVAssetWriter *writer = [AVAssetWriter assetWriterWithURL:to fileType:AVFileTypeMPEG4 error:&error];
    if (!writer) return false;
    AVAssetWriterInput *input = [AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeVideo outputSettings:@{
        AVVideoCodecKey: AVVideoCodecTypeH264, AVVideoWidthKey: @(FILM_WIDTH), AVVideoHeightKey: @(FILM_HEIGHT),
    }];
    AVAssetWriterInputPixelBufferAdaptor *frames = [AVAssetWriterInputPixelBufferAdaptor
        assetWriterInputPixelBufferAdaptorWithAssetWriterInput:input
        sourcePixelBufferAttributes:@{
            (id)kCVPixelBufferPixelFormatTypeKey: @(kCVPixelFormatType_32BGRA),
            (id)kCVPixelBufferWidthKey: @(FILM_WIDTH), (id)kCVPixelBufferHeightKey: @(FILM_HEIGHT),
        }];
    [writer addInput:input];
    if (![writer startWriting]) return false;
    [writer startSessionAtSourceTime:kCMTimeZero];
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    for (int i = 0; i < FILM_FPS * FILM_SECONDS; i++) {
        @autoreleasepool {
            while (!input.readyForMoreMediaData && writer.status == AVAssetWriterStatusWriting) usleep(500);
            CVPixelBufferRef px = NULL;
            if (CVPixelBufferPoolCreatePixelBuffer(NULL, frames.pixelBufferPool, &px) != kCVReturnSuccess) break;
            CVPixelBufferLockBaseAddress(px, 0);
            CGContextRef c = CGBitmapContextCreate(CVPixelBufferGetBaseAddress(px), FILM_WIDTH, FILM_HEIGHT, 8, CVPixelBufferGetBytesPerRow(px), space, (CGBitmapInfo)kCGImageAlphaNoneSkipFirst | kCGBitmapByteOrder32Little);
            if (c) { draw_sample_film(c, (double)i / FILM_FPS, FILM_WIDTH, FILM_HEIGHT); CGContextRelease(c); }
            CVPixelBufferUnlockBaseAddress(px, 0);
            [frames appendPixelBuffer:px withPresentationTime:CMTimeMake(i, FILM_FPS)];
            CVPixelBufferRelease(px);
        }
    }
    CGColorSpaceRelease(space);
    [input markAsFinished];
    dispatch_semaphore_t done = dispatch_semaphore_create(0);
    [writer finishWritingWithCompletionHandler:^{ dispatch_semaphore_signal(done); }];
    dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, 10LL * NSEC_PER_SEC));
    return writer.status == AVAssetWriterStatusCompleted;
}

/// The film of this program, which goes when it ends.
static NSURL *film = nil;
static void remove_film(void) { if (film) [NSFileManager.defaultManager removeItemAtURL:film error:nil]; }

NSURL *sample_film_url(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        // A name of its own, so that two apps never write the same file.
        NSString *name = [NSString stringWithFormat:@"sample-film-%@.mp4", NSUUID.UUID.UUIDString];
        NSURL *to = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:name]];
        if (write_film(to)) {
            film = to;
            atexit(remove_film);
        } else {
            [NSFileManager.defaultManager removeItemAtURL:to error:nil];
        }
    });
    return film;
}
