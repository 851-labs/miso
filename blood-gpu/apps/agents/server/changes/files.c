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
#include <sys/stat.h>
#include <unistd.h>

// As `Look` in changes.blood has them.
enum { NOTHING = 0, PLAIN = 1, PROGRAM = 2, LINK = 3, OTHER = 4 };
// Below zero it is an errno.
enum { DONE = 0, CHANGED = 1, OUTSIDE = 2, LEFT = 3 };

typedef struct {
    int look;
    uint8_t id[CC_SHA1_DIGEST_LENGTH];
} State;

static State state_of(int32_t look, const uint8_t *id) {
    State s = {.look = look};
    if (look != NOTHING) memcpy(s.id, id, sizeof s.id);
    return s;
}
static bool same(State a, State b) {
    return a.look == b.look && (a.look == NOTHING || (a.look != OTHER && memcmp(a.id, b.id, sizeof a.id) == 0));
}

// The folder that `path` is in, and the name there. -1 with ENOENT if a folder is missing, and with ELOOP if one is
// something else.
static int parent(int root, const char *path, bool makes, char name[NAME_MAX + 1]) {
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
        int how = O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC;
        int next = openat(at, name, how);
        if (next < 0 && errno == ENOENT && makes && (mkdirat(at, name, 0777) == 0 || errno == EEXIST)) {
            next = openat(at, name, how);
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
        free(room);
        close(fd);
        if (n < 0) return why ? -why : -EIO;
        // It grew or shrank meanwhile, so it is no state that anybody knows.
        out->look = all == (uint64_t)s.st_size ? (s.st_mode & S_IXUSR ? PROGRAM : PLAIN) : OTHER;
    } else {
        out->look = OTHER;
        return 0;
    }
    CC_SHA1_Final(out->id, &hash);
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
    return open(path, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
}
static bool text_of(const uint8_t *from, uint64_t len, char to[PATH_MAX]) {
    if (len == 0 || len >= PATH_MAX || memchr(from, 0, len)) return false;
    memcpy(to, from, len);
    to[len] = 0;
    return true;
}

// `id` gets 20 bytes, and `look` the kind of what is at `path` in the folder `root`.
int32_t agents_file_look(const uint8_t *root, uint64_t root_len, const uint8_t *path, uint64_t path_len, uint32_t *look,
                         uint64_t look_len, uint8_t *id, uint64_t id_len) {
    char whole[PATH_MAX], name[NAME_MAX + 1];
    State s = {0};
    if (look_len < 1 || id_len < sizeof s.id || !text_of(path, path_len, whole)) return -EINVAL;
    int top = root_of(root, root_len);
    if (top < 0) return -errno;
    int dir = parent(top, whole, false, name);
    int why = dir < 0 ? errno : 0;
    close(top);
    int32_t r = DONE;
    if (dir >= 0) {
        r = look_at(dir, name, &s);
        close(dir);
    } else if (why == ELOOP) {
        r = OUTSIDE;
    } else if (why != ENOENT) {
        r = -why;
    }
    look[0] = (uint32_t)s.look;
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
// Writes the new file beside the old one, with the rights and the tags that the old one has.
static int put_beside(int dir, const char *name, const char *part, int look, const uint8_t *data, uint64_t len) {
    if (look == LINK) {
        char to[PATH_MAX];
        if (!text_of(data, len, to)) return -EINVAL;
        return symlinkat(to, dir, part) == 0 ? 0 : -errno;
    }
    int fd = openat(dir, part, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0666);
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
    mode = look == PROGRAM ? mode | S_IXUSR | (mode & 0044) >> 2 : mode & ~0111;
    int r = write_all(fd, data, len) == 0 && fchmod(fd, mode) == 0 && fsync(fd) == 0 ? 0 : -errno;
    close(fd);
    if (r != 0) unlinkat(dir, part, 0);
    return r;
}

// Folders that nothing is in any more go too, as git does it.
static void tidy(int top, char *path) {
    char *cut, name[NAME_MAX + 1];
    while ((cut = strrchr(path, '/'))) {
        *cut = 0;
        int dir = parent(top, path, false, name);
        if (dir < 0) return;
        int gone = unlinkat(dir, name, AT_REMOVEDIR);
        close(dir);
        if (gone != 0) return;
    }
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
    if (r == 0 && same(was, from)) return unlinkat(dir, part, 0) == 0 ? DONE : -errno;
    if (renameatx_np(dir, part, dir, name, how) != 0) return LEFT;
    if (to.look != NOTHING) unlinkat(dir, part, 0);
    return r != 0 ? r : CHANGED;
}

// Puts `data` in the place of what is at `path`, if that is still `from`. `part` is a name that nothing there has, for
// the moment in between.
int32_t agents_file_put(const uint8_t *root, uint64_t root_len, const uint8_t *path, uint64_t path_len,
                        const uint8_t *part, uint64_t part_len, uint32_t from_look, const uint8_t *from_id,
                        uint64_t from_len, uint32_t to_look, const uint8_t *data, uint64_t len) {
    char whole[PATH_MAX], beside[PATH_MAX], name[NAME_MAX + 1];
    if (from_len < CC_SHA1_DIGEST_LENGTH || !text_of(path, path_len, whole) || !text_of(part, part_len, beside)) {
        return -EINVAL;
    }
    if (strchr(beside, '/') || from_look > LINK || to_look > LINK) return -EINVAL;
    State from = state_of((int32_t)from_look, from_id), to = {.look = (int)to_look}, now;
    int top = root_of(root, root_len);
    if (top < 0) return -errno;
    int dir = parent(top, whole, to.look != NOTHING && from.look == NOTHING, name);
    if (dir < 0) {
        int why = errno;
        close(top);
        return why == ELOOP ? OUTSIDE : why == ENOENT ? CHANGED : -why;
    }
    int r = look_at(dir, name, &now);
    if (r == 0 && !same(now, from)) r = CHANGED;
    if (r == 0 && to.look != NOTHING) r = put_beside(dir, name, beside, to.look, data, len);
    if (r == 0) r = exchange(dir, name, beside, from, to);
    if (r == 0) (void)fsync(dir);
    close(dir);
    if (r == 0 && to.look == NOTHING) tidy(top, whole);
    close(top);
    return r;
}

// Clears away what `agents_file_put` left when it was ended in the middle, for the same words. LEFT means that
// something is in `part` that nobody knows, and stays there.
int32_t agents_file_settle(const uint8_t *root, uint64_t root_len, const uint8_t *path, uint64_t path_len,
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
    int dir = parent(top, whole, false, name);
    int why = errno;
    close(top);
    // Without the folder nothing is left in it.
    if (dir < 0) return why == ENOENT || why == ELOOP ? DONE : -why;
    int r = look_at(dir, beside, &aside);
    if (r == 0) r = look_at(dir, name, &now);
    if (r == 0 && aside.look != NOTHING) {
        // The old one, which is kept elsewhere, or the new one before it was in its place.
        bool known = same(aside, from) || same(aside, to);
        // Half of the new one.
        bool half = same(now, from) && to.look != NOTHING;
        if (known || half) {
            r = unlinkat(dir, beside, 0) == 0 ? DONE : -errno;
        } else if (same(now, to)) {
            // Somebody had written to the old one, and it never got back.
            unsigned how = to.look == NOTHING ? RENAME_EXCL : RENAME_SWAP;
            r = renameatx_np(dir, beside, dir, name, how) == 0 ? DONE : LEFT;
            if (r == DONE && to.look != NOTHING) unlinkat(dir, beside, 0);
        } else {
            r = LEFT;
        }
    }
    close(dir);
    return r;
}
