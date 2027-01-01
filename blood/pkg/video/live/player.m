// The Mac's own player for one video. The window's thread never waits for it: making the first player of a program and
// asking for the time while it gets ready can each take longer than several frames. So whatever may wait runs on the
// video's own queue, one after the other, which AVFoundation allows since macOS 13. The window reads what was last seen.
#import <AVFoundation/AVFoundation.h>
#import <QuartzCore/QuartzCore.h>
#include <os/lock.h>
#include <stdbool.h>
#include <stdint.h>
#include <unistd.h>
#include "sample_film.h"

/// How often the queue looks at a video that loads, so that the window hears at once when it can play.
static const int64_t LOADING_LOOK_MS = 4;

/// What is known of the video.
typedef struct {
    CMTime time;
    double duration, width, height;
    bool is_ready, has_failed;
    /// It failed, and there is no file.
    bool is_missing;
} VideoState;

@interface MisoVideo : NSObject {
@public
    /// What the window asks for, in its order. `player`, `item` and `is_closed` belong to it.
    dispatch_queue_t queue;
    AVPlayer *player;
    /// nil until there is a file, which the made-up film has to be written for.
    AVPlayerItem *item;
    bool is_closed;
    /// For all that follows, which both threads use. Nothing is called while it is held.
    os_unfair_lock lock;
    AVPlayerItemVideoOutput *output;
    VideoState state;
    /// Where the last seek goes. A drag asks for more than the player can do, so only the newest one is next.
    CMTime wanted;
    bool is_seeking, has_next;
    /// The queue is about to look at the player.
    bool is_looking;
}
@end

static double seconds_of(CMTime t) { return CMTIME_IS_NUMERIC(t) ? CMTimeGetSeconds(t) : 0; }

@implementation MisoVideo
- (bool)hasNoFile {
    NSURL *url = [item.asset isKindOfClass:AVURLAsset.class] ? ((AVURLAsset *)item.asset).URL : nil;
    return url.isFileURL && access(url.fileSystemRepresentation, F_OK) != 0;
}
/// Sees how far the video is. On its queue.
- (void)look {
    if (!item || is_closed) return;
    CGSize size = item.presentationSize;
    AVPlayerItemStatus status = item.status;
    VideoState now = {
        .time = player.currentTime, .duration = seconds_of(item.duration), .width = size.width,
        .height = size.height, .is_ready = status == AVPlayerItemStatusReadyToPlay,
        .has_failed = status == AVPlayerItemStatusFailed,
        .is_missing = status == AVPlayerItemStatusFailed && [self hasNoFile],
    };
    os_unfair_lock_lock(&lock);
    state = now;
    os_unfair_lock_unlock(&lock);
}
/// Looks again and again until it can play or never will. On its queue.
- (void)lookWhileLoading {
    [self look];
    if (is_closed || item.status != AVPlayerItemStatusUnknown) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, LOADING_LOOK_MS * (int64_t)NSEC_PER_MSEC), queue, ^{
        [self lookWhileLoading];
    });
}
/// Goes to the newest place that was asked for, unless it is still on its way to another one. On its queue.
- (void)seekNext {
    if (!item || is_closed) return;
    os_unfair_lock_lock(&lock);
    bool goes = has_next && !is_seeking;
    CMTime to = wanted;
    if (goes) { is_seeking = true; has_next = false; }
    os_unfair_lock_unlock(&lock);
    if (!goes) return;
    __weak MisoVideo *weak = self;
    dispatch_queue_t own = queue;
    [player seekToTime:to toleranceBefore:kCMTimeZero toleranceAfter:kCMTimeZero completionHandler:^(BOOL finished) {
        (void)finished;
        dispatch_async(own, ^{
            MisoVideo *v = weak;
            if (!v) return;
            // The new place is known before the seek counts as done, or the bar would jump back for a moment.
            [v look];
            os_unfair_lock_lock(&v->lock);
            v->is_seeking = false;
            os_unfair_lock_unlock(&v->lock);
            [v seekNext];
        });
    }];
}
/// Makes the player and what its frames come from, which takes longest for the first video of a program. On its queue.
- (void)makePlayer {
    player = [AVPlayer new];
    player.actionAtItemEnd = AVPlayerActionAtItemEndPause;
    // The renderer takes sRGB. The Mac converts from what the video has, also from HDR.
    AVPlayerItemVideoOutput *frames = [[AVPlayerItemVideoOutput alloc] initWithOutputSettings:@{
        (id)kCVPixelBufferPixelFormatTypeKey: @(kCVPixelFormatType_32BGRA),
        (id)kCVPixelBufferMetalCompatibilityKey: @YES,
        (id)kCVPixelBufferIOSurfacePropertiesKey: @{},
        AVVideoColorPropertiesKey: @{
            AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
            AVVideoTransferFunctionKey: AVVideoTransferFunction_IEC_sRGB,
            AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
        },
    }];
    os_unfair_lock_lock(&lock);
    output = frames;
    os_unfair_lock_unlock(&lock);
}
/// Gives it the file at `url`, which the player then loads by itself. nil if there is none. On its queue.
- (void)attach:(NSURL *)url {
    if (is_closed) return;
    if (!url) {
        os_unfair_lock_lock(&lock);
        state.has_failed = true;
        os_unfair_lock_unlock(&lock);
        return;
    }
    item = [AVPlayerItem playerItemWithURL:url];
    [item addOutput:output];
    [player replaceCurrentItemWithPlayerItem:item];
    [self seekNext];
    [self lookWhileLoading];
}
@end

static MisoVideo *video_at(uint64_t handle) { return (__bridge MisoVideo *)(void *)(uintptr_t)handle; }

/// Opens the file at `path`, at its start and paused. 0 if that is no path. `video_close` lets go of it.
uint64_t video_open(const uint8_t *path, uint64_t len) {
    @autoreleasepool {
        NSString *name = [[NSString alloc] initWithBytes:path length:len encoding:NSUTF8StringEncoding];
        if (name.length == 0) return 0;
        MisoVideo *v = [MisoVideo new];
        v->lock = OS_UNFAIR_LOCK_INIT;
        v->queue = dispatch_queue_create("miso.video", dispatch_queue_attr_make_with_qos_class(
            DISPATCH_QUEUE_SERIAL_WITH_AUTORELEASE_POOL, QOS_CLASS_USER_INITIATED, 0));
        dispatch_async(v->queue, ^{ [v makePlayer]; });
        if ([name hasPrefix:@SAMPLE_PREFIX]) {
            // The film is written while the player is made.
            dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
                NSURL *url = sample_film_url();
                dispatch_async(v->queue, ^{ [v attach:url]; });
            });
        } else {
            dispatch_async(v->queue, ^{ [v attach:[NSURL fileURLWithPath:name]]; });
        }
        return (uint64_t)(uintptr_t)CFBridgingRetain(v);
    }
}

void video_close(uint64_t handle) {
    if (handle == 0) return;
    @autoreleasepool {
        MisoVideo *v = CFBridgingRelease((void *)(uintptr_t)handle);
        dispatch_async(v->queue, ^{
            v->is_closed = true;
            [v->player pause];
            [v->player replaceCurrentItemWithPlayerItem:nil];
        });
    }
}

void video_play(uint64_t handle, bool plays) {
    @autoreleasepool {
        MisoVideo *v = video_at(handle);
        dispatch_async(v->queue, ^{
            if (plays) [v->player play]; else [v->player pause];
            [v look];
        });
    }
}

void video_mute(uint64_t handle, bool is_muted) {
    @autoreleasepool {
        MisoVideo *v = video_at(handle);
        dispatch_async(v->queue, ^{ v->player.muted = is_muted; });
    }
}

void video_seek(uint64_t handle, double seconds) {
    @autoreleasepool {
        MisoVideo *v = video_at(handle);
        os_unfair_lock_lock(&v->lock);
        v->wanted = CMTimeMakeWithSeconds(seconds, 90000);
        v->has_next = true;
        os_unfair_lock_unlock(&v->lock);
        dispatch_async(v->queue, ^{ [v seekNext]; });
    }
}

/// Fills in where it is, how long it is in seconds, and how wide and high its picture is. Gives 0 while it loads, 1
/// when it can play, 2 if it never can. With 4 added it is on its way to another place. It says what the video's queue
/// saw since the last call, and has it look again.
uint64_t video_status(uint64_t handle, double *out, uint64_t room) {
    @autoreleasepool {
        MisoVideo *v = video_at(handle);
        if (room < 4) return 2;
        os_unfair_lock_lock(&v->lock);
        VideoState now = v->state;
        bool is_moving = v->is_seeking || v->has_next, looks = !v->is_looking;
        double seconds = seconds_of(is_moving ? v->wanted : now.time);
        v->is_looking = true;
        os_unfair_lock_unlock(&v->lock);
        if (looks) dispatch_async(v->queue, ^{
            os_unfair_lock_lock(&v->lock);
            v->is_looking = false;
            os_unfair_lock_unlock(&v->lock);
            [v look];
        });
        out[0] = seconds;
        out[1] = now.duration;
        out[2] = now.width;
        out[3] = now.height;
        if (now.has_failed) return now.is_missing ? 10 : 2;
        return (now.is_ready ? 1 : 0) + (is_moving ? 4 : 0);
    }
}

/// The frame that is due now, a CVPixelBuffer, if it is another one than the last. The caller releases it.
uint64_t video_take_frame(uint64_t handle) {
    @autoreleasepool {
        MisoVideo *v = video_at(handle);
        os_unfair_lock_lock(&v->lock);
        AVPlayerItemVideoOutput *output = v->output;
        CMTime seen = v->state.time;
        os_unfair_lock_unlock(&v->lock);
        if (!output) return 0;
        CMTime now = [output itemTimeForHostTime:CACurrentMediaTime()];
        if (!CMTIME_IS_NUMERIC(now)) now = seen;
        if (![output hasNewPixelBufferForItemTime:now]) return 0;
        return (uint64_t)(uintptr_t)[output copyPixelBufferForItemTime:now itemTimeForDisplay:NULL];
    }
}
void video_release_frame(uint64_t frame) { CVPixelBufferRelease((CVPixelBufferRef)(uintptr_t)frame); }

/// Runs the main run loop for up to `ms`, for tests without the loop of a window. AVFoundation reports there.
void video_run_loop(uint64_t ms) {
    @autoreleasepool { CFRunLoopRunInMode(kCFRunLoopDefaultMode, (double)ms / 1000, true); }
}
