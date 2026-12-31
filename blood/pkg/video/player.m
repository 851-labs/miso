// The Mac's own player for one video. All of it runs on the main thread, and nothing here waits: AVFoundation loads
// the file by itself, and the made-up film is written on another thread.
#import <AVFoundation/AVFoundation.h>
#import <QuartzCore/QuartzCore.h>
#include <stdbool.h>
#include <stdint.h>
#include "sample_film.h"

@interface MisoVideo : NSObject {
@public
    AVPlayer *player;
    /// nil until the made-up film has been written.
    AVPlayerItem *item;
    AVPlayerItemVideoOutput *output;
    /// Where the last seek goes. A drag asks for more than the player can do, so only the newest one is next.
    CMTime wanted;
    bool is_seeking, has_next;
    /// The made-up film couldn't be written.
    bool has_failed;
}
@end
@implementation MisoVideo
- (void)seekNext {
    if (!item) return;
    is_seeking = true;
    has_next = false;
    __weak MisoVideo *weak = self;
    [player seekToTime:wanted toleranceBefore:kCMTimeZero toleranceAfter:kCMTimeZero completionHandler:^(BOOL finished) {
        (void)finished;
        dispatch_async(dispatch_get_main_queue(), ^{
            MisoVideo *v = weak;
            if (!v) return;
            v->is_seeking = false;
            if (v->has_next) [v seekNext];
        });
    }];
}
@end

static MisoVideo *video_at(uint64_t handle) { return (__bridge MisoVideo *)(void *)(uintptr_t)handle; }

/// Gives `v` the file at `url`, which the player then loads by itself.
static void attach_item(MisoVideo *v, NSURL *url) {
    v->item = [AVPlayerItem playerItemWithURL:url];
    // The renderer takes sRGB. The Mac converts from what the video has, also from HDR.
    v->output = [[AVPlayerItemVideoOutput alloc] initWithOutputSettings:@{
        (id)kCVPixelBufferPixelFormatTypeKey: @(kCVPixelFormatType_32BGRA),
        (id)kCVPixelBufferMetalCompatibilityKey: @YES,
        (id)kCVPixelBufferIOSurfacePropertiesKey: @{},
        AVVideoColorPropertiesKey: @{
            AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
            AVVideoTransferFunctionKey: AVVideoTransferFunction_IEC_sRGB,
            AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
        },
    }];
    [v->item addOutput:v->output];
    [v->player replaceCurrentItemWithPlayerItem:v->item];
    if (v->has_next) [v seekNext];
}

/// Opens the file at `path`, at its start and paused. 0 if that is no path. `video_close` lets go of it.
uint64_t video_open(const uint8_t *path, uint64_t len) {
    @autoreleasepool {
        NSString *name = [[NSString alloc] initWithBytes:path length:len encoding:NSUTF8StringEncoding];
        if (name.length == 0) return 0;
        MisoVideo *v = [MisoVideo new];
        v->player = [AVPlayer new];
        v->player.actionAtItemEnd = AVPlayerActionAtItemEndPause;
        if ([name hasPrefix:@SAMPLE_PREFIX]) {
            __weak MisoVideo *weak = v;
            dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
                NSURL *url = sample_film_url();
                dispatch_async(dispatch_get_main_queue(), ^{
                    MisoVideo *later = weak;
                    if (!later) return;
                    if (url) attach_item(later, url); else later->has_failed = true;
                });
            });
        } else {
            attach_item(v, [NSURL fileURLWithPath:name]);
        }
        return (uint64_t)(uintptr_t)CFBridgingRetain(v);
    }
}

void video_close(uint64_t handle) {
    if (handle == 0) return;
    @autoreleasepool {
        MisoVideo *v = CFBridgingRelease((void *)(uintptr_t)handle);
        [v->player pause];
        [v->player replaceCurrentItemWithPlayerItem:nil];
    }
}

void video_play(uint64_t handle, bool plays) {
    @autoreleasepool {
        MisoVideo *v = video_at(handle);
        if (plays) [v->player play]; else [v->player pause];
    }
}

void video_mute(uint64_t handle, bool is_muted) { video_at(handle)->player.muted = is_muted; }

void video_seek(uint64_t handle, double seconds) {
    @autoreleasepool {
        MisoVideo *v = video_at(handle);
        v->wanted = CMTimeMakeWithSeconds(seconds, 90000);
        v->has_next = true;
        if (!v->is_seeking) [v seekNext];
    }
}

static double seconds_of(CMTime t) { return CMTIME_IS_NUMERIC(t) ? CMTimeGetSeconds(t) : 0; }

/// Fills in where it is, how long it is in seconds, and how wide and high its picture is. Gives 0 while it loads, 1
/// when it can play, 2 if it never can. With 4 added it is on its way to another place.
uint64_t video_status(uint64_t handle, double *out, uint64_t room) {
    @autoreleasepool {
        MisoVideo *v = video_at(handle);
        if (room < 4) return 2;
        if (!v->item) return v->has_failed ? 2 : 0;
        out[0] = v->is_seeking ? seconds_of(v->wanted) : seconds_of(v->player.currentTime);
        out[1] = seconds_of(v->item.duration);
        CGSize size = v->item.presentationSize;
        out[2] = size.width;
        out[3] = size.height;
        uint64_t moving = v->is_seeking ? 4 : 0;
        if (v->item.status == AVPlayerItemStatusFailed) return 2;
        return (v->item.status == AVPlayerItemStatusReadyToPlay ? 1 : 0) + moving;
    }
}

/// The frame that is due now, a CVPixelBuffer, if it is another one than the last. The caller releases it.
uint64_t video_take_frame(uint64_t handle) {
    @autoreleasepool {
        MisoVideo *v = video_at(handle);
        if (!v->output) return 0;
        CMTime now = [v->output itemTimeForHostTime:CACurrentMediaTime()];
        if (!CMTIME_IS_NUMERIC(now)) now = v->player.currentTime;
        if (![v->output hasNewPixelBufferForItemTime:now]) return 0;
        return (uint64_t)(uintptr_t)[v->output copyPixelBufferForItemTime:now itemTimeForDisplay:NULL];
    }
}
void video_release_frame(uint64_t frame) { CVPixelBufferRelease((CVPixelBufferRef)(uintptr_t)frame); }
