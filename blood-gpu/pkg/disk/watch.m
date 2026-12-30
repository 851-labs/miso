// Hearing about changes in folders, for `watch.blood`.
#include "folder_events.h"
#include <fcntl.h>
#include <stdint.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

// Something of which the kernel tells, and which file that was.
@interface MisoFileWatch : NSObject {
@public
    dispatch_source_t source;
    dev_t disk;
    ino_t file;
}
@end
@implementation MisoFileWatch
@end
// The folders with changes that nobody took yet. `condition` guards the other fields and is signalled when there is
// something to take.
@interface MisoFolderWatch : NSObject {
@public
    NSCondition *condition;
    NSMutableSet<NSString *> *changed_folders;
    bool everything;
    bool stopped;
    NSArray<NSString *> *roots;
    dispatch_queue_t queue;
    DiskEventStream *event_stream;
    uint64_t how;
    // Under load the system leaves out changes without a word. So after many, anything can have changed:
    // `recent_folders` has the folders of about the last second. The kernel says too what changes right in the folders
    // of `file_watches`, and `unconfirmed` has those of which the system hasn't told yet. `turn` is another one for
    // each watch that is opened.
    NSMutableSet<NSString *> *recent_folders;
    NSMutableDictionary<NSString *, NSNumber *> *unconfirmed;
    NSMutableDictionary<NSString *, MisoFileWatch *> *file_watches;
    bool is_busy, is_recheck_queued;
    uint64_t turn;
    id front;
    // One file watch after the other. Nothing else waits for this, since a volume can take its time.
    NSLock *file_watches_lock;
    bool comes_to_front;
}
@end
@implementation MisoFolderWatch
@end

// With more folders than this in a second, some can be missing. After so many seconds without a word from the system it
// has lost something, and more than this. An app from the Finder starts with 256 files, so only some are held open.
enum { MAX_RELIABLE_FOLDERS = 8, LOST_AFTER_S = 5, MAX_FILE_WATCHES = 64 };

// AppKit's name for "the app is in front now". A program without a window never says it.
static NSNotificationName const FRONT = @"NSApplicationDidBecomeActiveNotification";

// A second later, with `condition` locked by the caller.
static void recheck_later(MisoFolderWatch *w) {
    if (w->is_recheck_queued) return;
    w->is_recheck_queued = true;
    uint64_t turn = w->turn;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), w->queue, ^{
        [w->condition lock];
        if (w->turn == turn) {
            // Once more after the last of many, as their end can be missing too.
            bool was = w->is_busy;
            w->is_recheck_queued = false;
            w->is_busy = w->recent_folders.count > MAX_RELIABLE_FOLDERS;
            [w->recent_folders removeAllObjects];
            for (NSString *name in w->unconfirmed.allKeys) {
                int seconds = w->unconfirmed[name].intValue + 1;
                w->unconfirmed[name] = seconds < LOST_AFTER_S ? @(seconds) : nil;
                if (seconds == 1) [w->changed_folders addObject:name];
                if (seconds >= LOST_AFTER_S) w->everything = true;
            }
            if (was || w->is_busy) w->everything = true;
            if (w->is_busy || w->unconfirmed.count > 0) recheck_later(w);
            [w->condition signal];
        }
        [w->condition unlock];
    });
}

void disk_watch_to_front(void);
// Has the kernel tell of a file, or of the names in a folder. `name` is the folder that is told then, as the system
// writes it. Nobody holds `condition` meanwhile: a volume can take its time.
static MisoFileWatch *watch_file(MisoFolderWatch *w, NSString *path, NSString *name, MisoFileWatch *old) {
    struct stat now;
    if (w->comes_to_front) disk_watch_to_front();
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
        [one->condition lock];
        // The system told just now, perhaps of what was before this.
        if ([one->recent_folders containsObject:name]) {
            [one->changed_folders addObject:name];
            [one->condition signal];
        } else if (!one->unconfirmed[name]) {
            one->unconfirmed[name] = @0;
            recheck_later(one);
        }
        [one->condition unlock];
    });
    dispatch_source_set_cancel_handler(source, ^{ close(file); });
    dispatch_resume(source);
    MisoFileWatch *file_watch = [MisoFileWatch new];
    file_watch->source = source;
    file_watch->disk = now.st_dev;
    file_watch->file = now.st_ino;
    return file_watch;
}
static NSString *with_slash(NSString *folder) {
    return [folder hasSuffix:@"/"] ? folder : [folder stringByAppendingString:@"/"];
}

static void on_folder_events(MisoFolderWatch *w, NSArray<NSString *> *all, const FSEventStreamEventFlags *flags) {
    // The system lost some, or the folder itself was moved.
    FSEventStreamEventFlags lost = kFSEventStreamEventFlagMustScanSubDirs | kFSEventStreamEventFlagUserDropped |
                                   kFSEventStreamEventFlagKernelDropped | kFSEventStreamEventFlagRootChanged;
    [w->condition lock];
    for (size_t i = 0; i < all.count; i++) {
        if (flags[i] & lost) w->everything = true;
        else [w->changed_folders addObject:all[i]];
        [w->recent_folders addObject:all[i]];
        w->unconfirmed[all[i]] = nil;
    }
    if (w->recent_folders.count > 0) recheck_later(w);
    [w->condition signal];
    [w->condition unlock];
}

// `how` is one of `DISK_EVENTS_…`.
uint64_t disk_watch_new(uint64_t how) {
    @autoreleasepool {
        MisoFolderWatch *w = [MisoFolderWatch new];
        w->how = how;
        w->condition = [NSCondition new];
        w->changed_folders = [NSMutableSet new];
        w->recent_folders = [NSMutableSet new];
        w->unconfirmed = [NSMutableDictionary new];
        w->file_watches = [NSMutableDictionary new];
        w->file_watches_lock = [NSLock new];
        w->queue = dispatch_queue_create("miso.disk.watch", DISPATCH_QUEUE_SERIAL);
        // Whoever comes back to the app sees what is there, whatever the system lost meanwhile.
        __weak MisoFolderWatch *watch = w;
        w->front = [NSNotificationCenter.defaultCenter addObserverForName:FRONT object:nil queue:nil
                                                               usingBlock:^(NSNotification *_) {
            (void)_;
            MisoFolderWatch *one = watch;
            if (!one) return;
            [one->condition lock];
            one->everything = one->everything || one->roots.count > 0;
            [one->condition signal];
            [one->condition unlock];
        }];
        return (uint64_t)(uintptr_t)CFBridgingRetain(w);
    }
}
static MisoFolderWatch *watch_of(uint64_t handle) { return (__bridge MisoFolderWatch *)(void *)(uintptr_t)handle; }

// For tests: what the system would say about these paths, each with a 0 after it. It loses changes only under load.
void disk_watch_simulate_events(uint64_t handle, const uint8_t *paths, size_t length, uint32_t flags) {
    @autoreleasepool {
        NSString *all = [[NSString alloc] initWithBytes:paths length:length encoding:NSUTF8StringEncoding];
        NSMutableArray<NSString *> *each = [[all componentsSeparatedByString:@"\0"] mutableCopy];
        [each removeObject:@""];
        NSMutableData *same = [NSMutableData new];
        for (NSUInteger i = 0; i < each.count; i++) [same appendBytes:&flags length:sizeof flags];
        on_folder_events(watch_of(handle), each, same.bytes);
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
            if (path.length && wanted.count < MAX_FILE_WATCHES) [wanted addObject:path];
        [w->file_watches_lock lock];
        [w->condition lock];
        uint64_t turn = w->turn;
        NSArray<NSString *> *roots = w->roots;
        NSDictionary<NSString *, MisoFileWatch *> *before = [w->file_watches copy];
        [w->condition unlock];
        // Nobody listens any more.
        if (roots.count == 0) {
            [w->file_watches_lock unlock];
            return;
        }
        NSMutableDictionary<NSString *, MisoFileWatch *> *now = [NSMutableDictionary new];
        for (NSString *root in roots) now[root] = before[root];
        for (NSString *path in wanted) {
            struct stat it;
            if (stat(path.fileSystemRepresentation, &it) != 0) continue;
            NSString *folder = S_ISDIR(it.st_mode) ? path : path.stringByDeletingLastPathComponent;
            now[path] = watch_file(w, path, with_slash(folder), before[path]);
        }
        [w->condition lock];
        // Closed or opened anew meanwhile: then these are nobody's.
        bool ours = w->turn == turn;
        NSDictionary<NSString *, MisoFileWatch *> *gone = ours ? before : now, *kept = ours ? now : before;
        if (ours) w->file_watches = now;
        [w->condition unlock];
        for (NSString *path in gone)
            if (gone[path] != kept[path]) dispatch_source_cancel(gone[path]->source);
        [w->file_watches_lock unlock];
    }
}

// For tests: the app comes to the front.
void disk_watch_to_front(void) {
    @autoreleasepool { [NSNotificationCenter.defaultCenter postNotificationName:FRONT object:nil]; }
}
// For tests: how many files and folders it holds open.
uint64_t disk_watch_file_count(uint64_t handle) {
    @autoreleasepool {
        MisoFolderWatch *w = watch_of(handle);
        [w->condition lock];
        uint64_t count = w->file_watches.count;
        [w->condition unlock];
        return count;
    }
}
// For tests: from now on the app comes to the front whenever the disk is asked about a path.
void disk_watch_set_front_on_stat(uint64_t handle) { watch_of(handle)->comes_to_front = true; }

// Ends the watching of a folder, and forgets what nobody took.
void disk_watch_close(uint64_t handle) {
    @autoreleasepool {
        MisoFolderWatch *w = watch_of(handle);
        if (w->event_stream) {
            disk_events_stop(w->event_stream);
            w->event_stream = nil;
            // A call that has begun is over after this.
            dispatch_sync(w->queue, ^{});
        }
        [w->condition lock];
        for (NSString *path in w->file_watches) dispatch_source_cancel(w->file_watches[path]->source);
        [w->file_watches removeAllObjects];
        w->roots = nil;
        [w->changed_folders removeAllObjects];
        [w->recent_folders removeAllObjects];
        [w->unconfirmed removeAllObjects];
        w->everything = w->is_busy = w->is_recheck_queued = false;
        w->turn++;
        [w->condition unlock];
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
        w->event_stream = disk_events_start(roots, seconds, DISK_EVENTS_BY_FOLDER, w->how, w->queue,
                           ^(NSArray<NSString *> *all_paths, const FSEventStreamEventFlags *flags) {
            MisoFolderWatch *one = watch;
            if (one) on_folder_events(one, all_paths, flags);
        });
        if (!w->event_stream) return false;
        NSMutableDictionary<NSString *, MisoFileWatch *> *file_watches = [NSMutableDictionary new];
        for (NSString *root in roots) file_watches[root] = watch_file(w, root, with_slash(root), nil);
        [w->condition lock];
        w->file_watches = file_watches;
        w->roots = roots;
        [w->condition unlock];
        return true;
    }
}

// Waits for changes. Fills `out` with the folders, each with a 0 after it, or with a single `*` when any folder can
// have changed. 0 means that the watch was stopped.
uint64_t disk_watch_wait(uint64_t handle, uint8_t *out, size_t room) {
    @autoreleasepool {
        MisoFolderWatch *w = watch_of(handle);
        [w->condition lock];
        while (!w->stopped && !w->everything && w->changed_folders.count == 0) [w->condition wait];
        size_t used = 0;
        if (!w->stopped) {
            bool all = w->everything;
            for (NSString *path in w->changed_folders) {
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
            [w->changed_folders removeAllObjects];
            w->everything = false;
        }
        [w->condition unlock];
        return used;
    }
}

// Ends `disk_watch_wait`, now and from now on.
void disk_watch_stop(uint64_t handle) {
    @autoreleasepool {
        MisoFolderWatch *w = watch_of(handle);
        [w->condition lock];
        w->stopped = true;
        [w->condition broadcast];
        [w->condition unlock];
    }
}
void disk_watch_free(uint64_t handle) {
    @autoreleasepool {
        disk_watch_close(handle);
        [NSNotificationCenter.defaultCenter removeObserver:watch_of(handle)->front];
        CFBridgingRelease((void *)(uintptr_t)handle);
    }
}
