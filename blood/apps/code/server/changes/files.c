// One file of a project at a time: what is there now, and putting something else in its place. No path leads out of the
// project here: each folder on the way is opened by itself, and a link among them ends it. What is taken away is looked
// at once more after it was, since a program could have written to it a moment before, and goes back if it was.
#include <CommonCrypto/CommonDigest.h>
#include <copyfile.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/attr.h>
#include <sys/stat.h>
#include <unistd.h>

// As `FileType` in changes.blood has them.
enum { NOTHING = 0, PLAIN = 1, EXECUTABLE = 2, LINK = 3, OTHER = 4 };
// Below zero it is an errno.
enum { DONE = 0, NOT_AS_EXPECTED = 1, OUTSIDE_PROJECT = 2, CHANGED_MEANWHILE = 3 };

// The same as in `undo.blood`, field by field.
typedef struct FileLook {
    uint32_t file_type;
    uint32_t has_other_case;
} FileLook;
_Static_assert(sizeof(FileLook) == 8, "FileLook: size");
_Static_assert(_Alignof(FileLook) == 4, "FileLook: align");
_Static_assert(offsetof(FileLook, file_type) == 0, "FileLook.file_type: offset");
_Static_assert(offsetof(FileLook, has_other_case) == 4, "FileLook.has_other_case: offset");
typedef struct NewFile {
    uint32_t file_type;
    uint32_t permissions;
    uint32_t should_remove_empty_folders;
} NewFile;
_Static_assert(sizeof(NewFile) == 12, "NewFile: size");
_Static_assert(_Alignof(NewFile) == 4, "NewFile: align");
_Static_assert(offsetof(NewFile, file_type) == 0, "NewFile.file_type: offset");
_Static_assert(offsetof(NewFile, permissions) == 4, "NewFile.permissions: offset");
_Static_assert(offsetof(NewFile, should_remove_empty_folders) == 8, "NewFile.should_remove_empty_folders: offset");

typedef struct {
    int type;
    uint8_t id[CC_SHA1_DIGEST_LENGTH];
    // As it was when its bytes had been read.
    struct stat stat_when_read;
} FileState;

static FileState make_state(int32_t type, const uint8_t *id) {
    FileState s = {.type = type};
    if (type != NOTHING) memcpy(s.id, id, sizeof s.id);
    return s;
}
static bool is_same_state(FileState a, FileState b) {
    return a.type == b.type && (a.type == NOTHING || (a.type != OTHER && memcmp(a.id, b.id, sizeof a.id) == 0));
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
static int open_parent(int root, const char *path, size_t *made, bool *alias, char name[NAME_MAX + 1]) {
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
static void begin_blob_hash(CC_SHA1_CTX *hash, uint64_t size) {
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
static int inspect_file(int dir, const char *name, FileState *out) {
    struct stat s;
    memset(out, 0, sizeof *out);
    if (fstatat(dir, name, &s, AT_SYMLINK_NOFOLLOW) != 0) return errno == ENOENT ? 0 : -errno;
    CC_SHA1_CTX hash;
    if (S_ISLNK(s.st_mode)) {
        char to[PATH_MAX];
        ssize_t n = readlinkat(dir, name, to, sizeof to);
        if (n < 0) return -errno;
        begin_blob_hash(&hash, (uint64_t)n);
        CC_SHA1_Update(&hash, to, (CC_LONG)n);
        out->type = LINK;
    } else if (S_ISREG(s.st_mode)) {
        int fd = openat(dir, name, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
        if (fd < 0) return -errno;
        uint8_t *room = malloc(1 << 20);
        uint64_t all = 0;
        ssize_t n = room ? 0 : -1;
        if (room && fstat(fd, &s) == 0 && S_ISREG(s.st_mode)) {
            begin_blob_hash(&hash, (uint64_t)s.st_size);
            while ((n = read(fd, room, 1 << 20)) > 0) {
                CC_SHA1_Update(&hash, room, (CC_LONG)n);
                all += (uint64_t)n;
            }
        }
        int why = errno;
        struct stat now;
        bool is_unchanged = fstat(fd, &now) == 0 && is_untouched(&s, &now);
        free(room);
        close(fd);
        if (n < 0) return why ? -why : -EIO;
        // Somebody wrote to it meanwhile, so it is no state that anybody knows.
        out->type = is_unchanged && all == (uint64_t)s.st_size ? (s.st_mode & S_IXUSR ? EXECUTABLE : PLAIN) : OTHER;
    } else {
        out->type = OTHER;
        return 0;
    }
    CC_SHA1_Final(out->id, &hash);
    out->stat_when_read = s;
    return 0;
}

static int open_root(const uint8_t *root, uint64_t len) {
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
static bool copy_path(const uint8_t *from, uint64_t len, char to[PATH_MAX]) {
    if (len == 0 || len >= PATH_MAX || memchr(from, 0, len)) return false;
    memcpy(to, from, len);
    to[len] = 0;
    return true;
}

// `id` gets 20 bytes, and `look` the kind of what is at `path` in the folder `root`, and 1 if a name on the way has
// letters of another case there.
int32_t miso_code_file_inspect(const uint8_t *root, uint64_t root_len, const uint8_t *path, uint64_t path_len,
                               FileLook *look, uint64_t look_len, uint8_t *id, uint64_t id_len) {
    char full_path[PATH_MAX], name[NAME_MAX + 1];
    FileState s = {0};
    if (look_len < 1 || id_len < sizeof s.id || !copy_path(path, path_len, full_path)) return -EINVAL;
    int top = open_root(root, root_len);
    if (top < 0) return -errno;
    bool alias = false;
    int dir = open_parent(top, full_path, NULL, &alias, name);
    int why = dir < 0 ? errno : 0;
    close(top);
    int32_t r = DONE;
    if (dir >= 0) {
        r = inspect_file(dir, name, &s);
        alias = alias || is_alias(dir, name);
        close(dir);
    } else if (why == ELOOP) {
        r = OUTSIDE_PROJECT;
    } else if (why != ENOENT) {
        r = -why;
    }
    *look = (FileLook){.file_type = (uint32_t)s.type, .has_other_case = alias};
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
// While it is written the new file has a name of its own, so that what is in `temporary` is always whole.
static bool partial_name(const char *temporary, char partial[NAME_MAX + 1]) {
    return snprintf(partial, NAME_MAX + 1, "%s-half", temporary) <= NAME_MAX;
}
// Writes the new file beside the old one, with the permissions and the tags that the old one has. `permissions` are
// those that it had itself, or zero.
static int write_temporary_file(int dir, const char *name, const char *temporary, int type, uint32_t permissions,
                                const uint8_t *data, uint64_t len) {
    if (type == LINK) {
        char to[PATH_MAX];
        if (!copy_path(data, len, to)) return -EINVAL;
        return symlinkat(to, dir, temporary) == 0 ? 0 : -errno;
    }
    char partial[NAME_MAX + 1];
    if (!partial_name(temporary, partial)) return -ENAMETOOLONG;
    int fd = openat(dir, partial, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, permissions ? 0600 : 0666);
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
    mode = permissions ? permissions & 0777 : type == EXECUTABLE ? mode | S_IXUSR | (mode & 0044) >> 2 : mode & ~0111;
    int r = write_all(fd, data, len) == 0 && fchmod(fd, mode) == 0 && fsync(fd) == 0 ? 0 : -errno;
    close(fd);
    if (r == 0 && renameatx_np(dir, partial, dir, temporary, RENAME_EXCL) != 0) r = -errno;
    if (r != 0) unlinkat(dir, partial, 0);
    return r;
}

// Folders that nothing is in any more go too, as git does it, but none whose path is shorter than `min_path_length`.
static void remove_empty_folders(int top, char *path, size_t min_path_length) {
    char *cut, name[NAME_MAX + 1];
    while ((cut = strrchr(path, '/'))) {
        *cut = 0;
        if (strlen(path) < min_path_length) return;
        int dir = open_parent(top, path, NULL, NULL, name);
        if (dir < 0) return;
        int gone = unlinkat(dir, name, AT_REMOVEDIR);
        close(dir);
        if (gone != 0) return;
    }
}

// Whether what was read there is still the same. Only the moment until it goes is left then.
static bool is_unchanged_since(int dir, const char *name, const FileState *was) {
    struct stat now;
    return fstatat(dir, name, &now, AT_SYMLINK_NOFOLLOW) == 0 && is_untouched(&was->stat_when_read, &now);
}
// Puts what is in `temporary` where it was, in the place of `to`. If somebody has written to that too, both stay.
static int swap_back(int dir, const char *name, const char *temporary, FileState to) {
    FileState now;
    if (to.type == NOTHING)
        return renameatx_np(dir, temporary, dir, name, RENAME_EXCL) == 0 ? NOT_AS_EXPECTED : CHANGED_MEANWHILE;
    if (inspect_file(dir, name, &now) != 0 || !is_same_state(now, to)) return CHANGED_MEANWHILE;
    if (renameatx_np(dir, temporary, dir, name, RENAME_SWAP) != 0) return CHANGED_MEANWHILE;
    if (inspect_file(dir, temporary, &now) != 0 || !is_same_state(now, to) || !is_unchanged_since(dir, temporary, &now))
        return CHANGED_MEANWHILE;
    unlinkat(dir, temporary, 0);
    return NOT_AS_EXPECTED;
}
static int swap_in(int dir, const char *name, const char *temporary, FileState from, FileState to) {
    FileState was;
    if (from.type == NOTHING) {
        if (renameatx_np(dir, temporary, dir, name, RENAME_EXCL) == 0) return DONE;
        int r = errno == EEXIST ? NOT_AS_EXPECTED : -errno;
        unlinkat(dir, temporary, 0);
        return r;
    }
    unsigned how = to.type == NOTHING ? RENAME_EXCL : RENAME_SWAP;
    int moved = to.type == NOTHING ? renameatx_np(dir, name, dir, temporary, how)
                                   : renameatx_np(dir, temporary, dir, name, how);
    if (moved != 0) {
        int r = errno == ENOENT ? NOT_AS_EXPECTED : -errno;
        if (to.type != NOTHING) unlinkat(dir, temporary, 0);
        return r;
    }
    // The old one is in `temporary` now, and nobody finds it there.
    int r = inspect_file(dir, temporary, &was);
    if (r == 0 && is_same_state(was, from) && is_unchanged_since(dir, temporary, &was))
        return unlinkat(dir, temporary, 0) == 0 ? DONE : CHANGED_MEANWHILE;
    return swap_back(dir, name, temporary, to);
}

// Puts `data` in the place of what is at `path`, if that is still `from`. `temporary` is a name that nothing there has,
// for the moment in between. `how` has the kind of the new one, its permissions or zero, and 1 if folders go that are
// empty then.
int32_t miso_code_file_replace(const uint8_t *root, uint64_t root_len, const uint8_t *path, uint64_t path_len,
                               const uint8_t *temporary, uint64_t temporary_len, uint32_t from_type,
                               const uint8_t *from_id, uint64_t from_len, const NewFile *new_file, uint64_t new_file_len,
                               const uint8_t *data, uint64_t len) {
    char full_path[PATH_MAX], temporary_name[PATH_MAX], name[NAME_MAX + 1];
    if (from_len < CC_SHA1_DIGEST_LENGTH || !copy_path(path, path_len, full_path) ||
        !copy_path(temporary, temporary_len, temporary_name)) {
        return -EINVAL;
    }
    if (strchr(temporary_name, '/') || from_type > LINK || new_file_len < 1 || new_file->file_type > LINK) return -EINVAL;
    FileState from = make_state((int32_t)from_type, from_id), to = {.type = (int)new_file->file_type}, now;
    int top = open_root(root, root_len);
    if (top < 0) return -errno;
    size_t made = 0;
    int dir = open_parent(top, full_path, to.type != NOTHING && from.type == NOTHING ? &made : NULL, NULL, name);
    if (dir < 0) {
        int why = errno;
        if (made) remove_empty_folders(top, full_path, made);
        close(top);
        return why == ELOOP ? OUTSIDE_PROJECT : why == ENOENT ? NOT_AS_EXPECTED : -why;
    }
    int r = inspect_file(dir, name, &now);
    if (r == 0 && !is_same_state(now, from)) r = NOT_AS_EXPECTED;
    if (r == 0 && to.type != NOTHING) r = write_temporary_file(dir, name, temporary_name, to.type, new_file->permissions, data, len);
    if (r == 0 && to.type != NOTHING) {
        // What came of the bytes, to know it again.
        FileState made;
        r = inspect_file(dir, temporary_name, &made);
        memcpy(to.id, made.id, sizeof to.id);
        if (r != 0) unlinkat(dir, temporary_name, 0);
    }
    if (r == 0) r = swap_in(dir, name, temporary_name, from, to);
    if (r == 0) (void)fsync(dir);
    close(dir);
    if (r == 0 && to.type == NOTHING && new_file->should_remove_empty_folders) remove_empty_folders(top, full_path, 0);
    // Nothing came into the folders that were made for it.
    if (r != 0 && made) remove_empty_folders(top, full_path, made);
    close(top);
    return r;
}

// Clears away what `miso_code_file_replace` left when it was ended in the middle, for the same words. CHANGED_MEANWHILE
// means that something is in `temporary` that nobody knows, and stays there.
int32_t miso_code_file_clean_up(const uint8_t *root, uint64_t root_len, const uint8_t *path, uint64_t path_len,
                                const uint8_t *temporary, uint64_t temporary_len, uint32_t from_type,
                                const uint8_t *from_id, uint64_t from_len, uint32_t to_type, const uint8_t *to_id,
                                uint64_t to_len) {
    char full_path[PATH_MAX], temporary_name[PATH_MAX], name[NAME_MAX + 1];
    if (from_len < CC_SHA1_DIGEST_LENGTH || to_len < CC_SHA1_DIGEST_LENGTH || !copy_path(path, path_len, full_path) ||
        !copy_path(temporary, temporary_len, temporary_name) || strchr(temporary_name, '/')) {
        return -EINVAL;
    }
    FileState from = make_state((int32_t)from_type, from_id), to = make_state((int32_t)to_type, to_id), now, aside;
    int top = open_root(root, root_len);
    if (top < 0) return -errno;
    int dir = open_parent(top, full_path, NULL, NULL, name);
    int why = errno;
    close(top);
    // Without the folder nothing is left in it.
    if (dir < 0) return why == ENOENT || why == ELOOP ? DONE : -why;
    char partial[NAME_MAX + 1];
    if (partial_name(temporary_name, partial)) unlinkat(dir, partial, 0);
    int r = inspect_file(dir, temporary_name, &aside);
    if (r == 0) r = inspect_file(dir, name, &now);
    if (r == 0 && aside.type != NOTHING) {
        // The old one, which is kept elsewhere, or the new one before it was in its place.
        if ((is_same_state(aside, from) || is_same_state(aside, to)) &&
            is_unchanged_since(dir, temporary_name, &aside)) {
            r = unlinkat(dir, temporary_name, 0) == 0 ? DONE : -errno;
        } else if (is_same_state(now, to)) {
            // Somebody had written to the old one, and it never got back.
            r = swap_back(dir, name, temporary_name, to) == CHANGED_MEANWHILE ? CHANGED_MEANWHILE : DONE;
        } else {
            r = CHANGED_MEANWHILE;
        }
    }
    close(dir);
    return r;
}
