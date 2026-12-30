// Hearing about changes in folders, for `watch.blood`.
#include "hear.h"
#include <fcntl.h>
#include <stdint.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

// Something of which the kernel tells, and which file that was.
@interface MisoMind : NSObject {
@public
    dispatch_source_t source;
    dev_t disk;
    ino_t file;
}
@end
@implementation MisoMind
@end
// The folders with changes that nobody took yet. `rest` guards the other fields and is signalled when there is
// something to take.
@interface MisoFolderWatch : NSObject {
@public
    NSCondition *rest;
    NSMutableSet<NSString *> *moved;
    bool everything;
    bool stopped;
    NSArray<NSString *> *roots;
    dispatch_queue_t queue;
    DiskEar *ear;
    uint64_t how;
    // Under load the system leaves out changes without a word. So after many, anything can have changed: `heard` has the
    // folders of about the last second. The kernel says too what changes right in the folders of `minds`, and `felt` has
    // those of which the system hasn't told yet. `turn` is another one for each watch that is opened.
    NSMutableSet<NSString *> *heard;
    NSMutableDictionary<NSString *, NSNumber *> *felt;
    NSMutableDictionary<NSString *, MisoMind *> *minds;
    bool busy, waits;
    uint64_t turn;
    id front;
    // One `mind` after the other. Nothing else waits for this, since a volume can take its time.
    NSLock *minding;
    bool meets;
}
@end
@implementation MisoFolderWatch
@end

// With more folders than this in a second, some can be missing. After so many seconds without a word from the system it
// has lost something, and more than this. An app from the Finder starts with 256 files, so only some are held open.
enum { FEW = 8, LOST_AFTER = 5, MOST_MINDS = 64 };

// AppKit's name for "the app is in front now". A program without a window never says it.
static NSNotificationName const FRONT = @"NSApplicationDidBecomeActiveNotification";

// A second later, with `rest` locked by the caller.
static void doubt(MisoFolderWatch *w) {
    if (w->waits) return;
    w->waits = true;
    uint64_t turn = w->turn;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), w->queue, ^{
        [w->rest lock];
        if (w->turn == turn) {
            // Once more after the last of many, as their end can be missing too.
            bool was = w->busy;
            w->waits = false;
            w->busy = w->heard.count > FEW;
            [w->heard removeAllObjects];
            for (NSString *name in w->felt.allKeys) {
                int seconds = w->felt[name].intValue + 1;
                w->felt[name] = seconds < LOST_AFTER ? @(seconds) : nil;
                if (seconds == 1) [w->moved addObject:name];
                if (seconds >= LOST_AFTER) w->everything = true;
            }
            if (was || w->busy) w->everything = true;
            if (w->busy || w->felt.count > 0) doubt(w);
            [w->rest signal];
        }
        [w->rest unlock];
    });
}

void disk_watch_to_front(void);
// Has the kernel tell of a file, or of the names in a folder. `name` is the folder that is told then, as the system
// writes it. Nobody holds `rest` meanwhile: a volume can take its time.
static MisoMind *listen_to(MisoFolderWatch *w, NSString *path, NSString *name, MisoMind *old) {
    struct stat now;
    if (w->meets) disk_watch_to_front();
    // One that isn't there yet has only the system to tell of it.
    if (stat(path.fileSystemRepresentation, &now) != 0) return nil;
    if (old && old->disk == now.st_dev && old->file == now.st_ino) return old;
    int file = open(path.fileSystemRepresentation, O_EVTONLY | O_CLOEXEC | O_NONBLOCK);
    if (file < 0) return nil;
    // Another file in its place is the end of this one.
    unsigned long what = DISPATCH_VNODE_WRITE | DISPATCH_VNODE_EXTEND | DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME;
    dispatch_source_t source = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, (uintptr_t)file, what, w->queue);
    if (!source || fstat(file, &now) != 0) {
        if (source) {
            dispatch_resume(source);
            dispatch_source_cancel(source);
        }
        close(file);
        return nil;
    }
    __weak MisoFolderWatch *watch = w;
    dispatch_source_set_event_handler(source, ^{
        MisoFolderWatch *one = watch;
        if (!one) return;
        [one->rest lock];
        // The system told just now, perhaps of what was before this.
        if ([one->heard containsObject:name]) {
            [one->moved addObject:name];
            [one->rest signal];
        } else if (!one->felt[name]) {
            one->felt[name] = @0;
            doubt(one);
        }
        [one->rest unlock];
    });
    dispatch_source_set_cancel_handler(source, ^{ close(file); });
    dispatch_resume(source);
    MisoMind *mind = [MisoMind new];
    mind->source = source;
    mind->disk = now.st_dev;
    mind->file = now.st_ino;
    return mind;
}
static NSString *with_slash(NSString *folder) {
    return [folder hasSuffix:@"/"] ? folder : [folder stringByAppendingString:@"/"];
}

static void hear(MisoFolderWatch *w, NSArray<NSString *> *all, const FSEventStreamEventFlags *flags) {
    // The system lost some, or the folder itself was moved.
    FSEventStreamEventFlags lost = kFSEventStreamEventFlagMustScanSubDirs | kFSEventStreamEventFlagUserDropped |
                                   kFSEventStreamEventFlagKernelDropped | kFSEventStreamEventFlagRootChanged;
    [w->rest lock];
    for (size_t i = 0; i < all.count; i++) {
        if (flags[i] & lost) w->everything = true;
        else [w->moved addObject:all[i]];
        [w->heard addObject:all[i]];
        w->felt[all[i]] = nil;
    }
    if (w->heard.count > 0) doubt(w);
    [w->rest signal];
    [w->rest unlock];
}

// `how` is one of `HEAR_…`.
uint64_t disk_watch_new(uint64_t how) {
    @autoreleasepool {
        MisoFolderWatch *w = [MisoFolderWatch new];
        w->how = how;
        w->rest = [NSCondition new];
        w->moved = [NSMutableSet new];
        w->heard = [NSMutableSet new];
        w->felt = [NSMutableDictionary new];
        w->minds = [NSMutableDictionary new];
        w->minding = [NSLock new];
        w->queue = dispatch_queue_create("miso.disk.watch", DISPATCH_QUEUE_SERIAL);
        // Whoever comes back to the app sees what is there, whatever the system lost meanwhile.
        __weak MisoFolderWatch *watch = w;
        w->front = [NSNotificationCenter.defaultCenter addObserverForName:FRONT object:nil queue:nil
                                                               usingBlock:^(NSNotification *_) {
            (void)_;
            MisoFolderWatch *one = watch;
            if (!one) return;
            [one->rest lock];
            one->everything = one->everything || one->roots.count > 0;
            [one->rest signal];
            [one->rest unlock];
        }];
        return (uint64_t)(uintptr_t)CFBridgingRetain(w);
    }
}
static MisoFolderWatch *watch_of(uint64_t handle) { return (__bridge MisoFolderWatch *)(void *)(uintptr_t)handle; }

// For tests: what the system would say about these paths, each with a 0 after it. It loses changes only under load.
void disk_watch_told(uint64_t handle, const uint8_t *paths, size_t length, uint32_t flags) {
    @autoreleasepool {
        NSString *all = [[NSString alloc] initWithBytes:paths length:length encoding:NSUTF8StringEncoding];
        NSMutableArray<NSString *> *each = [[all componentsSeparatedByString:@"\0"] mutableCopy];
        [each removeObject:@""];
        NSMutableData *same = [NSMutableData new];
        for (NSUInteger i = 0; i < each.count; i++) [same appendBytes:&flags length:sizeof flags];
        hear(watch_of(handle), each, same.bytes);
    }
}

// Has the kernel tell of these too, besides the folders of the watch: files, and folders with the names in them, by
// their real paths, each with a 0 after it. In place of those before, and only the first of many.
void disk_watch_paths(uint64_t handle, const uint8_t *paths, size_t length) {
    @autoreleasepool {
        MisoFolderWatch *w = watch_of(handle);
        NSString *all = [[NSString alloc] initWithBytes:paths length:length encoding:NSUTF8StringEncoding];
        NSMutableOrderedSet<NSString *> *wanted = [NSMutableOrderedSet new];
        for (NSString *path in [all componentsSeparatedByString:@"\0"])
            if (path.length && wanted.count < MOST_MINDS) [wanted addObject:path];
        [w->minding lock];
        [w->rest lock];
        uint64_t turn = w->turn;
        NSArray<NSString *> *roots = w->roots;
        NSDictionary<NSString *, MisoMind *> *before = [w->minds copy];
        [w->rest unlock];
        // Nobody listens any more.
        if (roots.count == 0) {
            [w->minding unlock];
            return;
        }
        NSMutableDictionary<NSString *, MisoMind *> *now = [NSMutableDictionary new];
        for (NSString *root in roots) now[root] = before[root];
        for (NSString *path in wanted) {
            struct stat it;
            if (stat(path.fileSystemRepresentation, &it) != 0) continue;
            NSString *folder = S_ISDIR(it.st_mode) ? path : path.stringByDeletingLastPathComponent;
            now[path] = listen_to(w, path, with_slash(folder), before[path]);
        }
        [w->rest lock];
        // Closed or opened anew meanwhile: then these are nobody's.
        bool ours = w->turn == turn;
        NSDictionary<NSString *, MisoMind *> *gone = ours ? before : now, *kept = ours ? now : before;
        if (ours) w->minds = now;
        [w->rest unlock];
        for (NSString *path in gone)
            if (gone[path] != kept[path]) dispatch_source_cancel(gone[path]->source);
        [w->minding unlock];
    }
}

// For tests: the app comes to the front.
void disk_watch_to_front(void) {
    @autoreleasepool { [NSNotificationCenter.defaultCenter postNotificationName:FRONT object:nil]; }
}
// For tests: how many files and folders it holds open.
uint64_t disk_watch_holds(uint64_t handle) {
    @autoreleasepool {
        MisoFolderWatch *w = watch_of(handle);
        [w->rest lock];
        uint64_t count = w->minds.count;
        [w->rest unlock];
        return count;
    }
}
// For tests: from now on the app comes to the front whenever the disk is asked about a path.
void disk_watch_meet(uint64_t handle) { watch_of(handle)->meets = true; }

// Ends the watching of a folder, and forgets what nobody took.
void disk_watch_close(uint64_t handle) {
    @autoreleasepool {
        MisoFolderWatch *w = watch_of(handle);
        if (w->ear) {
            disk_hear_end(w->ear);
            w->ear = nil;
            // A call that has begun is over after this.
            dispatch_sync(w->queue, ^{});
        }
        [w->rest lock];
        for (NSString *path in w->minds) dispatch_source_cancel(w->minds[path]->source);
        [w->minds removeAllObjects];
        w->roots = nil;
        [w->moved removeAllObjects];
        [w->heard removeAllObjects];
        [w->felt removeAllObjects];
        w->everything = w->busy = w->waits = false;
        w->turn++;
        [w->rest unlock];
        // Their files are closed on the queue.
        dispatch_sync(w->queue, ^{});
    }
}

// Watches folders in place of those before, each with a 0 after it, also ones that aren't there yet. Changes are gathered
// for `seconds`.
bool disk_watch_open(uint64_t handle, const uint8_t *paths, size_t length, double seconds) {
    @autoreleasepool {
        MisoFolderWatch *w = watch_of(handle);
        disk_watch_close(handle);
        NSString *all = [[NSString alloc] initWithBytes:paths length:length encoding:NSUTF8StringEncoding];
        if (!all) return false;
        NSMutableArray<NSString *> *roots = [[all componentsSeparatedByString:@"\0"] mutableCopy];
        [roots removeObject:@""];
        if (roots.count == 0) return false;
        __weak MisoFolderWatch *watch = w;
        w->ear = disk_hear(roots, seconds, HEAR_BY_FOLDER, w->how, w->queue,
                           ^(NSArray<NSString *> *all_paths, const FSEventStreamEventFlags *flags) {
            MisoFolderWatch *one = watch;
            if (one) hear(one, all_paths, flags);
        });
        if (!w->ear) return false;
        NSMutableDictionary<NSString *, MisoMind *> *minds = [NSMutableDictionary new];
        for (NSString *root in roots) minds[root] = listen_to(w, root, with_slash(root), nil);
        [w->rest lock];
        w->minds = minds;
        w->roots = roots;
        [w->rest unlock];
        return true;
    }
}

// Waits for changes. Fills `out` with the folders, each with a 0 after it, or with a single `*` when any folder can
// have changed. 0 means that the watch was stopped.
uint64_t disk_watch_wait(uint64_t handle, uint8_t *out, size_t room) {
    @autoreleasepool {
        MisoFolderWatch *w = watch_of(handle);
        [w->rest lock];
        while (!w->stopped && !w->everything && w->moved.count == 0) [w->rest wait];
        size_t used = 0;
        if (!w->stopped) {
            bool all = w->everything;
            for (NSString *path in w->moved) {
                if (all) break;
                const char *text = path.UTF8String;
                size_t length = strlen(text) + 1;
                if (used + length > room) {
                    all = true;
                    break;
                }
                memcpy(out + used, text, length);
                used += length;
            }
            if (all) {
                out[0] = '*';
                used = 1;
            }
            [w->moved removeAllObjects];
            w->everything = false;
        }
        [w->rest unlock];
        return used;
    }
}

// Ends `disk_watch_wait`, now and from now on.
void disk_watch_stop(uint64_t handle) {
    @autoreleasepool {
        MisoFolderWatch *w = watch_of(handle);
        [w->rest lock];
        w->stopped = true;
        [w->rest broadcast];
        [w->rest unlock];
    }
}
void disk_watch_free(uint64_t handle) {
    @autoreleasepool {
        disk_watch_close(handle);
        [NSNotificationCenter.defaultCenter removeObserver:watch_of(handle)->front];
        CFBridgingRelease((void *)(uintptr_t)handle);
    }
}
