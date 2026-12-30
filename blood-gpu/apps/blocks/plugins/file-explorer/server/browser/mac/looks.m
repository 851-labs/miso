// The mailbox that all news comes through, and the folders that are looked at. Each look has a queue of its own: it
// reads the folder there, and hears there what other programs change.
#include "files.h"
#include "../../../../../../../pkg/disk/hear.h"
#include <errno.h>
#include <fcntl.h>
#include <string.h>
#include <sys/mount.h>
#include <sys/resource.h>
#include <unistd.h>

@implementation MisoNews
+ (MisoNews *)kind:(uint64_t)kind ticket:(uint64_t)ticket {
    MisoNews *n = [MisoNews new];
    n->kind = kind;
    n->ticket = ticket;
    n->numbers = [NSMutableData new];
    n->text = [NSMutableData new];
    return n;
}
- (void)number:(uint64_t)n { [numbers appendBytes:&n length:sizeof n]; }
- (void)chars:(const char *)chars { [text appendBytes:chars length:strlen(chars)]; }
@end

@implementation MisoFiles
- (void)dealloc {
    fence_free(sandbox);
    fence_free(shown);
}
- (void)post:(MisoNews *)one {
    [rest lock];
    // Only the last count of a job is worth telling.
    if (one->kind == NEWS_COPIED && news.lastObject && news.lastObject->kind == NEWS_COPIED &&
        news.lastObject->ticket == one->ticket) [news removeLastObject];
    if (!over) [news addObject:one];
    [rest signal];
    [rest unlock];
}
- (bool)isStopped:(uint64_t)ticket {
    @synchronized(stopped) { return ticket != 0 && (over || [stopped containsObject:@(ticket)]); }
}
@end

@interface MisoLook : NSObject {
@public
    __weak MisoFiles *files;
    uint64_t ticket;
    dispatch_queue_t queue;
    // With links followed, as the system tells of changes. The Trash has several.
    NSMutableArray<NSString *> *folders;
    DiskEar *ear;
    // Finds the folder again after it was moved. -1 for more than one.
    int own;
    // Names with changes, and whether to read everything again.
    NSMutableSet<NSString *> *changed;
    bool lost, moved;
    // Under load the system leaves out changes without a word. So the kernel says too when names come and go, and after
    // much, or something that nobody named, the folder is read again: `heard` has the names since the last time.
    dispatch_source_t names;
    NSMutableSet<NSString *> *heard;
    bool felt, busy, waits;
}
@end
@implementation MisoLook
@end
// More of them at once are read with their folder.
enum { MANY = 300 };
// With more than this in a second, some can be missing.
enum { FEW = 8 };

static void failed(MisoFiles *f, uint64_t ticket, int why) {
    MisoNews *n = [MisoNews kind:NEWS_FAILED ticket:ticket];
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

// Reads all folders of a look, so nothing before is in doubt any more. 0, or why the first of them can't be read.
static int read_all(MisoFiles *f, MisoLook *l, bool again) {
    __block MisoNews *held = nil;
    int first = 0;
    [l->heard removeAllObjects];
    l->felt = false;
    for (NSUInteger i = 0; i < l->folders.count; i++) {
        int why = items_read(f, l->ticket, l->folders[i].UTF8String, ^bool(MisoNews *piece) {
            // The last one has to say so, so each waits for the next.
            if (held) [f post:held];
            piece->extra = again ? 2 : 0;
            held = piece;
            return ![f isStopped:l->ticket];
        });
        if (i == 0) first = why;
    }
    if (first != 0 && first != ECANCELED) return first;
    if (!held) held = [MisoNews kind:NEWS_LISTED ticket:l->ticket];
    held->extra = again ? 3 : 1;
    [f post:held];
    return 0;
}
void add_room(MisoNews *into, NSString *path) {
    NSURL *url = [NSURL fileURLWithPath:path isDirectory:YES];
    NSDictionary *room = [url resourceValuesForKeys:@[
        NSURLVolumeAvailableCapacityForImportantUsageKey, NSURLVolumeAvailableCapacityKey, NSURLVolumeTotalCapacityKey
    ] error:NULL];
    uint64_t free = [room[NSURLVolumeAvailableCapacityForImportantUsageKey] unsignedLongLongValue];
    // Only the Mac's own disk knows what it could make free.
    [into number:free ?: [room[NSURLVolumeAvailableCapacityKey] unsignedLongLongValue]];
    [into number:[room[NSURLVolumeTotalCapacityKey] unsignedLongLongValue]];
}
static void tell_room(MisoFiles *f, MisoLook *l) {
    if (l->folders.count != 1) return;
    MisoNews *n = [MisoNews kind:NEWS_FREE_SPACE ticket:l->ticket];
    add_room(n, l->folders[0]);
    [f post:n];
}

static void hear(MisoLook *l, NSArray<NSString *> *all, const FSEventStreamEventFlags *flags);
static void unwatch(MisoLook *l) {
    if (l->ear) disk_hear_end(l->ear);
    l->ear = nil;
}
static void watch(MisoLook *l) {
    unwatch(l);
    __weak MisoLook *look = l;
    MisoFiles *f = l->files;
    if (!f) return;
    l->ear = disk_hear(l->folders, 0.1, HEAR_BY_FILE, f->hearing, l->queue,
                       ^(NSArray<NSString *> *all, const FSEventStreamEventFlags *flags) {
        MisoLook *one = look;
        if (one) hear(one, all, flags);
    });
}

// The folder has another path, or it is gone.
static void follow(MisoFiles *f, MisoLook *l) {
    char now[PATH_MAX];
    struct stat open_one, there;
    bool found = l->own >= 0 && fcntl(l->own, F_GETPATH, now) == 0 && fstat(l->own, &open_one) == 0 &&
                 open_one.st_nlink > 0 && lstat(now, &there) == 0 && there.st_ino == open_one.st_ino &&
                 there.st_dev == open_one.st_dev;
    if (!found) {
        unwatch(l);
        failed(f, l->ticket, l->own >= 0 ? ENOENT : ENXIO);
        return;
    }
    if (!fence_shows(f, l->own)) {
        unwatch(l);
        failed(f, l->ticket, EPERM);
        return;
    }
    if ([l->folders[0] isEqualToString:@(now)]) return;
    l->folders[0] = @(now);
    watch(l);
    MisoNews *n = [MisoNews kind:NEWS_MOVED ticket:l->ticket];
    [n chars:now];
    [f post:n];
    // Between the two watches nobody listened.
    l->lost = true;
}
static void tell_changes(MisoFiles *f, MisoLook *l) {
    if (l->moved) {
        l->moved = false;
        if (l->folders.count == 1) follow(f, l);
        if (!l->ear) return;
    }
    if (l->changed.count > MANY) l->busy = true;
    if (l->lost || l->changed.count > MANY) {
        l->lost = false;
        [l->changed removeAllObjects];
        int why = read_all(f, l, true);
        if (why != 0) {
            unwatch(l);
            failed(f, l->ticket, why);
        }
        return;
    }
    if (l->changed.count == 0) return;
    MisoNews *n = [MisoNews kind:NEWS_CHANGED ticket:l->ticket];
    for (NSString *path in l->changed) {
        MisoNews *one = [MisoNews kind:0 ticket:0];
        if (item_see(f, one, path.UTF8String) != 0) {
            item_read(f, n, path.UTF8String, true);
            continue;
        }
        // Now it is written in other capitals. This spelling is gone, and the other one has an event too.
        uint64_t length = ((const uint64_t *)one->numbers.bytes)[11];
        NSString *now = [[NSString alloc] initWithBytes:one->text.bytes length:length encoding:NSUTF8StringEncoding];
        if (![now isEqualToString:path]) item_read(f, n, path.UTF8String, true);
        [n->numbers appendData:one->numbers];
        [n->text appendData:one->text];
    }
    [l->changed removeAllObjects];
    [f post:n];
}
// Looks a second later whether all that changed was told.
static void doubt(MisoLook *l) {
    if (l->waits) return;
    l->waits = true;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), l->queue, ^{
        l->waits = false;
        MisoFiles *f = l->files;
        if (!f || !l->ear || [f isStopped:l->ticket]) return;
        // Once more after the last of much, as its end can be missing too.
        bool was = l->busy;
        l->busy = l->heard.count > FEW || (l->felt && l->heard.count == 0);
        if (was || l->busy) l->lost = true;
        [l->heard removeAllObjects];
        l->felt = false;
        @autoreleasepool { tell_changes(f, l); }
        if (l->busy) doubt(l);
    });
}
static void feel(MisoLook *l) {
    l->names = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, (uintptr_t)l->own, DISPATCH_VNODE_WRITE, l->queue);
    if (!l->names) return;
    __weak MisoLook *look = l;
    dispatch_source_set_event_handler(l->names, ^{
        MisoLook *one = look;
        if (!one) return;
        one->felt = true;
        doubt(one);
    });
    int own = l->own;
    dispatch_source_set_cancel_handler(l->names, ^{ close(own); });
    dispatch_resume(l->names);
}
static void hear(MisoLook *l, NSArray<NSString *> *all, const FSEventStreamEventFlags *flags) {
    MisoFiles *f = l->files;
    if (!f || [f isStopped:l->ticket]) return;
    FSEventStreamEventFlags lost = kFSEventStreamEventFlagMustScanSubDirs | kFSEventStreamEventFlagUserDropped |
                                   kFSEventStreamEventFlagKernelDropped;
    for (size_t i = 0; i < all.count; i++) {
        if (flags[i] & kFSEventStreamEventFlagRootChanged) l->moved = true;
        if (flags[i] & lost) l->lost = true;
        for (NSString *folder in l->folders) {
            NSString *start = [folder isEqualToString:@"/"] ? folder : [folder stringByAppendingString:@"/"];
            if (![all[i] hasPrefix:start] || all[i].length == start.length) continue;
            // Something deeper down changes the date of the folder that it is in, and that can be one of ours.
            NSArray<NSString *> *parts = [[all[i] substringFromIndex:start.length] componentsSeparatedByString:@"/"];
            if (parts.count > 2) continue;
            [l->heard addObject:all[i]];
            if (item_is_ours(parts[0].UTF8String)) continue;
            [l->changed addObject:[start stringByAppendingString:parts[0]]];
        }
    }
    if (l->heard.count > 0) doubt(l);
    @autoreleasepool { tell_changes(f, l); }
}

// AppKit's name for "the app is in front now". A program without a window never says it.
static NSNotificationName const FRONT = @"NSApplicationDidBecomeActiveNotification";
static void read_looks(MisoFiles *f) {
    NSArray<MisoLook *> *looks;
    @synchronized(f->looks) { looks = f->looks.allValues; }
    for (MisoLook *l in looks) {
        dispatch_async(l->queue, ^{
            if (!l->ear || [f isStopped:l->ticket]) return;
            l->lost = true;
            @autoreleasepool { tell_changes(f, l); }
        });
    }
}
// For tests: the app comes to the front.
void files_to_front(void) {
    @autoreleasepool { [NSNotificationCenter.defaultCenter postNotificationName:FRONT object:nil]; }
}

// For tests: what the system would say about one path in a look's folder. It loses changes only under load.
void files_told(uint64_t handle, uint64_t ticket, const uint8_t *path, size_t length, uint32_t flags) {
    @autoreleasepool {
        MisoFiles *f = files_of(handle);
        NSArray<NSString *> *one = @[ text_of(path, length) ];
        MisoLook *l;
        @synchronized(f->looks) { l = f->looks[@(ticket)]; }
        if (l) dispatch_async(l->queue, ^{ hear(l, one, &flags); });
    }
}

// Whose files these are. The numbers of `mac.blood`.
enum { OWNER_TRIAL, OWNER_TRIAL_NO_DELETION, OWNER_USER, OWNER_SIMULATED_USER };
// 0 without folders to stay in. `hearing` is one of `HEAR_…`.
uint64_t files_new(const uint8_t *folders, size_t length, uint64_t hearing, uint64_t whose) {
    @autoreleasepool {
        if (whose > OWNER_SIMULATED_USER) return 0;
        NSString *named = text_of(folders, length);
        NSMutableData *sandbox = whose < OWNER_USER ? fence_make(named) : fence_make_own(named, whose == OWNER_SIMULATED_USER);
        if (!sandbox) return 0;
        // Each folder on the way down is held open, and an app from the Finder starts with 256 files.
        struct rlimit most;
        if (getrlimit(RLIMIT_NOFILE, &most) == 0 && most.rlim_cur < OPEN_MAX) {
            most.rlim_cur = most.rlim_max < OPEN_MAX ? most.rlim_max : OPEN_MAX;
            setrlimit(RLIMIT_NOFILE, &most);
        }
        MisoFiles *f = [MisoFiles new];
        f->sandbox = sandbox;
        f->shown = fence_make_shown();
        f->keeps = whose != OWNER_TRIAL;
        f->whole = whose >= OWNER_USER;
        f->hearing = hearing;
        f->rest = [NSCondition new];
        f->news = [NSMutableArray new];
        // Whoever comes back to the app sees what is there, whatever the system lost meanwhile.
        __weak MisoFiles *files = f;
        f->front = [NSNotificationCenter.defaultCenter addObserverForName:FRONT object:nil queue:nil
                                                               usingBlock:^(NSNotification *_) {
            (void)_;
            MisoFiles *one = files;
            if (one) read_looks(one);
        }];
        f->looks = [NSMutableDictionary new];
        f->stopped = [NSMutableSet new];
        f->classes = [NSMutableDictionary new];
        f->originals = [NSMutableDictionary new];
        return (uint64_t)(uintptr_t)CFBridgingRetain(f);
    }
}

// Looks at one folder, or at several in one. `paths` have a 0 after each.
void files_look(uint64_t handle, uint64_t ticket, const uint8_t *paths, size_t length) {
    @autoreleasepool {
        MisoFiles *f = files_of(handle);
        MisoLook *l = [MisoLook new];
        l->files = f;
        l->ticket = ticket;
        l->own = -1;
        l->queue = dispatch_queue_create("miso.files.look", DISPATCH_QUEUE_SERIAL);
        l->folders = [NSMutableArray new];
        l->changed = [NSMutableSet new];
        l->heard = [NSMutableSet new];
        NSMutableArray<NSString *> *asked = [[text_of(paths, length) componentsSeparatedByString:@"\0"] mutableCopy];
        [asked removeObject:@""];
        @synchronized(f->looks) { f->looks[@(ticket)] = l; }
        dispatch_async(l->queue, ^{
            @autoreleasepool {
                int why = ENOENT;
                for (NSString *path in asked) {
                    int outside = fence_shows_through(f, path.UTF8String);
                    NSString *real = outside ? nil : real_path(path);
                    if (real) [l->folders addObject:real];
                    else if (l->folders.count == 0) why = outside ?: errno;
                }
                if (l->folders.count == 0) {
                    failed(f, ticket, why);
                    return;
                }
                // Before it is read, so that no change is missed.
                watch(l);
                if (l->folders.count == 1) {
                    l->own = open(l->folders[0].UTF8String, O_EVTONLY | O_CLOEXEC);
                    if (l->own >= 0) feel(l);
                    if (![l->folders[0] isEqualToString:asked[0]]) {
                        MisoNews *n = [MisoNews kind:NEWS_MOVED ticket:ticket];
                        [n chars:l->folders[0].UTF8String];
                        [f post:n];
                    }
                }
                why = read_all(f, l, false);
                if (why != 0) {
                    unwatch(l);
                    failed(f, ticket, why);
                    return;
                }
                tell_room(f, l);
            }
        });
    }
}
static void end_look(MisoLook *l) {
    dispatch_async(l->queue, ^{
        unwatch(l);
        if (l->names) dispatch_source_cancel(l->names);
        else if (l->own >= 0) close(l->own);
        l->names = nil;
        l->own = -1;
    });
}
// Ends a look, and stops anything else that has this ticket.
void files_leave(uint64_t handle, uint64_t ticket) {
    @autoreleasepool {
        MisoFiles *f = files_of(handle);
        @synchronized(f->stopped) { [f->stopped addObject:@(ticket)]; }
        MisoLook *l;
        @synchronized(f->looks) {
            l = f->looks[@(ticket)];
            [f->looks removeObjectForKey:@(ticket)];
        }
        if (l) end_look(l);
    }
}
// The ticket is done, so nobody has to remember that it was told to stop.
void files_forget(uint64_t handle, uint64_t ticket) {
    @autoreleasepool {
        MisoFiles *f = files_of(handle);
        @synchronized(f->stopped) { [f->stopped removeObject:@(ticket)]; }
        @synchronized(f->originals) { [f->originals removeObjectForKey:@(ticket)]; }
    }
}
bool files_is_stopped(uint64_t handle, uint64_t ticket) {
    @autoreleasepool { return [files_of(handle) isStopped:ticket]; }
}

// Waits for news and says what it is: kind, ticket, `extra`, how many numbers and how many bytes of text. False when it
// is over.
bool files_wait(uint64_t handle, uint64_t *head, size_t count) {
    @autoreleasepool {
        MisoFiles *f = files_of(handle);
        if (count != 5) return false;
        [f->rest lock];
        while (!f->over && f->news.count == 0) [f->rest wait];
        bool any = !f->over;
        if (any) {
            MisoNews *n = f->news[0];
            head[0] = n->kind;
            head[1] = n->ticket;
            head[2] = n->extra;
            head[3] = n->numbers.length / 8;
            head[4] = n->text.length;
        }
        [f->rest unlock];
        return any;
    }
}
// Takes what `files_wait` told of.
bool files_take(uint64_t handle, uint64_t *numbers, size_t count, uint8_t *text, size_t length) {
    @autoreleasepool {
        MisoFiles *f = files_of(handle);
        [f->rest lock];
        MisoNews *n = f->news.firstObject;
        bool fits = n && n->numbers.length / 8 == count && n->text.length == length;
        if (fits) {
            if (count) memcpy(numbers, n->numbers.bytes, count * 8);
            if (length) memcpy(text, n->text.bytes, length);
            [f->news removeObjectAtIndex:0];
        }
        [f->rest unlock];
        return fits;
    }
}
// Ends `files_wait`, every look and every job.
void files_stop(uint64_t handle) {
    @autoreleasepool {
        MisoFiles *f = files_of(handle);
        NSArray *looks;
        @synchronized(f->looks) {
            looks = f->looks.allValues;
            [f->looks removeAllObjects];
        }
        for (MisoLook *l in looks) end_look(l);
        if (f->front) [NSNotificationCenter.defaultCenter removeObserver:f->front];
        f->front = nil;
        if (f->volumes) dispatch_source_cancel(f->volumes);
        f->volumes = nil;
        [f->rest lock];
        f->over = true;
        [f->news removeAllObjects];
        [f->rest broadcast];
        [f->rest unlock];
    }
}
// Whoever waits for news wakes up.
void files_nudge(uint64_t handle) {
    @autoreleasepool { [files_of(handle) post:[MisoNews kind:NEWS_RESOLVED ticket:0]]; }
}
// What still runs has its own hold on it.
void files_free(uint64_t handle) {
    @autoreleasepool { CFBridgingRelease((void *)(uintptr_t)handle); }
}
