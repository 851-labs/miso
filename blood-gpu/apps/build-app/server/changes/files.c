// One file of a project at a time: what is there now, and putting something else in its place. No path leads out of the
// project here: each folder on the way is opened by itself, and a link among them ends it. What is taken away is looked
// at once more after it was, since a program could have written to it a moment before, and goes back if it was.
#include <CommonCrypto/CommonDigest.h>
#include <copyfile.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/attr.h>
#include <sys/stat.h>
#include <unistd.h>

// As `Look` in changes.blood has them.
enum { NOTHING = 0, PLAIN = 1, PROGRAM = 2, LINK = 3, OTHER = 4 };
// Below zero it is an errno.
enum { DONE = 0, CHANGED = 1, OUTSIDE = 2, LEFT = 3 };

typedef struct {
    int look;
    uint8_t id[CC_SHA1_DIGEST_LENGTH];
    // As it was when its bytes had been read.
    struct stat then;
} State;

static State state_of(int32_t look, const uint8_t *id) {
    State s = {.look = look};
    if (look != NOTHING) memcpy(s.id, id, sizeof s.id);
    return s;
}
static bool same(State a, State b) {
    return a.look == b.look && (a.look == NOTHING || (a.look != OTHER && memcmp(a.id, b.id, sizeof a.id) == 0));
}

// Whether the disk has `name` in letters of another case. It finds a file by any of them.
static bool is_alias(int dir, const char *name) {
    struct attrlist want = {.bitmapcount = ATTR_BIT_MAP_COUNT, .commonattr = ATTR_CMN_NAME};
    struct {
        uint32_t len;
        attrreference_t at;
        char room[NAME_MAX * 3 + 1];
    } __attribute__((packed, aligned(4))) got;
    if (getattrlistat(dir, name, &want, &got, sizeof got, FSOPT_NOFOLLOW) != 0) return false;
    const char *real = (const char *)&got.at + got.at.attr_dataoffset;
    return strcmp(real, name) != 0 && strcasecmp(real, name) == 0;
}

// The folder that `path` is in, and the name there. -1 with ENOENT if a folder is missing, and with ELOOP if one is
// something else. With `made` it makes those that are missing, and says how long the path of the first one is.
static int parent(int root, const char *path, size_t *made, bool *alias, char name[NAME_MAX + 1]) {
    const char *start = path;
    int at = fcntl(root, F_DUPFD_CLOEXEC, 0);
    while (at >= 0) {
        const char *end = strchr(path, '/');
        size_t n = end ? (size_t)(end - path) : strlen(path);
        bool bad = n == 0 || (n == 1 && path[0] == '.') || (n == 2 && path[0] == '.' && path[1] == '.');
        // What git has of its own is nobody's change.
        bad = bad || (n == 4 && strncasecmp(path, ".git", 4) == 0);
        if (bad || n > NAME_MAX) {
            close(at);
            errno = bad ? ELOOP : ENAMETOOLONG;
            return -1;
        }
        memcpy(name, path, n);
        name[n] = 0;
        if (!end) return at;
        if (alias && is_alias(at, name)) *alias = true;
        int how = O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC;
        int next = openat(at, name, how);
        if (next < 0 && errno == ENOENT && made) {
            bool is_ours = mkdirat(at, name, 0777) == 0;
            if (is_ours && *made == 0) *made = (size_t)(end - start);
            if (is_ours || errno == EEXIST) next = openat(at, name, how);
        }
        int why = errno == ENOTDIR ? ELOOP : errno;
        close(at);
        at = next;
        errno = why;
        path = end + 1;
    }
    return -1;
}

// What git calls a file with these bytes.
static void begin(CC_SHA1_CTX *hash, uint64_t size) {
    char head[32];
    int n = snprintf(head, sizeof head, "blob %llu", (unsigned long long)size);
    CC_SHA1_Init(hash);
    CC_SHA1_Update(hash, head, (CC_LONG)n + 1);
}
static bool is_untouched(const struct stat *a, const struct stat *b) {
    return a->st_ino == b->st_ino && a->st_size == b->st_size && a->st_mtimespec.tv_sec == b->st_mtimespec.tv_sec &&
           a->st_mtimespec.tv_nsec == b->st_mtimespec.tv_nsec && a->st_ctimespec.tv_sec == b->st_ctimespec.tv_sec &&
           a->st_ctimespec.tv_nsec == b->st_ctimespec.tv_nsec;
}
static int look_at(int dir, const char *name, State *out) {
    struct stat s;
    memset(out, 0, sizeof *out);
    if (fstatat(dir, name, &s, AT_SYMLINK_NOFOLLOW) != 0) return errno == ENOENT ? 0 : -errno;
    CC_SHA1_CTX hash;
    if (S_ISLNK(s.st_mode)) {
        char to[PATH_MAX];
        ssize_t n = readlinkat(dir, name, to, sizeof to);
        if (n < 0) return -errno;
        begin(&hash, (uint64_t)n);
        CC_SHA1_Update(&hash, to, (CC_LONG)n);
        out->look = LINK;
    } else if (S_ISREG(s.st_mode)) {
        int fd = openat(dir, name, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
        if (fd < 0) return -errno;
        uint8_t *room = malloc(1 << 20);
        uint64_t all = 0;
        ssize_t n = room ? 0 : -1;
        if (room && fstat(fd, &s) == 0 && S_ISREG(s.st_mode)) {
            begin(&hash, (uint64_t)s.st_size);
            while ((n = read(fd, room, 1 << 20)) > 0) {
                CC_SHA1_Update(&hash, room, (CC_LONG)n);
                all += (uint64_t)n;
            }
        }
        int why = errno;
        struct stat now;
        bool rests = fstat(fd, &now) == 0 && is_untouched(&s, &now);
        free(room);
        close(fd);
        if (n < 0) return why ? -why : -EIO;
        // Somebody wrote to it meanwhile, so it is no state that anybody knows.
        out->look = rests && all == (uint64_t)s.st_size ? (s.st_mode & S_IXUSR ? PROGRAM : PLAIN) : OTHER;
    } else {
        out->look = OTHER;
        return 0;
    }
    CC_SHA1_Final(out->id, &hash);
    out->then = s;
    return 0;
}

static int root_of(const uint8_t *root, uint64_t len) {
    char path[PATH_MAX];
    if (len == 0 || len >= sizeof path) {
        errno = ENAMETOOLONG;
        return -1;
    }
    memcpy(path, root, len);
    path[len] = 0;
    // It has no link in it, so one that is there now leads to another folder.
    return open(path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW_ANY | O_CLOEXEC);
}
static bool text_of(const uint8_t *from, uint64_t len, char to[PATH_MAX]) {
    if (len == 0 || len >= PATH_MAX || memchr(from, 0, len)) return false;
    memcpy(to, from, len);
    to[len] = 0;
    return true;
}

// `id` gets 20 bytes, and `look` the kind of what is at `path` in the folder `root`. The second of `look` is 1 if a
// name on the way has letters of another case there.
int32_t build_app_file_look(const uint8_t *root, uint64_t root_len, const uint8_t *path, uint64_t path_len, uint32_t *look,
                         uint64_t look_len, uint8_t *id, uint64_t id_len) {
    char whole[PATH_MAX], name[NAME_MAX + 1];
    State s = {0};
    if (look_len < 2 || id_len < sizeof s.id || !text_of(path, path_len, whole)) return -EINVAL;
    int top = root_of(root, root_len);
    if (top < 0) return -errno;
    bool alias = false;
    int dir = parent(top, whole, NULL, &alias, name);
    int why = dir < 0 ? errno : 0;
    close(top);
    int32_t r = DONE;
    if (dir >= 0) {
        r = look_at(dir, name, &s);
        alias = alias || is_alias(dir, name);
        close(dir);
    } else if (why == ELOOP) {
        r = OUTSIDE;
    } else if (why != ENOENT) {
        r = -why;
    }
    look[0] = (uint32_t)s.look;
    look[1] = alias;
    memcpy(id, s.id, sizeof s.id);
    return r;
}

static int write_all(int fd, const uint8_t *data, uint64_t len) {
    while (len > 0) {
        ssize_t n = write(fd, data, len > 1 << 24 ? 1 << 24 : len);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) return -1;
        data += n;
        len -= (uint64_t)n;
    }
    return 0;
}
// While it is written the new file has a name of its own, so that what is in `part` is always whole.
static bool half_of(const char *part, char half[NAME_MAX + 1]) {
    return snprintf(half, NAME_MAX + 1, "%s-half", part) <= NAME_MAX;
}
// Writes the new file beside the old one, with the rights and the tags that the old one has. `rights` are those that it
// had itself, or zero.
static int put_beside(int dir, const char *name, const char *part, int look, uint32_t rights, const uint8_t *data,
                      uint64_t len) {
    if (look == LINK) {
        char to[PATH_MAX];
        if (!text_of(data, len, to)) return -EINVAL;
        return symlinkat(to, dir, part) == 0 ? 0 : -errno;
    }
    char half[NAME_MAX + 1];
    if (!half_of(part, half)) return -ENAMETOOLONG;
    int fd = openat(dir, half, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, rights ? 0600 : 0666);
    if (fd < 0) return -errno;
    struct stat s;
    mode_t mode = 0644;
    if (fstat(fd, &s) == 0) mode = s.st_mode & 0777;
    int old = openat(dir, name, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
    if (old >= 0) {
        if (fstat(old, &s) == 0 && S_ISREG(s.st_mode)) {
            mode = s.st_mode & 0777;
            // Tags and the like are nice to have. A disk without them has none to lose.
            (void)fcopyfile(old, fd, NULL, COPYFILE_XATTR | COPYFILE_ACL);
        }
        close(old);
    }
    mode = rights ? rights & 0777 : look == PROGRAM ? mode | S_IXUSR | (mode & 0044) >> 2 : mode & ~0111;
    int r = write_all(fd, data, len) == 0 && fchmod(fd, mode) == 0 && fsync(fd) == 0 ? 0 : -errno;
    close(fd);
    if (r == 0 && renameatx_np(dir, half, dir, part, RENAME_EXCL) != 0) r = -errno;
    if (r != 0) unlinkat(dir, half, 0);
    return r;
}

// Folders that nothing is in any more go too, as git does it, but none whose path is shorter than `least`.
static void tidy(int top, char *path, size_t least) {
    char *cut, name[NAME_MAX + 1];
    while ((cut = strrchr(path, '/'))) {
        *cut = 0;
        if (strlen(path) < least) return;
        int dir = parent(top, path, NULL, NULL, name);
        if (dir < 0) return;
        int gone = unlinkat(dir, name, AT_REMOVEDIR);
        close(dir);
        if (gone != 0) return;
    }
}

// Whether what was read there is still the same. Only the moment until it goes is left then.
static bool rests(int dir, const char *name, const State *was) {
    struct stat now;
    return fstatat(dir, name, &now, AT_SYMLINK_NOFOLLOW) == 0 && is_untouched(&was->then, &now);
}
// Puts what is in `part` where it was, in the place of `to`. If somebody has written to that too, both stay.
static int give_back(int dir, const char *name, const char *part, State to) {
    State now;
    if (to.look == NOTHING) return renameatx_np(dir, part, dir, name, RENAME_EXCL) == 0 ? CHANGED : LEFT;
    if (look_at(dir, name, &now) != 0 || !same(now, to)) return LEFT;
    if (renameatx_np(dir, part, dir, name, RENAME_SWAP) != 0) return LEFT;
    if (look_at(dir, part, &now) != 0 || !same(now, to) || !rests(dir, part, &now)) return LEFT;
    unlinkat(dir, part, 0);
    return CHANGED;
}
static int exchange(int dir, const char *name, const char *part, State from, State to) {
    State was;
    if (from.look == NOTHING) {
        if (renameatx_np(dir, part, dir, name, RENAME_EXCL) == 0) return DONE;
        int r = errno == EEXIST ? CHANGED : -errno;
        unlinkat(dir, part, 0);
        return r;
    }
    unsigned how = to.look == NOTHING ? RENAME_EXCL : RENAME_SWAP;
    int moved = to.look == NOTHING ? renameatx_np(dir, name, dir, part, how) : renameatx_np(dir, part, dir, name, how);
    if (moved != 0) {
        int r = errno == ENOENT ? CHANGED : -errno;
        if (to.look != NOTHING) unlinkat(dir, part, 0);
        return r;
    }
    // The old one is in `part` now, and nobody finds it there.
    int r = look_at(dir, part, &was);
    if (r == 0 && same(was, from) && rests(dir, part, &was)) return unlinkat(dir, part, 0) == 0 ? DONE : LEFT;
    return give_back(dir, name, part, to);
}

// Puts `data` in the place of what is at `path`, if that is still `from`. `part` is a name that nothing there has, for
// the moment in between. `how` has the kind of the new one, its rights or zero, and 1 if folders go that are empty then.
int32_t build_app_file_put(const uint8_t *root, uint64_t root_len, const uint8_t *path, uint64_t path_len,
                        const uint8_t *part, uint64_t part_len, uint32_t from_look, const uint8_t *from_id,
                        uint64_t from_len, const uint32_t *how, uint64_t how_len, const uint8_t *data, uint64_t len) {
    char whole[PATH_MAX], beside[PATH_MAX], name[NAME_MAX + 1];
    if (from_len < CC_SHA1_DIGEST_LENGTH || !text_of(path, path_len, whole) || !text_of(part, part_len, beside)) {
        return -EINVAL;
    }
    if (strchr(beside, '/') || from_look > LINK || how_len < 3 || how[0] > LINK) return -EINVAL;
    State from = state_of((int32_t)from_look, from_id), to = {.look = (int)how[0]}, now;
    int top = root_of(root, root_len);
    if (top < 0) return -errno;
    size_t made = 0;
    int dir = parent(top, whole, to.look != NOTHING && from.look == NOTHING ? &made : NULL, NULL, name);
    if (dir < 0) {
        int why = errno;
        if (made) tidy(top, whole, made);
        close(top);
        return why == ELOOP ? OUTSIDE : why == ENOENT ? CHANGED : -why;
    }
    int r = look_at(dir, name, &now);
    if (r == 0 && !same(now, from)) r = CHANGED;
    if (r == 0 && to.look != NOTHING) r = put_beside(dir, name, beside, to.look, how[1], data, len);
    if (r == 0 && to.look != NOTHING) {
        // What came of the bytes, to know it again.
        State made;
        r = look_at(dir, beside, &made);
        memcpy(to.id, made.id, sizeof to.id);
        if (r != 0) unlinkat(dir, beside, 0);
    }
    if (r == 0) r = exchange(dir, name, beside, from, to);
    if (r == 0) (void)fsync(dir);
    close(dir);
    if (r == 0 && to.look == NOTHING && how[2]) tidy(top, whole, 0);
    // Nothing came into the folders that were made for it.
    if (r != 0 && made) tidy(top, whole, made);
    close(top);
    return r;
}

// Clears away what `build_app_file_put` left when it was ended in the middle, for the same words. LEFT means that
// something is in `part` that nobody knows, and stays there.
int32_t build_app_file_settle(const uint8_t *root, uint64_t root_len, const uint8_t *path, uint64_t path_len,
                           const uint8_t *part, uint64_t part_len, uint32_t from_look, const uint8_t *from_id,
                           uint64_t from_len, uint32_t to_look, const uint8_t *to_id, uint64_t to_len) {
    char whole[PATH_MAX], beside[PATH_MAX], name[NAME_MAX + 1];
    if (from_len < CC_SHA1_DIGEST_LENGTH || to_len < CC_SHA1_DIGEST_LENGTH || !text_of(path, path_len, whole) ||
        !text_of(part, part_len, beside) || strchr(beside, '/')) {
        return -EINVAL;
    }
    State from = state_of((int32_t)from_look, from_id), to = state_of((int32_t)to_look, to_id), now, aside;
    int top = root_of(root, root_len);
    if (top < 0) return -errno;
    int dir = parent(top, whole, NULL, NULL, name);
    int why = errno;
    close(top);
    // Without the folder nothing is left in it.
    if (dir < 0) return why == ENOENT || why == ELOOP ? DONE : -why;
    char half[NAME_MAX + 1];
    if (half_of(beside, half)) unlinkat(dir, half, 0);
    int r = look_at(dir, beside, &aside);
    if (r == 0) r = look_at(dir, name, &now);
    if (r == 0 && aside.look != NOTHING) {
        // The old one, which is kept elsewhere, or the new one before it was in its place.
        if ((same(aside, from) || same(aside, to)) && rests(dir, beside, &aside)) {
            r = unlinkat(dir, beside, 0) == 0 ? DONE : -errno;
        } else if (same(now, to)) {
            // Somebody had written to the old one, and it never got back.
            r = give_back(dir, name, beside, to) == LEFT ? LEFT : DONE;
        } else {
            r = LEFT;
        }
    }
    close(dir);
    return r;
}
