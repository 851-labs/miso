// What changes files, step by step. `jobs.blood` decides what is done. Nothing here writes over anything, and the only
// function that deletes is at the end.
#include "files.h"
#include <copyfile.h>
#include <errno.h>
#include <fcntl.h>
#include <spawn.h>
#include <string.h>
#include <sys/attr.h>
#include <sys/clonefile.h>
#include <sys/mount.h>
#include <sys/acl.h>
#include <sys/wait.h>
#include <sys/xattr.h>
#include <time.h>
#include <unistd.h>

// How a copy goes on, for its callback.
typedef struct {
    void *files;
    uint64_t request_id, bytes, items, last;
    off_t of_file;
    int why;
} Copy;
static void post_progress(Copy *c) {
    uint64_t time = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
    if (time - c->last < 100000000) return;
    c->last = time;
    MisoEvent *n = [MisoEvent kind:EVENT_COPIED request_id:c->request_id];
    n->facts.size = c->bytes;
    n->facts.items = c->items;
    [(__bridge MisoFiles *)c->files post:n];
}
static int on_copy(int what, int stage, copyfile_state_t state, const char *from, const char *to, void *context) {
    (void)from;
    (void)to;
    Copy *c = context;
    // To go on would try the same again, for ever when the disk is full.
    if (stage == COPYFILE_ERR) {
        c->why = errno ?: EIO;
        return COPYFILE_QUIT;
    }
    if (what == COPYFILE_COPY_DATA && stage == COPYFILE_PROGRESS) {
        off_t copied = 0;
        copyfile_state_get(state, COPYFILE_STATE_COPIED, &copied);
        c->bytes += (uint64_t)(copied - c->of_file);
        c->of_file = copied;
    }
    if ([(__bridge MisoFiles *)c->files isStopped:c->request_id]) {
        c->why = ECANCELED;
        return COPYFILE_QUIT;
    }
    post_progress(c);
    return COPYFILE_CONTINUE;
}
// What keeps a file from getting another name, from being changed and from being deleted.
enum { LOCKS = UF_IMMUTABLE | UF_APPEND };
// Takes the rules for others off something of ours, since they can forbid even its owner to delete or rename it.
static void strip_rules(int file) {
    acl_t none = acl_init(0);
    if (!none) return;
    acl_set_fd_np(file, none, ACL_TYPE_EXTENDED);
    acl_free(none);
}
// Whether the disk of a folder can do something. One that doesn't say is taken for one that can.
static bool has_interface(int folder, uint32_t which) {
    struct statfs disk;
    struct attrlist what = {.bitmapcount = ATTR_BIT_MAP_COUNT, .volattr = ATTR_VOL_INFO | ATTR_VOL_CAPABILITIES};
    struct {
        uint32_t length;
        vol_capabilities_attr_t can;
    } __attribute__((aligned(4), packed)) has;
    if (fstatfs(folder, &disk) != 0 || getattrlist(disk.f_mntonname, &what, &has, sizeof has, 0) != 0) return true;
    return has.can.capabilities[VOL_CAPABILITIES_INTERFACES] & which;
}
// Whether files there have attributes of their own. Elsewhere the system keeps them in a second file, "._name".
static bool has_attributes(int folder) { return has_interface(folder, VOL_CAP_INT_EXTENDED_ATTR); }
// Whether this is such a second file. It is copied and goes with the first one.
static bool is_second(int folder, const char *name) {
    struct stat it;
    return strncmp(name, "._", 2) == 0 && name[2] && fstatat(folder, name + 2, &it, AT_SYMLINK_NOFOLLOW) == 0;
}
// What an original was when it was copied. Any change of it, also of its tags, has another date of change.
typedef struct {
    uint64_t file;
    off_t size;
    struct timespec changed;
} Original;
static Original original_of(const struct stat *it, bool made_up) {
    Original o;
    memset(&o, 0, sizeof o);
    o.file = number_of(it, made_up);
    o.size = it->st_size;
    o.changed = it->st_ctimespec;
    return o;
}
// `noted` is when. It is by itself, since names of one file have to be found by the rest.
typedef struct {
    Original it;
    time_t noted;
} Known;
static void remember(MisoFiles *f, uint64_t request_id, const char *path, const struct stat *it, bool made_up) {
    Known k;
    memset(&k, 0, sizeof k);
    k.it = original_of(it, made_up);
    k.noted = time(NULL);
    @synchronized(f->originals) {
        if (!f->originals[@(request_id)]) f->originals[@(request_id)] = [NSMutableDictionary new];
        f->originals[@(request_id)][@(path)] = [NSData dataWithBytes:&k length:sizeof k];
    }
}
// The date of a change right before it was noted proves nothing on a disk with whole seconds: UNSURE.
enum { CHANGED, UNSURE, UNCHANGED };
static int state_of(MisoFiles *f, uint64_t request_id, const char *path, const struct stat *it, bool made_up, bool exact) {
    NSData *known;
    @synchronized(f->originals) { known = f->originals[@(request_id)][@(path)]; }
    if (!known) return CHANGED;
    const Known *k = known.bytes;
    Original now = original_of(it, made_up);
    if (k->it.file != now.file || k->it.size != now.size) return CHANGED;
    bool same = memcmp(&k->it, &now, sizeof now) == 0;
    if (exact) return same ? UNCHANGED : CHANGED;
    // Such a disk also cuts the dates off when a file leaves the memory.
    if (labs(k->it.changed.tv_sec - now.changed.tv_sec) > 2) return CHANGED;
    return same && it->st_ctimespec.tv_sec + 3 < k->noted ? UNCHANGED : UNSURE;
}
// One of the names of a file went, which changes the date for the others.
static void forget_name(MisoFiles *f, uint64_t request_id, const struct stat *before, int file, bool made_up) {
    struct stat now;
    if (fstat(file, &now) != 0 || now.st_size != before->st_size ||
        now.st_mtimespec.tv_sec != before->st_mtimespec.tv_sec || now.st_mtimespec.tv_nsec != before->st_mtimespec.tv_nsec) return;
    Original was = original_of(before, made_up);
    Known is;
    memset(&is, 0, sizeof is);
    is.it = original_of(&now, made_up);
    is.noted = time(NULL);
    NSData *new = [NSData dataWithBytes:&is length:sizeof is];
    @synchronized(f->originals) {
        NSMutableDictionary<NSString *, NSData *> *all = f->originals[@(request_id)];
        for (NSString *path in all.allKeys) {
            if (memcmp(&((const Known *)all[path].bytes)->it, &was, sizeof was) == 0) all[path] = new;
        }
    }
}
// Whether everything that belongs to a file besides its text is in the copy too.
static bool has_same_extras(int a, int b) {
    ssize_t size = flistxattr(a, NULL, 0, 0);
    if (size <= 0) return size == 0 || errno == ENOTSUP || errno == EPERM;
    NSMutableData *names = [NSMutableData dataWithLength:(NSUInteger)size + 1];
    size = flistxattr(a, names.mutableBytes, names.length - 1, 0);
    if (size < 0) return false;
    for (const char *name = names.bytes; name < (const char *)names.bytes + size; name += strlen(name) + 1) {
        // The system's own note, which it writes anew.
        if (strcmp(name, "com.apple.provenance") == 0) continue;
        ssize_t n = fgetxattr(a, name, NULL, 0, 0, 0), m = fgetxattr(b, name, NULL, 0, 0, 0);
        if (n < 0 || n != m) return false;
        NSMutableData *x = [NSMutableData dataWithLength:(NSUInteger)n], *y = [NSMutableData dataWithLength:(NSUInteger)n];
        if (fgetxattr(a, name, x.mutableBytes, (size_t)n, 0, 0) != n ||
            fgetxattr(b, name, y.mutableBytes, (size_t)n, 0, 0) != n || ![x isEqualToData:y]) return false;
    }
    return true;
}
// Reads a file and its copy. 0, ESTALE if they aren't the same, or why not.
static int compare_text(MisoFiles *f, uint64_t request_id, int x, int y) {
    enum { PIECE = 1 << 20 };
    int why = 0;
    char *one = malloc(PIECE), *other = malloc(PIECE);
    // Not what is in memory of an older state of a file on a server.
    fcntl(x, F_NOCACHE, 1);
    for (off_t at = 0; why == 0;) {
        if ([f isStopped:request_id]) why = ECANCELED;
        ssize_t n = pread(x, one, PIECE, at), m = pread(y, other, PIECE, at);
        if (n < 0 || m < 0) why = errno ?: EIO;
        else if (n != m || memcmp(one, other, (size_t)n) != 0) why = ESTALE;
        if (n <= 0) break;
        at += n;
    }
    free(one);
    free(other);
    return why;
}
// The same for all that belongs to them, and for links and folders only that.
static int compare(MisoFiles *f, uint64_t request_id, int folder, const char *name, const struct stat *it, int copies,
                   const char *copied) {
    int x, y = -1;
    int why = open_at(folder, name, it, &x);
    if (!why) why = open_at(copies, copied, NULL, &y);
    if (!why && S_ISREG(it->st_mode)) why = compare_text(f, request_id, x, y);
    if (!why && !has_same_extras(x, y)) why = ESTALE;
    if (x >= 0) close(x);
    if (y >= 0) close(y);
    return why;
}
// Gives a copy the date that the original was made, which `copyfile` leaves out. 0, or why not.
static int copy_birth(const struct stat *it, int to) {
    struct stat there;
    if (fstat(to, &there) != 0) return errno;
    if (memcmp(&there.st_birthtimespec, &it->st_birthtimespec, sizeof there.st_birthtimespec) == 0) return 0;
    // A locked one can't have another date.
    bool locked = there.st_flags & LOCKS;
    if (locked && fchflags(to, there.st_flags & ~(uint32_t)LOCKS) != 0) return errno;
    struct attrlist what = {.bitmapcount = ATTR_BIT_MAP_COUNT, .commonattr = ATTR_CMN_CRTIME};
    struct timespec date = it->st_birthtimespec;
    int why = fsetattrlist(to, &what, &date, sizeof date, 0) == 0 ? 0 : errno;
    if (locked && fchflags(to, there.st_flags) != 0) return errno;
    // Not every disk has such a date.
    return why == ENOTSUP || why == EINVAL ? 0 : why;
}
// The top of a copy gets another name later, and nothing may forbid that until then.
static int make_free(int file) {
    struct stat it;
    strip_rules(file);
    if (fstat(file, &it) != 0) return errno;
    if (!(it.st_flags & LOCKS)) return 0;
    return fchflags(file, it.st_flags & ~(uint32_t)LOCKS) == 0 ? 0 : errno;
}
// Gives a folder or a link all that belongs to another one.
static int copy_extras(int from, const struct stat *it, int to) {
    errno = 0;
    if (fcopyfile(from, to, NULL, COPYFILE_METADATA) != 0) return errno ?: EIO;
    return copy_birth(it, to);
}
static int copy_link(int folder, const char *name, const struct stat *it, int into, const char *as) {
    char target[PATH_MAX];
    int x, y = -1;
    int why = open_at(folder, name, it, &x);
    if (why) return why;
    ssize_t n = readlinkat(folder, name, target, sizeof target);
    if (n < 0) why = errno;
    else if (n == sizeof target) why = ENAMETOOLONG;
    else target[n] = 0;
    if (!why && symlinkat(target, into, as) != 0) why = errno;
    if (!why) why = open_at(into, as, NULL, &y);
    if (!why) why = copy_extras(x, it, y);
    if (y >= 0) close(y);
    close(x);
    return why;
}
// Only what differs takes room on a disk that can clone.
static int copy_file(Copy *c, int folder, const char *name, const struct stat *it, int into, const char *as, bool top) {
    int x, y = -1;
    int why = open_at(folder, name, it, &x);
    if (why) return why;
    c->of_file = 0;
    if (fclonefileat(x, into, as, CLONE_ACL) == 0) why = open_at(into, as, NULL, &y);
    else if (errno != ENOTSUP && errno != EXDEV && errno != EINVAL) why = errno;
    else {
        y = openat(into, as, O_CREAT | O_EXCL | O_RDWR | O_NOFOLLOW | O_CLOEXEC, 0600);
        if (y < 0) why = errno;
        else {
            copyfile_state_t state = copyfile_state_alloc();
            copyfile_state_set(state, COPYFILE_STATE_STATUS_CB, &on_copy);
            copyfile_state_set(state, COPYFILE_STATE_STATUS_CTX, c);
            errno = 0;
            int done = fcopyfile(x, y, state, COPYFILE_ALL | COPYFILE_DATA_SPARSE);
            why = c->why ?: done == 0 ? 0 : errno ?: EIO;
            copyfile_state_free(state);
        }
    }
    if (!why) why = copy_birth(it, y);
    if (!why && top) why = make_free(y);
    if (y >= 0) close(y);
    close(x);
    return why;
}
static int copy_one(Copy *c, int folder, const char *name, const struct stat *it, int into, const char *as, bool top) {
    // To read a pipe or a device would wait for ever.
    if (!S_ISREG(it->st_mode) && !S_ISLNK(it->st_mode)) return ENOTSUP;
    int why = S_ISLNK(it->st_mode) ? copy_link(folder, name, it, into, as) : copy_file(c, folder, name, it, into, as, top);
    if (why) return why;
    // A clone has no progress, so the rest of the file comes here.
    if (it->st_size > c->of_file) c->bytes += (uint64_t)(it->st_size - c->of_file);
    c->items++;
    post_progress(c);
    return 0;
}
// The folders of a copy that belong to those that a walk is in: the first is the one that the top is in.
typedef struct {
    // A path has no room for more.
    int open[PATH_MAX / 2 + 2], count;
    // The name of the top.
    const char *name;
} Beside;
static Beside *beside(const OpenItem *top) {
    Beside *b = calloc(1, sizeof *b);
    b->open[0] = top->folder;
    b->count = 1;
    b->name = top->name;
    return b;
}
static const char *name_beside(const Beside *b, const Visit *v) { return v->level == 0 ? b->name : v->name; }
static int step_in(Beside *b, const char *name) {
    int file = openat(b->open[b->count - 1], name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (file < 0) return errno;
    b->open[b->count++] = file;
    return 0;
}
static void step_out(Beside *b) { close(b->open[--b->count]); }
static void leave(Beside *b) {
    while (b->count > 1) step_out(b);
    free(b);
}
static int open_both_items(MisoFiles *f, const char *a, OpenItem *x, const char *b, OpenItem *y, bool there) {
    int why = open_item(f, a, x);
    if (why) return why;
    why = there ? open_item(f, b, y) : open_free_place(f, b, y);
    if (why) close_item(x);
    return why;
}
// Copies a file or a folder with all that belongs to it to a path where nothing is. 0, or why not: what is there then
// is not whole. `copied` is how many bytes and items. The top one can still get another name: `files_finish` gives it
// what could forbid that.
//
// `copyfile` could do whole folders, but it gives a folder its permissions first, and then can't fill a read-only one.
int32_t files_copy(uint64_t handle, uint64_t request_id, const uint8_t *from, size_t from_length, const uint8_t *to,
                   size_t to_length, CopyCount *copied, size_t count) {
    @autoreleasepool {
        if (count != 1) return EINVAL;
        NSString *a = text_of(from, from_length), *b = text_of(to, to_length);
        MisoFiles *f = files_of(handle);
        OpenItem x, y;
        int why = open_both_items(f, a.UTF8String, &x, b.UTF8String, &y, false);
        if (why) return why;
        Copy of = {.files = (__bridge void *)f, .request_id = request_id}, *c = &of;
        bool seconds = !has_attributes(x.folder), made_up = item_has_made_up_ids(&x);
        Beside *made = beside(&y);
        why = walk(f, &x, a.UTF8String, false, ^(const Visit *v) {
            if (v->what == WALK_BAD) return v->why ?: EIO;
            if (seconds && v->level > 0 && v->what == WALK_ITEM && is_second(v->folder, v->name)) return 0;
            if ([f isStopped:request_id]) return ECANCELED;
            const char *as = name_beside(made, v);
            if (v->what == WALK_OUT) {
                // Last, since its contents change its dates.
                int own = made->open[made->count - 1];
                int bad = copy_extras(v->file, v->it, own);
                if (!bad && v->level == 0) bad = make_free(own);
                step_out(made);
                return bad;
            }
            // Before anything of it is read, so that a change during the copy counts.
            remember(f, request_id, v->path, v->it, made_up);
            int into = made->open[made->count - 1];
            if (v->what == WALK_ITEM) return copy_one(c, v->folder, v->name, v->it, into, as, v->level == 0);
            return mkdirat(into, as, 0700) == 0 ? step_in(made, as) : errno;
        });
        leave(made);
        close_item(&x);
        close_item(&y);
        // Two names that are one on this disk.
        if (why == EEXIST) why = ENAMETOOLONG;
        if (why) return why;
        *copied = (CopyCount){.bytes = of.bytes, .items = of.items};
        return 0;
    }
}

// Gives a copy with its last name the rules and locks of the original.
int32_t files_finish(uint64_t handle, const uint8_t *from, size_t from_length, const uint8_t *to, size_t to_length) {
    @autoreleasepool {
        NSString *a = text_of(from, from_length), *b = text_of(to, to_length);
        OpenItem x, y;
        int why = open_both_items(files_of(handle), a.UTF8String, &x, b.UTF8String, &y, true), old = -1, new = -1;
        if (why) return why;
        why = open_at(x.folder, x.name, &x.it, &old);
        if (!why) why = open_at(y.folder, y.name, &y.it, &new);
        if (!why && fcopyfile(old, new, NULL, COPYFILE_ACL) != 0 && errno != ENOTSUP) why = errno;
        uint32_t locks = x.it.st_flags & LOCKS;
        if (!why && locks && fchflags(new, y.it.st_flags | locks) != 0 && errno != ENOTSUP) why = errno;
        if (old >= 0) close(old);
        if (new >= 0) close(new);
        close_item(&x);
        close_item(&y);
        return why;
    }
}
// Whether a person may delete something, which a move to another disk does at its end. 0, or why not.
int32_t files_may_go(uint64_t handle, const uint8_t *path, size_t length) {
    @autoreleasepool {
        OpenItem h;
        int why = open_item(files_of(handle), text_of(path, length).UTF8String, &h);
        if (why) return why;
        // This would ask about what the link leads to.
        if (!S_ISLNK(h.it.st_mode) && faccessat(h.folder, h.name, _DELETE_OK, AT_SYMLINK_NOFOLLOW) != 0) why = errno;
        close_item(&h);
        return why;
    }
}

// Whether another disk has room for something, before it is filled with a copy that is not whole. 0, or why not.
int32_t files_fits(uint64_t handle, uint64_t request_id, const uint8_t *path, size_t length, const uint8_t *folder,
                   size_t folder_length) {
    @autoreleasepool {
        NSString *top = text_of(path, length), *at = [text_of(folder, folder_length) stringByAppendingString:@"/."];
        MisoFiles *f = files_of(handle);
        struct statfs disk;
        OpenItem h, into;
        int why = open_both_items(f, top.UTF8String, &h, at.UTF8String, &into, true);
        if (why) return why;
        if (fstatfs(into.folder, &disk) != 0) why = errno;
        close_item(&into);
        __block uint64_t room = (uint64_t)disk.f_bavail * disk.f_bsize, wants = 0;
        // The system makes this much when it is needed. Not every disk says it.
        NSNumber *more = nil;
        NSURL *url = [NSURL fileURLWithPath:@(disk.f_mntonname) isDirectory:YES];
        [url getResourceValue:&more forKey:NSURLVolumeAvailableCapacityForImportantUsageKey error:NULL];
        if (more.unsignedLongLongValue > room) room = more.unsignedLongLongValue;
        if (!why) why = walk(f, &h, top.UTF8String, false, ^(const Visit *v) {
            if ([f isStopped:request_id]) return ECANCELED;
            // What takes no blocks here, like a hole, may take none there.
            if (v->what == WALK_ITEM && S_ISREG(v->it->st_mode)) wants += (uint64_t)v->it->st_blocks * 512;
            return wants > room ? ENOSPC : 0;
        });
        close_item(&h);
        return why;
    }
}

// How much there is to copy. 0, or why it can't be counted.
int32_t files_count(uint64_t handle, uint64_t request_id, const uint8_t *path, size_t length, CopyCount *out, size_t count) {
    @autoreleasepool {
        if (count != 1) return EINVAL;
        MisoFiles *f = files_of(handle);
        NSString *top = text_of(path, length);
        OpenItem h;
        int why = open_item(f, top.UTF8String, &h);
        if (why) return why;
        __block uint64_t bytes = 0, items = 0;
        why = walk(f, &h, top.UTF8String, false, ^(const Visit *v) {
            if (items % 256 == 0 && [f isStopped:request_id]) return ECANCELED;
            if (v->what == WALK_IN || v->what == WALK_OUT) return 0;
            items++;
            if (v->it) bytes += (uint64_t)v->it->st_size;
            return 0;
        });
        close_item(&h);
        *out = (CopyCount){.bytes = bytes, .items = items};
        return why;
    }
}

// Whether a copy is what it was made from. Dates on some disks are only good for two seconds.
static bool is_same(int folder, const char *name, const struct stat *it, int copies, const char *copied) {
    struct stat other;
    if (fstatat(copies, copied, &other, AT_SYMLINK_NOFOLLOW) != 0 || (it->st_mode & S_IFMT) != (other.st_mode & S_IFMT)) return false;
    if (S_ISLNK(it->st_mode)) {
        char x[PATH_MAX], y[PATH_MAX];
        ssize_t n = readlinkat(folder, name, x, sizeof x), m = readlinkat(copies, copied, y, sizeof y);
        return n >= 0 && n == m && memcmp(x, y, (size_t)n) == 0;
    }
    if (!S_ISREG(it->st_mode)) return true;
    long apart = it->st_mtimespec.tv_sec - other.st_mtimespec.tv_sec;
    return it->st_size == other.st_size && apart <= 2 && apart >= -2;
}
// Whether everything in `from` is in its copy too, and the copy is safe on its disk.
int32_t files_check(uint64_t handle, const uint8_t *from, size_t from_length, const uint8_t *to, size_t to_length) {
    @autoreleasepool {
        NSString *a = text_of(from, from_length), *b = text_of(to, to_length);
        MisoFiles *f = files_of(handle);
        OpenItem x, y;
        int why = open_both_items(f, a.UTF8String, &x, b.UTF8String, &y, true);
        if (why) return why;
        bool seconds = !has_attributes(x.folder);
        Beside *made = beside(&y);
        why = walk(f, &x, a.UTF8String, false, ^(const Visit *v) {
            if (v->what == WALK_BAD) return v->why ?: EIO;
            if (v->what == WALK_OUT) {
                step_out(made);
                return 0;
            }
            if (seconds && v->level > 0 && v->what == WALK_ITEM && is_second(v->folder, v->name)) return 0;
            const char *as = name_beside(made, v);
            if (!is_same(v->folder, v->name, v->it, made->open[made->count - 1], as)) return EIO;
            return v->what == WALK_IN ? step_in(made, as) : 0;
        });
        leave(made);
        if (!why && fsync_volume_np(y.folder, SYNC_VOLUME_FULLSYNC | SYNC_VOLUME_WAIT) != 0 && errno != ENOTSUP) why = errno;
        close_item(&x);
        close_item(&y);
        return why;
    }
}

// Makes an empty folder where nothing is.
int32_t files_folder(uint64_t handle, const uint8_t *path, size_t length, bool own) {
    @autoreleasepool {
        OpenItem h;
        int why = open_free_place(files_of(handle), text_of(path, length).UTF8String, &h);
        if (why) return why;
        if (mkdirat(h.folder, h.name, own ? 0700 : 0777) != 0) why = errno;
        close_item(&h);
        return why;
    }
}
// Fills a file, a new one or a copy of ours, and waits until the disk has it. 0, or why not.
int32_t files_write(uint64_t handle, const uint8_t *path, size_t length, const uint8_t *bytes, size_t count,
                    bool is_new) {
    @autoreleasepool {
        NSString *at = text_of(path, length);
        OpenItem h;
        int why = is_new ? open_free_place(files_of(handle), at.UTF8String, &h) : open_item(files_of(handle), at.UTF8String, &h);
        if (why) return why;
        // Over what is there it writes only into a copy of ours.
        if (!is_new && !item_is_ours(h.name)) {
            close_item(&h);
            return EPERM;
        }
        int how = O_WRONLY | O_NOFOLLOW | O_CLOEXEC | (is_new ? O_CREAT | O_EXCL : O_TRUNC);
        int file = openat(h.folder, h.name, how, 0666);
        if (file < 0) why = errno;
        for (size_t done = 0; !why && done < count;) {
            ssize_t n = write(file, bytes + done, MIN(count - done, (size_t)1 << 30));
            if (n > 0) done += (size_t)n;
            else if (n == 0) why = EIO;
            else if (errno != EINTR) why = errno;
        }
        // Not every disk knows the first one.
        if (!why && fcntl(file, F_FULLFSYNC) != 0 && fsync(file) != 0) why = errno;
        if (file >= 0 && close(file) != 0 && !why) why = errno;
        close_item(&h);
        return why;
    }
}
// Makes an empty folder with all that belongs to another one: dates, permissions, tags. 0, or why not.
int32_t files_shell(uint64_t handle, const uint8_t *from, size_t from_length, const uint8_t *to, size_t to_length) {
    @autoreleasepool {
        NSString *a = text_of(from, from_length), *b = text_of(to, to_length);
        OpenItem x, y;
        int why = open_both_items(files_of(handle), a.UTF8String, &x, b.UTF8String, &y, false), old = -1, new = -1;
        if (why) return why;
        if (!S_ISDIR(x.it.st_mode)) why = ENOTDIR;
        if (!why && mkdirat(y.folder, y.name, 0700) != 0) why = errno;
        if (!why) {
            why = open_at(x.folder, x.name, &x.it, &old);
            if (!why) why = open_at(y.folder, y.name, NULL, &new);
            if (!why) why = copy_extras(old, &x.it, new);
            if (why) unlinkat(y.folder, y.name, AT_REMOVEDIR);
        }
        if (old >= 0) close(old);
        if (new >= 0) close(new);
        close_item(&x);
        close_item(&y);
        return why;
    }
}
// Removes a folder that has nothing in it.
int32_t files_clear(uint64_t handle, const uint8_t *path, size_t length) {
    @autoreleasepool {
        OpenItem h;
        int why = open_item(files_of(handle), text_of(path, length).UTF8String, &h);
        if (why) return why;
        if (files_of(handle)->forbids_deletion && !sandbox_is_app_folder(files_of(handle), h.folder)) why = EPERM;
        else if (unlinkat(h.folder, h.name, AT_REMOVEDIR) != 0) why = errno;
        close_item(&h);
        return why;
    }
}

// Whether a name on this disk can be taken without a look at it first. Elsewhere `disk_rename` puts something empty
// there before.
bool files_excludes(uint64_t handle, const uint8_t *path, size_t length) {
    @autoreleasepool {
        OpenItem h;
        if (open_free_place(files_of(handle), text_of(path, length).UTF8String, &h) != 0) return true;
        bool can = has_interface(h.folder, VOL_CAP_INT_RENAME_EXCL);
        close_item(&h);
        return can;
    }
}
// Whether files in this folder keep what belongs to them in a second file, "._name", which goes with them by itself.
bool files_doubles(uint64_t handle, const uint8_t *path, size_t length) {
    @autoreleasepool {
        OpenItem h;
        NSString *at = [text_of(path, length) stringByAppendingString:@"/."];
        if (open_item_through_links(files_of(handle), at.UTF8String, &h) != 0) return false;
        bool doubles = !has_attributes(h.folder);
        close_item(&h);
        return doubles;
    }
}
// Whether something was made at that time, in microseconds, or in the seconds after it, when a busy disk took long.
static bool is_of(const struct stat *it, uint64_t when) {
    int64_t born = (int64_t)it->st_birthtimespec.tv_sec, then = (int64_t)(when / 1000000);
    return born >= then - 2 && born <= then + 10;
}
// Removes the empty thing that held the place `to` for `from` since `when`, if both are still there. One of another time
// is somebody else's. 0 if there is none of ours any more.
int32_t files_remove_placeholder(uint64_t handle, const uint8_t *from, size_t from_length, const uint8_t *to, size_t to_length,
                     uint64_t when) {
    @autoreleasepool {
        NSString *a = text_of(from, from_length), *b = text_of(to, to_length);
        OpenItem x, y;
        int why = open_both_items(files_of(handle), a.UTF8String, &x, b.UTF8String, &y, true);
        // One of them is gone, so the place wasn't taken or has what it was for.
        if (why) return why == ENOENT ? 0 : why;
        bool is_folder = S_ISDIR(y.it.st_mode);
        bool is_one = x.it.st_dev == y.it.st_dev && x.it.st_ino == y.it.st_ino;
        bool is_empty = is_folder || (S_ISREG(y.it.st_mode) && y.it.st_size == 0 && y.it.st_nlink == 1);
        // A folder with anything in it refuses by itself.
        if (is_empty && !is_one && is_of(&y.it, when) && S_ISDIR(x.it.st_mode) == is_folder &&
            unlinkat(y.folder, y.name, is_folder ? AT_REMOVEDIR : 0) != 0 && errno != ENOTEMPTY) why = errno;
        close_item(&x);
        close_item(&y);
        return why;
    }
}

// Opens the file `id`, also a link itself, to change what belongs to it: 0, or why not. What can't be read can't be
// opened. Then `file` is -1. Unless this is 0, there is nothing to close.
static int open_only(MisoFiles *f, const char *path, const FileIdentity *id, OpenItem *h, int *file) {
    *file = -1;
    int why = open_item(f, path, h);
    if (why) return why;
    bool is_it = id->volume == (uint64_t)(uint32_t)h->it.st_dev && id->number == number_of(&h->it, item_has_made_up_ids(h));
    if (!is_it) why = ESTALE;
    // It has another name somewhere, perhaps outside, and what changes here changes there too.
    else if (!S_ISDIR(h->it.st_mode) && h->it.st_nlink > 1) why = EMLINK;
    if (!why) why = open_at(h->folder, h->name, &h->it, file);
    if (why == EACCES || why == EPERM) why = 0;
    if (why) close_item(h);
    return why;
}
int32_t files_lock(uint64_t handle, const uint8_t *path, size_t length, bool on, const FileIdentity *id, size_t count) {
    @autoreleasepool {
        OpenItem h;
        int file;
        if (count != 1 || !id->number) return EINVAL;
        int why = open_only(files_of(handle), text_of(path, length).UTF8String, id, &h, &file);
        if (why) return why;
        uint32_t flags = on ? h.it.st_flags | UF_IMMUTABLE : h.it.st_flags & ~(uint32_t)UF_IMMUTABLE;
        why = file < 0 ? flags_at(h.folder, h.name, flags) : fchflags(file, flags) == 0 ? 0 : errno;
        if (file >= 0) close(file);
        close_item(&h);
        return why;
    }
}
// The name in a tag, "Red\n6".
static NSString *tag_name(NSString *tag) { return [tag componentsSeparatedByString:@"\n"].firstObject; }
static NSArray<NSString *> *tags_in(const uint8_t *text, size_t length) {
    NSMutableArray<NSString *> *all = [[text_of(text, length) componentsSeparatedByString:@"\0"] mutableCopy];
    [all removeObject:@""];
    return all;
}
// Puts tags at the end of `out`, each with a 0 after it. Whether they find room.
static bool write_tags(NSArray<NSString *> *tags, uint8_t *out, size_t room, size_t *at) {
    for (NSString *tag in tags) {
        const char *text = tag.UTF8String;
        size_t size = strlen(text) + 1;
        if (size > room - *at) return false;
        memcpy(out + *at, text, size);
        *at += size;
    }
    return true;
}
// Changes the tags of a file, and its color to that of the last one, as the Finder does. The tags in `drop` go, those in
// `add` come, and all others stay, whoever gave them. But `before` is for Undo, if it isn't empty: what a job left, a 0,
// and what was there before the job. A file that has exactly the first gets the second, in its order. Each tag is
// "Red\n6" with a 0 after it. `tag_text` gets the tags that it had and those that it has now, and `used` where each of the two ends.
int32_t files_tag(uint64_t handle, const uint8_t *path, size_t length, const uint8_t *add, size_t add_length,
                  const uint8_t *drop, size_t drop_length, const uint8_t *before, size_t before_length, const FileIdentity *id, size_t count, uint8_t *tag_text, size_t tag_text_length, uint64_t *used,
                  size_t used_length) {
    @autoreleasepool {
        static const char *const NAME = "com.apple.metadata:_kMDItemUserTags";
        OpenItem h;
        int file;
        if (count != 1 || !id->number || used_length != 2) return EINVAL;
        int why = open_only(files_of(handle), text_of(path, length).UTF8String, id, &h, &file);
        if (why) return why;
        close_item(&h);
        // Nobody who can't read a file may change its tags.
        if (file < 0) return EACCES;
        // What can't be read would be lost, and nobody could take it back.
        bool whole;
        NSArray<NSString *> *had = tags_of(file, &whole), *all;
        // Nothing but the 0 between the two makes an empty name.
        size_t left = 0;
        while (left < before_length && before[left]) left += strnlen((const char *)before + left, before_length - left) + 1;
        if (before_length && left < before_length && [had isEqualToArray:tags_in(before, left)])
            all = tags_in(before + left, before_length - left);
        else {
            NSMutableArray<NSString *> *more = [tags_in(add, add_length) mutableCopy];
            [more removeObjectsInArray:had];
            NSMutableSet<NSString *> *names = [NSMutableSet setWithArray:tags_in(drop, drop_length)];
            for (NSString *tag in more) [names addObject:tag_name(tag)];
            NSMutableArray<NSString *> *rest = [NSMutableArray new];
            for (NSString *tag in had) if (![names containsObject:tag_name(tag)]) [rest addObject:tag];
            [rest addObjectsFromArray:more];
            all = rest;
        }
        size_t end = 0;
        uint8_t finder[32] = {0};
        if (!whole) why = EFTYPE;
        else if (!write_tags(had, tag_text, tag_text_length, &end)) why = EFBIG;
        used[0] = end;
        if (!why && !write_tags(all, tag_text, tag_text_length, &end)) why = EFBIG;
        used[1] = end;
        if (!why && fgetxattr(file, XATTR_FINDERINFO_NAME, finder, sizeof finder, 0, 0) < 0 && errno != ENOATTR) why = errno;
        if (why || [all isEqualToArray:had]) {
            close(file);
            return why;
        }
        int color = 0;
        for (NSString *tag in all) {
            int one = [tag componentsSeparatedByString:@"\n"].lastObject.intValue;
            if (one > 0 && one < 8) color = one;
        }
        finder[9] = (uint8_t)((finder[9] & ~0x0e) | color << 1);
        bool empty = true;
        for (size_t i = 0; i < sizeof finder; i++) empty = empty && finder[i] == 0;
        int done;
        if (all.count == 0) done = fremovexattr(file, NAME, 0) == 0 || errno == ENOATTR ? 0 : -1;
        else {
            NSData *data = [NSPropertyListSerialization dataWithPropertyList:all
                                                                      format:NSPropertyListBinaryFormat_v1_0
                                                                     options:0
                                                                       error:NULL];
            done = fsetxattr(file, NAME, data.bytes, data.length, 0, 0);
        }
        if (done != 0) why = errno;
        else {
            done = empty ? fremovexattr(file, XATTR_FINDERINFO_NAME, 0)
                         : fsetxattr(file, XATTR_FINDERINFO_NAME, finder, sizeof finder, 0, 0);
            why = done == 0 || errno == ENOATTR || errno == EPERM ? 0 : errno;
        }
        close(file);
        return why;
    }
}

// Hides the ending of a name, or shows it. `was` says how it was.
static int hide_ending(int file, bool on, uint64_t *was) {
    uint8_t finder[32] = {0};
    if (fgetxattr(file, XATTR_FINDERINFO_NAME, finder, sizeof finder, 0, 0) < 0 && errno != ENOATTR) return errno;
    *was = finder[9] >> 4 & 1;
    finder[9] = (uint8_t)((finder[9] & ~0x10) | (on ? 0x10 : 0));
    bool empty = true;
    for (size_t i = 0; i < sizeof finder; i++) empty = empty && finder[i] == 0;
    int done = empty ? fremovexattr(file, XATTR_FINDERINFO_NAME, 0)
                     : fsetxattr(file, XATTR_FINDERINFO_NAME, finder, sizeof finder, 0, 0);
    return done == 0 || errno == ENOATTR ? 0 : errno;
}
int32_t files_hide_ending(uint64_t handle, const uint8_t *path, size_t length, bool on, const FileIdentity *id, size_t count, uint64_t *was,
                          size_t was_length) {
    @autoreleasepool {
        OpenItem h;
        int file;
        if (count != 1 || !id->number || was_length != 1) return EINVAL;
        int why = open_only(files_of(handle), text_of(path, length).UTF8String, id, &h, &file);
        if (why) return why;
        close_item(&h);
        if (file < 0) return EACCES;
        why = hide_ending(file, on, was);
        close(file);
        return why;
    }
}
// Gives a file a comment instead of `was`, or none for an empty text. If it has another one than that, somebody wrote
// it meanwhile, and it stays. `old` gets the one that it had. One that can't be kept for Undo
// stays, and so does what isn't a text. The Finder has a second copy among its own notes, which this doesn't touch.
static int comment(int file, NSString *text, NSString *expected, uint8_t *old, size_t old_length, uint64_t *used) {
    static const char *const NAME = "com.apple.metadata:kMDItemFinderComment";
    ssize_t size = fgetxattr(file, NAME, NULL, 0, 0, 0);
    if (size < 0 && errno != ENOATTR) return errno;
    used[0] = 0;
    if (size > 0) {
        NSMutableData *data = [NSMutableData dataWithLength:(NSUInteger)size];
        if (fgetxattr(file, NAME, data.mutableBytes, data.length, 0, 0) != size) return EAGAIN;
        NSString *was = [NSPropertyListSerialization propertyListWithData:data options:0 format:NULL error:NULL];
        if (![was isKindOfClass:NSString.class]) return EFTYPE;
        NSData *chars = [was dataUsingEncoding:NSUTF8StringEncoding];
        if (!chars || chars.length > old_length) return EFBIG;
        [chars getBytes:old length:chars.length];
        used[0] = chars.length;
        if (![was isEqualToString:expected]) return ESTALE;
    } else if (expected.length) return ESTALE;
    if (!text.length) return fremovexattr(file, NAME, 0) == 0 || errno == ENOATTR ? 0 : errno;
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:text
                                                              format:NSPropertyListBinaryFormat_v1_0
                                                             options:0
                                                               error:NULL];
    if (!data) return EINVAL;
    return fsetxattr(file, NAME, data.bytes, data.length, 0, 0) == 0 ? 0 : errno;
}
int32_t files_comment(uint64_t handle, const uint8_t *path, size_t length, const uint8_t *text, size_t text_length,
                      const uint8_t *was, size_t was_length, const FileIdentity *id, size_t count, uint8_t *old, size_t old_length, uint64_t *used, size_t used_length) {
    @autoreleasepool {
        OpenItem h;
        int file;
        if (count != 1 || !id->number || used_length != 1) return EINVAL;
        int why = open_only(files_of(handle), text_of(path, length).UTF8String, id, &h, &file);
        if (why) return why;
        close_item(&h);
        if (file < 0) return EACCES;
        why = comment(file, text_of(text, text_length), text_of(was, was_length), old, old_length, used);
        close(file);
        return why;
    }
}

// Writes an alias to `target` at a path where nothing is. The system makes and writes one only by its path, so it is
// written in the app's own folder first, and counts only if the target is still what it was before.
int32_t files_alias(uint64_t handle, const uint8_t *target, size_t target_length, const uint8_t *at, size_t at_length) {
    @autoreleasepool {
        MisoFiles *f = files_of(handle);
        NSString *a = text_of(target, target_length), *b = text_of(at, at_length);
        uint64_t now = clock_gettime_nsec_np(CLOCK_REALTIME);
        NSString *draft = [NSString stringWithFormat:@"%@/" ALIAS_PREFIX "%d-%llu-%u", sandbox_folders(f)[1], getpid(),
                                                     now / 1000, arc4random()];
        OpenItem x, y, own;
        int why = open_both_items(f, a.UTF8String, &x, b.UTF8String, &y, false);
        if (why) return why;
        why = open_free_place(f, draft.UTF8String, &own);
        if (!why) {
            NSError *error = nil;
            NSData *data = [[NSURL fileURLWithPath:a] bookmarkDataWithOptions:NSURLBookmarkCreationSuitableForBookmarkFile
                                               includingResourceValuesForKeys:nil
                                                                relativeToURL:nil
                                                                        error:&error];
            if (!is_same_item(&x)) why = ESTALE;
            else if (!data || ![NSURL writeBookmarkData:data toURL:[NSURL fileURLWithPath:draft] options:0 error:&error]) {
                NSError *below = error.userInfo[NSUnderlyingErrorKey];
                why = [below.domain isEqualToString:NSPOSIXErrorDomain] && below.code > 0 ? (int)below.code : EIO;
            } else if (fstatat(own.folder, own.name, &own.it, AT_SYMLINK_NOFOLLOW) != 0) why = errno;
            // Nobody waits for an event of something this small.
            Copy c = {.files = (__bridge void *)f, .last = clock_gettime_nsec_np(CLOCK_UPTIME_RAW)};
            if (!why) why = copy_one(&c, own.folder, own.name, &own.it, y.folder, y.name, true);
            unlinkat(own.folder, own.name, 0);
            close_item(&own);
        }
        close_item(&x);
        close_item(&y);
        return why;
    }
}

// Runs `ditto` in an open folder until it ends or the job is stopped. It writes to `out`. What it reads there it opens
// by itself, but every name starts in this folder.
static int run_ditto(MisoFiles *f, uint64_t request_id, int folder, int out, char *const *words) {
    posix_spawn_file_actions_t files;
    posix_spawnattr_t how;
    pid_t child;
    posix_spawn_file_actions_init(&files);
    posix_spawnattr_init(&how);
    posix_spawnattr_setflags(&how, POSIX_SPAWN_CLOEXEC_DEFAULT);
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    // The new name for it is only in macOS 26.
    posix_spawn_file_actions_addfchdir_np(&files, folder);
#pragma clang diagnostic pop
    posix_spawn_file_actions_addopen(&files, 0, "/dev/null", O_RDONLY, 0);
    posix_spawn_file_actions_adddup2(&files, out, 1);
    posix_spawn_file_actions_addopen(&files, 2, "/dev/null", O_WRONLY, 0);
    int why = posix_spawn(&child, "/usr/bin/ditto", &files, &how, words, (char *[]){NULL});
    posix_spawn_file_actions_destroy(&files);
    posix_spawnattr_destroy(&how);
    if (why) return why;
    bool stopped = false;
    int end = 0;
    for (pid_t done; (done = waitpid(child, &end, WNOHANG)) != child;) {
        if (done < 0 && errno != EINTR) return EIO;
        if (!stopped && [f isStopped:request_id]) {
            stopped = true;
            kill(child, SIGTERM);
        }
        usleep(10000);
    }
    return stopped ? ECANCELED : end == 0 ? 0 : EIO;
}
// Packs what is in the folder `from`, or `from` itself with its name if `whole`, into an archive at a path where
// nothing is. 0, or why not.
int32_t files_pack(uint64_t handle, uint64_t request_id, const uint8_t *from, size_t from_length, bool whole,
                   const uint8_t *to, size_t to_length) {
    @autoreleasepool {
        MisoFiles *f = files_of(handle);
        NSString *a = text_of(from, from_length), *b = text_of(to, to_length);
        OpenItem x, y;
        int why = open_both_items(f, a.UTF8String, &x, b.UTF8String, &y, false), out = -1, inside = -1;
        if (why) return why;
        // `ditto` would wait for ever to read a pipe.
        why = walk(f, &x, a.UTF8String, false, ^(const Visit *v) {
            if ([f isStopped:request_id]) return ECANCELED;
            return v->what == WALK_ITEM && !S_ISREG(v->it->st_mode) && !S_ISLNK(v->it->st_mode) ? ENOTSUP : 0;
        });
        if (!why && !whole) why = open_at(x.folder, x.name, &x.it, &inside);
        if (!why && (out = openat(y.folder, y.name, O_CREAT | O_EXCL | O_WRONLY | O_NOFOLLOW | O_CLOEXEC, 0666)) < 0) why = errno;
        if (!why) {
            NSString *name = [@"./" stringByAppendingString:@(x.name)];
            char *one[] = {"ditto", "-c", "-k", "--sequesterRsrc", "--keepParent", (char *)name.UTF8String, "-", NULL};
            char *all[] = {"ditto", "-c", "-k", "--sequesterRsrc", ".", "-", NULL};
            // With a file, that word would put the name of the folder around it into the archive.
            char *file[] = {"ditto", "-c", "-k", "--sequesterRsrc", (char *)name.UTF8String, "-", NULL};
            char *const *words = !whole ? all : S_ISDIR(x.it.st_mode) ? one : file;
            why = run_ditto(f, request_id, whole ? x.folder : inside, out, words);
        }
        // Something else that took its name meanwhile isn't what was asked for.
        if (!why && !is_same_item(&x)) why = ESTALE;
        if (inside >= 0) close(inside);
        if (out >= 0) close(out);
        close_item(&x);
        close_item(&y);
        return why;
    }
}

// Deletes for good: one name in an open folder, and all below it. It never goes through a link or to another disk.
// The numbers of `deletion.blood`.
enum { DELETE_CONFIRMED, DELETE_IN_TRASH, DELETE_TEMPORARY, DELETE_MOVED };
typedef struct {
    MisoFiles *files;
    uint64_t request_id, how;
    dev_t disk;
    // Whether the disk makes up its numbers, and whether its dates are good to the last bit.
    bool made_up, exact;
} Removal;
// Of something moved, `copies` is the open folder where its copy has the name `copied`, else -1. Only what is the same
// there goes: whatever changed or came since stays.
static int remove_at(Removal *r, int folder, const char *name, const char *path, int copies, const char *copied);
// Removes what is in an open folder. 0, or the first thing that went wrong.
static int remove_inside(Removal *r, int folder, const char *path, int copies) {
    // The names first: a folder that loses files while it is read can skip some. "._name" is after "name", which takes
    // it along on some disks.
    NSMutableArray<NSData *> *names = [NSMutableArray new];
    int first = names_in(folder, names);
    for (NSData *one in names) {
        @autoreleasepool {
            char below[PATH_MAX];
            const char *text = one.bytes;
            int why = snprintf(below, sizeof below, "%s/%s", path, text) < (int)sizeof below
                          ? remove_at(r, folder, text, below, copies, text) : ENAMETOOLONG;
            // It is gone, whoever did it.
            if (why == ENOENT) continue;
            if (why && !first) first = why;
            if (why == ECANCELED) break;
        }
    }
    return first;
}
static int remove_at(Removal *r, int folder, const char *name, const char *path, int copies, const char *copied) {
    if ([r->files isStopped:r->request_id]) return ECANCELED;
    struct stat it;
    if (fstatat(folder, name, &it, AT_SYMLINK_NOFOLLOW) != 0) return errno;
    if (it.st_dev != r->disk) return EXDEV;
    bool is_folder = S_ISDIR(it.st_mode), changed = false;
    if (r->how == DELETE_MOVED) {
        if (!is_same(folder, name, &it, copies, copied)) return ESTALE;
        int state = state_of(r->files, r->request_id, path, &it, r->made_up, r->exact);
        if (state == UNSURE && S_ISREG(it.st_mode)) {
            struct stat now;
            int why = compare(r->files, r->request_id, folder, name, &it, copies, copied);
            if (why) return why;
            if (fstatat(folder, name, &now, AT_SYMLINK_NOFOLLOW) != 0) return errno;
            bool same = now.st_ino == it.st_ino && now.st_size == it.st_size &&
                        labs(now.st_mtimespec.tv_sec - it.st_mtimespec.tv_sec) <= 2 &&
                        labs(now.st_ctimespec.tv_sec - it.st_ctimespec.tv_sec) <= 2;
            if (!same) return ESTALE;
        } else if (state == UNSURE && compare(r->files, r->request_id, folder, name, &it, copies, copied) != 0) state = CHANGED;
        changed = state == CHANGED;
        // What is in a changed folder is looked at one by one.
        if (changed && !is_folder) return ESTALE;
    }
    int own;
    if (r->how == DELETE_TEMPORARY && open_at(folder, name, &it, &own) == 0) {
        strip_rules(own);
        close(own);
    }
    // Locked things inside go with what they are in. The person agreed to all of it.
    bool locked = it.st_flags & LOCKS;
    if (locked) flags_at(folder, name, it.st_flags & ~(uint32_t)LOCKS);
    int first = 0;
    if (!is_folder) {
        int file = it.st_nlink > 1 && S_ISREG(it.st_mode) ? openat(folder, name, O_EVTONLY | O_NOFOLLOW | O_CLOEXEC) : -1;
        first = unlinkat(folder, name, 0) == 0 ? 0 : errno;
        if (file >= 0) {
            // It lives on under its other names, as locked as it was.
            if (!first && locked) fchflags(file, it.st_flags);
            if (!first && r->how == DELETE_MOVED) forget_name(r->files, r->request_id, &it, file, r->made_up);
            close(file);
        }
    } else {
        int inside = openat(folder, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC), beside = -1;
        if (inside < 0) first = errno;
        else if (copies >= 0 && (beside = openat(copies, copied, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)) < 0) {
            first = errno;
            close(inside);
        }
        else {
            // Nothing can go from a read-only folder.
            bool opens = it.st_uid == geteuid() && (it.st_mode & S_IRWXU) != S_IRWXU &&
                         fchmod(inside, it.st_mode | S_IRWXU) == 0;
            first = remove_inside(r, inside, path, beside);
            if (!first && changed) first = ESTALE;
            if (!first && unlinkat(folder, name, AT_REMOVEDIR) != 0) first = errno;
            if (first && opens) fchmod(inside, it.st_mode & ALLPERMS);
            close(inside);
            if (beside >= 0) close(beside);
        }
    }
    // What stays is as it was.
    if (first && locked) flags_at(folder, name, it.st_flags);
    return first;
}
// `deletion.blood` says what may be given to this. 0, or the first thing that went wrong: the rest is gone. `id` is the
// disk and the file that it has to be, or nothing for any. No folder on the way may be a link.
int32_t files_remove(uint64_t handle, uint64_t request_id, uint64_t how, const uint8_t *path, size_t length,
                     const uint8_t *copy, size_t copy_length, const FileIdentity *id, size_t count) {
    @autoreleasepool {
        NSString *at = text_of(path, length), *other = text_of(copy, copy_length);
        if (disk_wanted(&id, count) || how > DELETE_MOVED || (how == DELETE_MOVED) != (other.length > 0)) return EINVAL;
        MisoFiles *f = files_of(handle);
        if (f->forbids_deletion && how != DELETE_TEMPORARY) return EPERM;
        OpenItem h, beside = {.folder = -1};
        struct stat parent;
        struct statfs volume;
        int why = open_item(f, at.UTF8String, &h);
        if (why) return why;
        bool made_up = item_has_made_up_ids(&h);
        if (how == DELETE_TEMPORARY && !item_is_ours(h.name)) why = EPERM;
        if (id && (id->volume != (uint64_t)(uint32_t)h.it.st_dev || id->number != number_of(&h.it, made_up))) why = ESTALE;
        if (why == 0 && (fstat(h.folder, &parent) != 0 || fstatfs(h.folder, &volume) != 0)) why = errno;
        // The app and the person need it, also if it was named in an alert.
        if (why == 0 && sandbox_is_immovable(f, &h.it)) why = EPERM;
        // Not a disk that is mounted there.
        if (why == 0 && parent.st_dev != h.it.st_dev) why = EXDEV;
        // A Trash of somebody else is not for us to empty.
        if (why == 0 && how == DELETE_IN_TRASH && parent.st_uid != geteuid()) why = EPERM;
        if (why == 0 && how == DELETE_MOVED) why = open_item(f, other.UTF8String, &beside);
        if (why == 0) {
            Removal r = {f, request_id, how, h.it.st_dev, made_up, strcmp(volume.f_fstypename, "apfs") == 0};
            why = remove_at(&r, h.folder, h.name, at.UTF8String, beside.folder, beside.folder < 0 ? NULL : beside.name);
        }
        close_item(&beside);
        close_item(&h);
        return why;
    }
}
