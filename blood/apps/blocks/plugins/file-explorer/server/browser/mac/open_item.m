// Something under a name in a folder that is held open. A path is walked once, and from then on nobody can lead a job
// elsewhere by putting a link in the place of a folder.
#include "files.h"
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <string.h>
#include <sys/attr.h>
#include <sys/mount.h>
#include <unistd.h>

// Whether what is there is a part of its folder. "..", or a disk that is mounted there, can be outside.
typedef bool (*Rule)(MisoFiles *f, int file);
static int check_own(MisoFiles *f, const OpenItem *h, Rule rule) {
    struct stat around;
    if (!S_ISDIR(h->it.st_mode) || fstat(h->folder, &around) != 0) return 0;
    if (around.st_dev == h->it.st_dev && strcmp(h->name, "..") != 0) return 0;
    // To open a disk could make macOS ask the person, and all of them are shown.
    if (f->is_user_home && rule == sandbox_can_read) return 0;
    int own = openat(h->folder, h->name, O_EVTONLY | O_DIRECTORY | O_CLOEXEC);
    if (own < 0) return refused(errno);
    bool is_inside = rule(f, own);
    close(own);
    return is_inside ? 0 : EPERM;
}
static int open_item_with(MisoFiles *f, const char *path, int links, Rule rule, OpenItem *h) {
    char around[PATH_MAX];
    const char *name = strrchr(path, '/');
    *h = (OpenItem){.folder = -1, .name = name && name[1] ? name + 1 : "."};
    if (path[0] != '/') return EINVAL;
    size_t size = !name[1] ? strlen(path) : name == path ? 1 : (size_t)(name - path);
    if (size >= sizeof around) return ENAMETOOLONG;
    memcpy(around, path, size);
    around[size] = 0;
    h->folder = open(around, O_SEARCH | O_DIRECTORY | O_CLOEXEC | links);
    // Nobody learns whether something is outside.
    if (h->folder < 0) {
        int why = errno;
        return why == ELOOP ? ELOOP : sandbox_check_path(f, path) ?: why == EPERM ? REFUSED : ENOENT;
    }
    if (rule(f, h->folder)) return 0;
    close_item(h);
    // The top of what is inside is in a folder outside, so it is held itself. `sandbox_is_immovable` keeps it from going away.
    h->folder = open(path, O_SEARCH | O_DIRECTORY | O_CLOEXEC | (links ? links : O_NOFOLLOW));
    h->name = ".";
    if (h->folder >= 0 && rule(f, h->folder)) return 0;
    close_item(h);
    return EPERM;
}
int open_free_place(MisoFiles *f, const char *path, OpenItem *h) {
    return open_item_with(f, path, O_NOFOLLOW_ANY, sandbox_contains, h);
}
static int stat_item(MisoFiles *f, OpenItem *h, Rule rule) {
    int why = fstatat(h->folder, h->name, &h->it, AT_SYMLINK_NOFOLLOW) == 0 ? check_own(f, h, rule) : errno;
    if (why) close_item(h);
    return why;
}
int open_item(MisoFiles *f, const char *path, OpenItem *h) {
    return open_free_place(f, path, h) ?: stat_item(f, h, sandbox_contains);
}
int open_item_through_links(MisoFiles *f, const char *path, OpenItem *h) {
    return open_item_with(f, path, 0, sandbox_contains, h) ?: stat_item(f, h, sandbox_contains);
}
int open_item_to_read(MisoFiles *f, const char *path, OpenItem *h) {
    return open_item_with(f, path, 0, sandbox_can_read, h) ?: stat_item(f, h, sandbox_can_read);
}
void close_item(OpenItem *h) {
    if (h->folder >= 0) close(h->folder);
    h->folder = -1;
}
bool is_same_item(const OpenItem *h) {
    struct stat now;
    return fstatat(h->folder, h->name, &now, AT_SYMLINK_NOFOLLOW) == 0 && now.st_dev == h->it.st_dev &&
           now.st_ino == h->it.st_ino && (now.st_mode & S_IFMT) == (h->it.st_mode & S_IFMT);
}
int open_at(int folder, const char *name, const struct stat *it, int *file) {
    struct stat own;
    *file = openat(folder, name, O_RDONLY | O_SYMLINK | O_CLOEXEC | O_NONBLOCK);
    if (*file < 0) return errno;
    if (!it || (fstat(*file, &own) == 0 && own.st_dev == it->st_dev && own.st_ino == it->st_ino)) return 0;
    close(*file);
    *file = -1;
    return ESTALE;
}
bool item_has_made_up_ids(const OpenItem *h) {
    struct statfs volume;
    struct stat around;
    if (fstat(h->folder, &around) == 0 && around.st_dev != h->it.st_dev) {
        // The top of a disk that is mounted there.
        int own = openat(h->folder, h->name, O_EVTONLY | O_DIRECTORY | O_CLOEXEC);
        bool made_up = own >= 0 && fstatfs(own, &volume) == 0 && disk_makes_up(&volume);
        if (own >= 0) close(own);
        return made_up;
    }
    return fstatfs(h->folder, &volume) == 0 && disk_makes_up(&volume);
}
int flags_at(int folder, const char *name, uint32_t flags) {
    struct attrlist what = {.bitmapcount = ATTR_BIT_MAP_COUNT, .commonattr = ATTR_CMN_FLAGS};
    return setattrlistat(folder, name, &what, &flags, sizeof flags, FSOPT_NOFOLLOW) == 0 ? 0 : errno;
}

int names_in(int folder, NSMutableArray<NSData *> *names) {
    int listing = openat(folder, ".", O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    DIR *all = listing >= 0 ? fdopendir(listing) : NULL;
    if (!all) {
        int why = errno;
        if (listing >= 0) close(listing);
        return why;
    }
    NSMutableArray<NSData *> *seconds = [NSMutableArray new];
    errno = 0;
    for (struct dirent *e; (e = readdir(all)); errno = 0) {
        if (strcmp(e->d_name, ".") == 0 || strcmp(e->d_name, "..") == 0) continue;
        [strncmp(e->d_name, "._", 2) == 0 ? seconds : names addObject:[NSData dataWithBytes:e->d_name
                                                                                    length:strlen(e->d_name) + 1]];
    }
    int why = errno;
    closedir(all);
    [names addObjectsFromArray:seconds];
    return why;
}

typedef int (^Visitor)(const Visit *);
static int walk_at(MisoFiles *f, Visit v, dev_t around, bool stays, Visitor visit) {
    struct stat it;
    v.it = &it;
    v.what = WALK_BAD;
    if (fstatat(v.folder, v.name, &it, AT_SYMLINK_NOFOLLOW) != 0) {
        v.why = errno;
        v.it = NULL;
        return visit(&v);
    }
    if (!S_ISDIR(it.st_mode)) {
        v.what = WALK_ITEM;
        return visit(&v);
    }
    bool other = it.st_dev != around;
    if (other && stays) return 0;
    v.file = openat(v.folder, v.name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (v.file < 0) {
        v.why = errno;
        return visit(&v);
    }
    int why = fstat(v.file, &it) != 0 ? errno : (other || it.st_dev != around) && !sandbox_contains(f, v.file) ? EPERM : 0;
    v.what = WALK_IN;
    if (!why) why = visit(&v);
    if (why) {
        close(v.file);
        return why == WALK_SKIP ? 0 : why;
    }
    NSMutableArray<NSData *> *names = [NSMutableArray new];
    int unread = names_in(v.file, names);
    for (NSData *one in names) {
        @autoreleasepool {
            char below[PATH_MAX];
            Visit next = {.folder = v.file, .name = one.bytes, .path = below, .file = -1, .level = v.level + 1};
            if (snprintf(below, sizeof below, "%s/%s", v.path, next.name) >= (int)sizeof below) {
                next.what = WALK_BAD;
                next.why = ENAMETOOLONG;
                why = visit(&next);
            } else why = walk_at(f, next, it.st_dev, stays, visit);
        }
        if (why) break;
    }
    if (!why && unread) {
        v.what = WALK_BAD;
        v.why = unread;
        why = visit(&v);
    }
    v.what = WALK_OUT;
    if (!why) why = visit(&v);
    close(v.file);
    return why;
}
int walk(MisoFiles *f, const OpenItem *top, const char *path, bool stays, Visitor visit) {
    Visit v = {.folder = top->folder, .name = top->name, .path = path, .file = -1};
    return walk_at(f, v, top->it.st_dev, stays, visit);
}
