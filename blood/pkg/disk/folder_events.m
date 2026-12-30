// Hearing of changes from the system, or for tests by looking.
#include "folder_events.h"
#include <dirent.h>
#include <fcntl.h>
#include <stdatomic.h>
#include <sys/stat.h>

typedef NSMutableDictionary<NSString *, NSValue *> FileStats;
@interface DiskEventStream : NSObject {
@public
    FSEventStreamRef stream;
    NSArray<NSString *> *folders;
    DiskEventDetail detail;
    dispatch_queue_t queue;
    DiskEventHandler handler;
    FileStats *last_stats;
    _Atomic bool is_stopped;
}
@end
@implementation DiskEventStream
@end

static void on_events(ConstFSEventStreamRef stream, void *info, size_t count, void *paths,
                      const FSEventStreamEventFlags flags[], const FSEventStreamEventId ids[]) {
    (void)stream;
    (void)count;
    (void)ids;
    DiskEventStream *events = (__bridge DiskEventStream *)info;
    if (!events->is_stopped) events->handler((__bridge NSArray *)paths, flags);
}
static bool start_system_stream(DiskEventStream *events, double seconds) {
    FSEventStreamContext context = {.info = (__bridge void *)events, .retain = CFRetain, .release = CFRelease};
    FSEventStreamCreateFlags how = kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagWatchRoot |
                                   kFSEventStreamCreateFlagNoDefer;
    if (events->detail == DISK_EVENTS_BY_FILE) how |= kFSEventStreamCreateFlagFileEvents;
    // Since now, never since an event: for that the system reads its log of the whole disk, for each stream, and so many
    // streams kept it busy for hours. The first change is told at once: of what waits, a busy system leaves out more.
    events->stream = FSEventStreamCreate(NULL, on_events, &context, (__bridge CFArrayRef)events->folders,
                                      kFSEventStreamEventIdSinceNow, seconds, how);
    if (!events->stream) return false;
    FSEventStreamSetDispatchQueue(events->stream, events->queue);
    if (!FSEventStreamStart(events->stream)) {
        disk_events_stop(events);
        return false;
    }
    // "Now" is when a busy system gets to it. So everything until then is in doubt.
    __weak DiskEventStream *weak = events;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), events->queue, ^{
        DiskEventStream *one = weak;
        if (!one || one->is_stopped) return;
        FSEventStreamEventFlags lost = kFSEventStreamEventFlagMustScanSubDirs;
        @autoreleasepool { one->handler(@[ one->folders[0] ], &lost); }
    });
    return true;
}

static void add_file_stats(FileStats *all, NSString *path, int deeper) {
    struct stat it;
    if (lstat(path.fileSystemRepresentation, &it) != 0) return;
    all[path] = [NSValue valueWithBytes:&it objCType:@encode(struct stat)];
    if (!S_ISDIR(it.st_mode) || deeper == 0) return;
    DIR *dir = opendir(path.fileSystemRepresentation);
    if (!dir) return;
    for (struct dirent *e; (e = readdir(dir));) {
        if (strcmp(e->d_name, ".") == 0 || strcmp(e->d_name, "..") == 0) continue;
        NSString *name = [NSString stringWithUTF8String:e->d_name];
        if (name) add_file_stats(all, [path stringByAppendingPathComponent:name], deeper - 1);
    }
    closedir(dir);
}
static FileStats *read_file_stats(DiskEventStream *events) {
    FileStats *all = [FileStats new];
    // By file, nobody asks for more than what is in the folders right in these.
    for (NSString *folder in events->folders) add_file_stats(all, folder, events->detail == DISK_EVENTS_BY_FILE ? 2 : INT_MAX);
    return all;
}
static bool same_time(struct timespec a, struct timespec b) { return a.tv_sec == b.tv_sec && a.tv_nsec == b.tv_nsec; }
static bool is_same_file(NSValue *old, NSValue *new) {
    if (!old || !new) return old == new;
    struct stat a, b;
    [old getValue:&a size:sizeof a];
    [new getValue:&b size:sizeof b];
    return a.st_ino == b.st_ino && a.st_dev == b.st_dev;
}
static bool is_same(NSValue *old, NSValue *new) {
    if (!old || !new || !is_same_file(old, new)) return old == new;
    struct stat a, b;
    [old getValue:&a size:sizeof a];
    [new getValue:&b size:sizeof b];
    if (same_time(a.st_ctimespec, b.st_ctimespec)) return a.st_size == b.st_size;
    // Names that came or went in a folder are told of by themselves.
    return S_ISDIR(a.st_mode) && a.st_mode == b.st_mode && !same_time(a.st_mtimespec, b.st_mtimespec);
}
static void poll_later(DiskEventStream *events) {
    __weak DiskEventStream *weak = events;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 50 * NSEC_PER_MSEC), events->queue, ^{
        DiskEventStream *one = weak;
        if (!one || one->is_stopped) return;
        @autoreleasepool {
            FileStats *now = read_file_stats(one);
            NSMutableOrderedSet<NSString *> *paths = [NSMutableOrderedSet new];
            NSMutableSet<NSString *> *names = [NSMutableSet setWithArray:now.allKeys];
            [names addObjectsFromArray:one->last_stats.allKeys];
            for (NSString *folder in one->folders) {
                [names removeObject:folder];
                if (!is_same_file(one->last_stats[folder], now[folder])) [paths addObject:folder];
            }
            NSUInteger roots = paths.count;
            for (NSString *name in names) {
                if (is_same(one->last_stats[name], now[name])) continue;
                bool by_file = one->detail == DISK_EVENTS_BY_FILE;
                [paths addObject:by_file ? name : [name.stringByDeletingLastPathComponent stringByAppendingString:@"/"]];
            }
            one->last_stats = now;
            NSMutableData *flags = [NSMutableData dataWithLength:paths.count * sizeof(FSEventStreamEventFlags)];
            FSEventStreamEventFlags *each = flags.mutableBytes;
            for (NSUInteger i = 0; i < roots; i++) each[i] = kFSEventStreamEventFlagRootChanged;
            if (paths.count > 0) one->handler(paths.array, each);
        }
        poll_later(one);
    });
}

DiskEventStream *disk_events_start(NSArray<NSString *> *folders, double seconds, DiskEventDetail detail, uint64_t how,
                   dispatch_queue_t queue, DiskEventHandler handler) {
    DiskEventStream *events = [DiskEventStream new];
    events->folders = [folders copy];
    events->detail = detail;
    events->queue = queue;
    events->handler = handler;
    if (how == DISK_EVENTS_SYSTEM && !start_system_stream(events, seconds)) return nil;
    if (how == DISK_EVENTS_POLLING) {
        events->last_stats = read_file_stats(events);
        poll_later(events);
    }
    return events;
}
void disk_events_stop(DiskEventStream *events) {
    events->is_stopped = true;
    if (!events->stream) return;
    FSEventStreamStop(events->stream);
    FSEventStreamInvalidate(events->stream);
    FSEventStreamRelease(events->stream);
    events->stream = NULL;
}
