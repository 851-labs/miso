// The queue that all events go through, and the folders that are watched. Each has a dispatch queue of its own: the folder
// is read there, and what other programs change comes in there.
#include "files.h"
#include "../../../../../../../pkg/disk/folder_events.h"
#include <errno.h>
#include <fcntl.h>
#include <string.h>
#include <sys/mount.h>
#include <sys/resource.h>
#include <unistd.h>

@implementation MisoEvent
+ (MisoEvent *)kind:(uint64_t)kind request_id:(uint64_t)request_id {
    MisoEvent *n = [MisoEvent new];
    n->kind = kind;
    n->request_id = request_id;
    n->items = [NSMutableData new];
    n->volume_kinds = [NSMutableData new];
    n->text = [NSMutableData new];
    return n;
}
- (void)chars:(const char *)chars { [text appendBytes:chars length:strlen(chars)]; }
@end

@implementation MisoFiles
- (void)dealloc {
    sandbox_free(sandbox);
    sandbox_free(readable);
}
- (void)post:(MisoEvent *)one {
    [condition lock];
    // Only the last count of a job is worth telling.
    if (one->kind == EVENT_COPIED && events.lastObject && events.lastObject->kind == EVENT_COPIED &&
        events.lastObject->request_id == one->request_id) [events removeLastObject];
    if (!is_stopped) [events addObject:one];
    [condition signal];
    [condition unlock];
}
- (bool)isStopped:(uint64_t)request_id {
    @synchronized(stopped) { return request_id != 0 && (is_stopped || [stopped containsObject:@(request_id)]); }
}
@end

@interface MisoWatchedFolder : NSObject {
@public
    __weak MisoFiles *files;
    uint64_t request_id;
    dispatch_queue_t queue;
    // With links followed, as the system tells of changes. The Trash has several.
    NSMutableArray<NSString *> *folders;
    DiskEventStream *event_stream;
    // Finds the folder again after it was moved. -1 for more than one.
    int own;
    // Names with changes, and whether to read everything again.
    NSMutableSet<NSString *> *changed;
    bool needs_reread, was_moved;
    // Under load the system leaves out changes without a word. So the kernel says too when names come and go, and after
    // much, or something that nobody named, the folder is read again: `recent_names` has the names since the last time.
    dispatch_source_t names;
    NSMutableSet<NSString *> *recent_names;
    bool names_changed, is_busy, is_recheck_queued;
}
@end
@implementation MisoWatchedFolder
@end
// More of them at once are read with their folder.
enum { MANY = 300 };
// With more than this in a second, some can be missing.
enum { MAX_RELIABLE_CHANGES = 8 };

static void failed(MisoFiles *f, uint64_t request_id, int why) {
    MisoEvent *n = [MisoEvent kind:EVENT_FAILED request_id:request_id];
    n->extra = (uint64_t)why;
    [f post:n];
}
static NSString *real_path(NSString *path) {
    char *real = realpath(path.UTF8String, NULL);
    if (!real) return nil;
    NSString *s = @(real);
    free(real);
    return s;
}

// Reads all paths of a watched folder, so nothing before is in doubt any more. 0, or why the first of them can't be read.
static int read_all(MisoFiles *f, MisoWatchedFolder *l, bool again) {
    __block MisoEvent *last_piece = nil;
    int first = 0;
    [l->recent_names removeAllObjects];
    l->names_changed = false;
    for (NSUInteger i = 0; i < l->folders.count; i++) {
        int why = items_read(f, l->request_id, l->folders[i].UTF8String, ^bool(MisoEvent *piece) {
            // The last one has to say so, so each waits for the next.
            if (last_piece) [f post:last_piece];
            piece->extra = again ? 2 : 0;
            last_piece = piece;
            return ![f isStopped:l->request_id];
        });
        if (i == 0) first = why;
    }
    if (first != 0 && first != ECANCELED) return first;
    if (!last_piece) last_piece = [MisoEvent kind:EVENT_LISTED request_id:l->request_id];
    last_piece->extra = again ? 3 : 1;
    [f post:last_piece];
    return 0;
}
void add_free_space(MisoEvent *into, NSString *path) {
    NSURL *url = [NSURL fileURLWithPath:path isDirectory:YES];
    NSDictionary *room = [url resourceValuesForKeys:@[
        NSURLVolumeAvailableCapacityForImportantUsageKey, NSURLVolumeAvailableCapacityKey, NSURLVolumeTotalCapacityKey
    ] error:NULL];
    uint64_t free = [room[NSURLVolumeAvailableCapacityForImportantUsageKey] unsignedLongLongValue];
    // Only the Mac's own disk knows what it could make free.
    into->facts.volume_free = free ?: [room[NSURLVolumeAvailableCapacityKey] unsignedLongLongValue];
    into->facts.volume_total = [room[NSURLVolumeTotalCapacityKey] unsignedLongLongValue];
}
static void post_free_space(MisoFiles *f, MisoWatchedFolder *l) {
    if (l->folders.count != 1) return;
    MisoEvent *n = [MisoEvent kind:EVENT_FREE_SPACE request_id:l->request_id];
    add_free_space(n, l->folders[0]);
    [f post:n];
}

static void on_folder_events(MisoWatchedFolder *l, NSArray<NSString *> *all, const FSEventStreamEventFlags *flags);
static void unwatch(MisoWatchedFolder *l) {
    if (l->event_stream) disk_events_stop(l->event_stream);
    l->event_stream = nil;
}
static void watch(MisoWatchedFolder *l) {
    unwatch(l);
    __weak MisoWatchedFolder *weak_folder = l;
    MisoFiles *f = l->files;
    if (!f) return;
    l->event_stream = disk_events_start(l->folders, 0.1, DISK_EVENTS_BY_FILE, f->watch_backend, l->queue,
                       ^(NSArray<NSString *> *all, const FSEventStreamEventFlags *flags) {
        MisoWatchedFolder *one = weak_folder;
        if (one) on_folder_events(one, all, flags);
    });
}

// The folder has another path, or it is gone.
static void update_path(MisoFiles *f, MisoWatchedFolder *l) {
    char now[PATH_MAX];
    struct stat open_one, there;
    bool found = l->own >= 0 && fcntl(l->own, F_GETPATH, now) == 0 && fstat(l->own, &open_one) == 0 &&
                 open_one.st_nlink > 0 && lstat(now, &there) == 0 && there.st_ino == open_one.st_ino &&
                 there.st_dev == open_one.st_dev;
    if (!found) {
        unwatch(l);
        failed(f, l->request_id, l->own >= 0 ? ENOENT : ENXIO);
        return;
    }
    if (!sandbox_can_read(f, l->own)) {
        unwatch(l);
        failed(f, l->request_id, EPERM);
        return;
    }
    if ([l->folders[0] isEqualToString:@(now)]) return;
    l->folders[0] = @(now);
    watch(l);
    MisoEvent *n = [MisoEvent kind:EVENT_MOVED request_id:l->request_id];
    [n chars:now];
    [f post:n];
    // Between the two watches nobody listened.
    l->needs_reread = true;
}
static void post_changes(MisoFiles *f, MisoWatchedFolder *l) {
    if (l->was_moved) {
        l->was_moved = false;
        if (l->folders.count == 1) update_path(f, l);
        if (!l->event_stream) return;
    }
    if (l->changed.count > MANY) l->is_busy = true;
    if (l->needs_reread || l->changed.count > MANY) {
        l->needs_reread = false;
        [l->changed removeAllObjects];
        int why = read_all(f, l, true);
        if (why != 0) {
            unwatch(l);
            failed(f, l->request_id, why);
        }
        return;
    }
    if (l->changed.count == 0) return;
    MisoEvent *n = [MisoEvent kind:EVENT_CHANGED request_id:l->request_id];
    for (NSString *path in l->changed) {
        MisoEvent *one = [MisoEvent kind:0 request_id:0];
        if (item_read_visible(f, one, path.UTF8String) != 0) {
            item_read(f, n, path.UTF8String, true);
            continue;
        }
        // Now it is written in other capitals. This spelling is gone, and the other one has an event too.
        uint64_t length = ((const DiskItem *)one->items.bytes)->path_bytes;
        NSString *now = [[NSString alloc] initWithBytes:one->text.bytes length:length encoding:NSUTF8StringEncoding];
        if (![now isEqualToString:path]) item_read(f, n, path.UTF8String, true);
        [n->items appendData:one->items];
        [n->text appendData:one->text];
    }
    [l->changed removeAllObjects];
    [f post:n];
}
// Looks a second later whether all that changed was told.
static void recheck_later(MisoWatchedFolder *l) {
    if (l->is_recheck_queued) return;
    l->is_recheck_queued = true;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), l->queue, ^{
        l->is_recheck_queued = false;
        MisoFiles *f = l->files;
        if (!f || !l->event_stream || [f isStopped:l->request_id]) return;
        // Once more after the last of much, as its end can be missing too.
        bool was = l->is_busy;
        l->is_busy = l->recent_names.count > MAX_RELIABLE_CHANGES || (l->names_changed && l->recent_names.count == 0);
        if (was || l->is_busy) l->needs_reread = true;
        [l->recent_names removeAllObjects];
        l->names_changed = false;
        @autoreleasepool { post_changes(f, l); }
        if (l->is_busy) recheck_later(l);
    });
}
static void watch_names(MisoWatchedFolder *l) {
    l->names = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, (uintptr_t)l->own, DISPATCH_VNODE_WRITE, l->queue);
    if (!l->names) return;
    __weak MisoWatchedFolder *weak_folder = l;
    dispatch_source_set_event_handler(l->names, ^{
        MisoWatchedFolder *one = weak_folder;
        if (!one) return;
        one->names_changed = true;
        recheck_later(one);
    });
    int own = l->own;
    dispatch_source_set_cancel_handler(l->names, ^{ close(own); });
    dispatch_resume(l->names);
}
static void on_folder_events(MisoWatchedFolder *l, NSArray<NSString *> *all, const FSEventStreamEventFlags *flags) {
    MisoFiles *f = l->files;
    if (!f || [f isStopped:l->request_id]) return;
    FSEventStreamEventFlags lost = kFSEventStreamEventFlagMustScanSubDirs | kFSEventStreamEventFlagUserDropped |
                                   kFSEventStreamEventFlagKernelDropped;
    for (size_t i = 0; i < all.count; i++) {
        if (flags[i] & kFSEventStreamEventFlagRootChanged) l->was_moved = true;
        if (flags[i] & lost) l->needs_reread = true;
        for (NSString *folder in l->folders) {
            NSString *start = [folder isEqualToString:@"/"] ? folder : [folder stringByAppendingString:@"/"];
            if (![all[i] hasPrefix:start] || all[i].length == start.length) continue;
            // Something deeper down changes the date of the folder that it is in, and that can be one of ours.
            NSArray<NSString *> *parts = [[all[i] substringFromIndex:start.length] componentsSeparatedByString:@"/"];
            if (parts.count > 2) continue;
            [l->recent_names addObject:all[i]];
            if (item_is_ours(parts[0].UTF8String)) continue;
            [l->changed addObject:[start stringByAppendingString:parts[0]]];
        }
    }
    if (l->recent_names.count > 0) recheck_later(l);
    @autoreleasepool { post_changes(f, l); }
}

// AppKit's name for "the app is in front now". A program without a window never says it.
static NSNotificationName const FRONT = @"NSApplicationDidBecomeActiveNotification";
static void reread_folders(MisoFiles *f) {
    NSArray<MisoWatchedFolder *> *watched_folders;
    @synchronized(f->watched_folders) { watched_folders = f->watched_folders.allValues; }
    for (MisoWatchedFolder *l in watched_folders) {
        dispatch_async(l->queue, ^{
            if (!l->event_stream || [f isStopped:l->request_id]) return;
            l->needs_reread = true;
            @autoreleasepool { post_changes(f, l); }
        });
    }
}
// For tests: the app comes to the front.
void files_to_front(void) {
    @autoreleasepool { [NSNotificationCenter.defaultCenter postNotificationName:FRONT object:nil]; }
}

// For tests: what the system would say about one path in a watched folder. It loses changes only under load.
void files_simulate_event(uint64_t handle, uint64_t request_id, const uint8_t *path, size_t length, uint32_t flags) {
    @autoreleasepool {
        MisoFiles *f = files_of(handle);
        NSArray<NSString *> *one = @[ text_of(path, length) ];
        MisoWatchedFolder *l;
        @synchronized(f->watched_folders) { l = f->watched_folders[@(request_id)]; }
        if (l) dispatch_async(l->queue, ^{ on_folder_events(l, one, &flags); });
    }
}

// Whose files these are. The numbers of `mac.blood`.
enum { OWNER_TRIAL, OWNER_TRIAL_NO_DELETION, OWNER_USER, OWNER_SIMULATED_USER };
// 0 without folders to stay in. `watch_backend` is one of `DISK_EVENTS_…`.
uint64_t files_new(const uint8_t *folders, size_t length, uint64_t watch_backend, uint64_t whose) {
    @autoreleasepool {
        if (whose > OWNER_SIMULATED_USER) return 0;
        NSString *named = text_of(folders, length);
        NSMutableData *sandbox = whose < OWNER_USER ? sandbox_new_for_trial(named) : sandbox_new_for_user(named, whose == OWNER_SIMULATED_USER);
        if (!sandbox) return 0;
        // Each folder on the way down is held open, and an app from the Finder starts with 256 files.
        struct rlimit most;
        if (getrlimit(RLIMIT_NOFILE, &most) == 0 && most.rlim_cur < OPEN_MAX) {
            most.rlim_cur = most.rlim_max < OPEN_MAX ? most.rlim_max : OPEN_MAX;
            setrlimit(RLIMIT_NOFILE, &most);
        }
        MisoFiles *f = [MisoFiles new];
        f->sandbox = sandbox;
        f->readable = sandbox_new_readable();
        f->forbids_deletion = whose != OWNER_TRIAL;
        f->is_user_home = whose >= OWNER_USER;
        f->watch_backend = watch_backend;
        f->condition = [NSCondition new];
        f->events = [NSMutableArray new];
        // Whoever comes back to the app sees what is there, whatever the system lost meanwhile.
        __weak MisoFiles *files = f;
        f->front = [NSNotificationCenter.defaultCenter addObserverForName:FRONT object:nil queue:nil
                                                               usingBlock:^(NSNotification *_) {
            (void)_;
            MisoFiles *one = files;
            if (one) reread_folders(one);
        }];
        f->watched_folders = [NSMutableDictionary new];
        f->stopped = [NSMutableSet new];
        f->classes = [NSMutableDictionary new];
        f->originals = [NSMutableDictionary new];
        return (uint64_t)(uintptr_t)CFBridgingRetain(f);
    }
}

// Looks at one folder, or at several in one. `paths` have a 0 after each.
void files_watch_folder(uint64_t handle, uint64_t request_id, const uint8_t *paths, size_t length) {
    @autoreleasepool {
        MisoFiles *f = files_of(handle);
        MisoWatchedFolder *l = [MisoWatchedFolder new];
        l->files = f;
        l->request_id = request_id;
        l->own = -1;
        l->queue = dispatch_queue_create("miso.files.watch", DISPATCH_QUEUE_SERIAL);
        l->folders = [NSMutableArray new];
        l->changed = [NSMutableSet new];
        l->recent_names = [NSMutableSet new];
        NSMutableArray<NSString *> *asked = [[text_of(paths, length) componentsSeparatedByString:@"\0"] mutableCopy];
        [asked removeObject:@""];
        @synchronized(f->watched_folders) { f->watched_folders[@(request_id)] = l; }
        dispatch_async(l->queue, ^{
            @autoreleasepool {
                int why = ENOENT;
                for (NSString *path in asked) {
                    int outside = sandbox_check_readable(f, path.UTF8String);
                    NSString *real = outside ? nil : real_path(path);
                    if (real) [l->folders addObject:real];
                    else if (l->folders.count == 0) why = outside ?: errno;
                }
                if (l->folders.count == 0) {
                    failed(f, request_id, why);
                    return;
                }
                // Before it is read, so that no change is missed.
                watch(l);
                if (l->folders.count == 1) {
                    l->own = open(l->folders[0].UTF8String, O_EVTONLY | O_CLOEXEC);
                    if (l->own >= 0) watch_names(l);
                    if (![l->folders[0] isEqualToString:asked[0]]) {
                        MisoEvent *n = [MisoEvent kind:EVENT_MOVED request_id:request_id];
                        [n chars:l->folders[0].UTF8String];
                        [f post:n];
                    }
                }
                why = read_all(f, l, false);
                if (why != 0) {
                    unwatch(l);
                    failed(f, request_id, why);
                    return;
                }
                post_free_space(f, l);
            }
        });
    }
}
static void end_watch(MisoWatchedFolder *l) {
    dispatch_async(l->queue, ^{
        unwatch(l);
        if (l->names) dispatch_source_cancel(l->names);
        else if (l->own >= 0) close(l->own);
        l->names = nil;
        l->own = -1;
    });
}
// Stops watching a folder, and stops anything else that has this request id.
void files_unwatch_folder(uint64_t handle, uint64_t request_id) {
    @autoreleasepool {
        MisoFiles *f = files_of(handle);
        @synchronized(f->stopped) { [f->stopped addObject:@(request_id)]; }
        MisoWatchedFolder *l;
        @synchronized(f->watched_folders) {
            l = f->watched_folders[@(request_id)];
            [f->watched_folders removeObjectForKey:@(request_id)];
        }
        if (l) end_watch(l);
    }
}
// The request id is done, so nobody has to remember that it was told to stop.
void files_forget(uint64_t handle, uint64_t request_id) {
    @autoreleasepool {
        MisoFiles *f = files_of(handle);
        @synchronized(f->stopped) { [f->stopped removeObject:@(request_id)]; }
        @synchronized(f->originals) { [f->originals removeObjectForKey:@(request_id)]; }
    }
}
bool files_is_stopped(uint64_t handle, uint64_t request_id) {
    @autoreleasepool { return [files_of(handle) isStopped:request_id]; }
}

// Waits for an event and says what it is, and how much there is to take. False when it is over.
bool files_wait(uint64_t handle, DiskEventHead *head, size_t count) {
    @autoreleasepool {
        MisoFiles *f = files_of(handle);
        if (count != 1) return false;
        [f->condition lock];
        while (!f->is_stopped && f->events.count == 0) [f->condition wait];
        bool any = !f->is_stopped;
        if (any) {
            MisoEvent *n = f->events[0];
            *head = (DiskEventHead){
                .kind = n->kind,
                .request_id = n->request_id,
                .flags = n->extra,
                .item_count = n->items.length / sizeof(DiskItem),
                .volume_kind_count = n->volume_kinds.length / sizeof(uint64_t),
                .text_bytes = n->text.length,
                .facts = n->facts,
            };
        }
        [f->condition unlock];
        return any;
    }
}
// Takes what `files_wait` told of.
bool files_take(uint64_t handle, DiskItem *items, size_t item_count, uint64_t *volume_kinds, size_t count,
                uint8_t *text, size_t length) {
    @autoreleasepool {
        MisoFiles *f = files_of(handle);
        [f->condition lock];
        MisoEvent *n = f->events.firstObject;
        bool fits = n && n->items.length / sizeof(DiskItem) == item_count &&
                    n->volume_kinds.length / sizeof(uint64_t) == count && n->text.length == length;
        if (fits) {
            if (item_count) memcpy(items, n->items.bytes, item_count * sizeof(DiskItem));
            if (count) memcpy(volume_kinds, n->volume_kinds.bytes, count * sizeof(uint64_t));
            if (length) memcpy(text, n->text.bytes, length);
            [f->events removeObjectAtIndex:0];
        }
        [f->condition unlock];
        return fits;
    }
}
// Ends `files_wait`, every watched folder and every job.
void files_stop(uint64_t handle) {
    @autoreleasepool {
        MisoFiles *f = files_of(handle);
        NSArray *watched_folders;
        @synchronized(f->watched_folders) {
            watched_folders = f->watched_folders.allValues;
            [f->watched_folders removeAllObjects];
        }
        for (MisoWatchedFolder *l in watched_folders) end_watch(l);
        if (f->front) [NSNotificationCenter.defaultCenter removeObserver:f->front];
        f->front = nil;
        if (f->volumes) dispatch_source_cancel(f->volumes);
        f->volumes = nil;
        [f->condition lock];
        f->is_stopped = true;
        [f->events removeAllObjects];
        [f->condition broadcast];
        [f->condition unlock];
    }
}
// Whoever waits for events wakes up.
void files_wake(uint64_t handle) {
    @autoreleasepool { [files_of(handle) post:[MisoEvent kind:EVENT_RESOLVED request_id:0]]; }
}
// What still runs keeps its own reference.
void files_free(uint64_t handle) {
    @autoreleasepool { CFBridgingRelease((void *)(uintptr_t)handle); }
}
