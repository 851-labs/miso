// Hearing of changes from the system, or for tests by looking.
#include "hear.h"
#include <dirent.h>
#include <fcntl.h>
#include <stdatomic.h>
#include <sys/stat.h>

typedef NSMutableDictionary<NSString *, NSValue *> Sight;
@interface DiskEar : NSObject {
@public
    FSEventStreamRef stream;
    NSArray<NSString *> *folders;
    DiskDetail detail;
    dispatch_queue_t queue;
    DiskHeard heard;
    Sight *seen;
    _Atomic bool over;
}
@end
@implementation DiskEar
@end

static void on_events(ConstFSEventStreamRef stream, void *info, size_t count, void *paths,
                      const FSEventStreamEventFlags flags[], const FSEventStreamEventId ids[]) {
    (void)stream;
    (void)count;
    (void)ids;
    DiskEar *ear = (__bridge DiskEar *)info;
    if (!ear->over) ear->heard((__bridge NSArray *)paths, flags);
}
static bool hear_system(DiskEar *ear, double seconds) {
    FSEventStreamContext context = {.info = (__bridge void *)ear, .retain = CFRetain, .release = CFRelease};
    FSEventStreamCreateFlags how = kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagWatchRoot |
                                   kFSEventStreamCreateFlagNoDefer;
    if (ear->detail == HEAR_BY_FILE) how |= kFSEventStreamCreateFlagFileEvents;
    // Since now, never since an event: for that the system reads its log of the whole disk, for each stream, and so many
    // streams kept it busy for hours. The first change is told at once: of what waits, a busy system leaves out more.
    ear->stream = FSEventStreamCreate(NULL, on_events, &context, (__bridge CFArrayRef)ear->folders,
                                      kFSEventStreamEventIdSinceNow, seconds, how);
    if (!ear->stream) return false;
    FSEventStreamSetDispatchQueue(ear->stream, ear->queue);
    if (!FSEventStreamStart(ear->stream)) {
        disk_hear_end(ear);
        return false;
    }
    // "Now" is when a busy system gets to it. So everything until then is in doubt.
    __weak DiskEar *weak = ear;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), ear->queue, ^{
        DiskEar *one = weak;
        if (!one || one->over) return;
        FSEventStreamEventFlags lost = kFSEventStreamEventFlagMustScanSubDirs;
        @autoreleasepool { one->heard(@[ one->folders[0] ], &lost); }
    });
    return true;
}

static void see(Sight *all, NSString *path, int deeper) {
    struct stat it;
    if (lstat(path.fileSystemRepresentation, &it) != 0) return;
    all[path] = [NSValue valueWithBytes:&it objCType:@encode(struct stat)];
    if (!S_ISDIR(it.st_mode) || deeper == 0) return;
    DIR *dir = opendir(path.fileSystemRepresentation);
    if (!dir) return;
    for (struct dirent *e; (e = readdir(dir));) {
        if (strcmp(e->d_name, ".") == 0 || strcmp(e->d_name, "..") == 0) continue;
        NSString *name = [NSString stringWithUTF8String:e->d_name];
        if (name) see(all, [path stringByAppendingPathComponent:name], deeper - 1);
    }
    closedir(dir);
}
static Sight *look(DiskEar *ear) {
    Sight *all = [Sight new];
    // By file, nobody asks for more than what is in the folders right in these.
    for (NSString *folder in ear->folders) see(all, folder, ear->detail == HEAR_BY_FILE ? 2 : INT_MAX);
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
static void look_again(DiskEar *ear) {
    __weak DiskEar *weak = ear;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 50 * NSEC_PER_MSEC), ear->queue, ^{
        DiskEar *one = weak;
        if (!one || one->over) return;
        @autoreleasepool {
            Sight *now = look(one);
            NSMutableOrderedSet<NSString *> *paths = [NSMutableOrderedSet new];
            NSMutableSet<NSString *> *names = [NSMutableSet setWithArray:now.allKeys];
            [names addObjectsFromArray:one->seen.allKeys];
            for (NSString *folder in one->folders) {
                [names removeObject:folder];
                if (!is_same_file(one->seen[folder], now[folder])) [paths addObject:folder];
            }
            NSUInteger roots = paths.count;
            for (NSString *name in names) {
                if (is_same(one->seen[name], now[name])) continue;
                bool by_file = one->detail == HEAR_BY_FILE;
                [paths addObject:by_file ? name : [name.stringByDeletingLastPathComponent stringByAppendingString:@"/"]];
            }
            one->seen = now;
            NSMutableData *flags = [NSMutableData dataWithLength:paths.count * sizeof(FSEventStreamEventFlags)];
            FSEventStreamEventFlags *each = flags.mutableBytes;
            for (NSUInteger i = 0; i < roots; i++) each[i] = kFSEventStreamEventFlagRootChanged;
            if (paths.count > 0) one->heard(paths.array, each);
        }
        look_again(one);
    });
}

DiskEar *disk_hear(NSArray<NSString *> *folders, double seconds, DiskDetail detail, uint64_t how,
                   dispatch_queue_t queue, DiskHeard heard) {
    DiskEar *ear = [DiskEar new];
    ear->folders = [folders copy];
    ear->detail = detail;
    ear->queue = queue;
    ear->heard = heard;
    if (how == HEAR_SYSTEM && !hear_system(ear, seconds)) return nil;
    if (how == HEAR_LOOKS) {
        ear->seen = look(ear);
        look_again(ear);
    }
    return ear;
}
void disk_hear_end(DiskEar *ear) {
    ear->over = true;
    if (!ear->stream) return;
    FSEventStreamStop(ear->stream);
    FSEventStreamInvalidate(ear->stream);
    FSEventStreamRelease(ear->stream);
    ear->stream = NULL;
}
