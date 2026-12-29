// Changes of a disk for `disk.blood`, and hearing about them for `watch.blood`, with the calls of Linux.
#define _GNU_SOURCE
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <linux/fs.h>
#include <linux/openat2.h>
#include <poll.h>
#include <pthread.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/inotify.h>
#include <sys/ioctl.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <sys/xattr.h>
#include <time.h>
#include <unistd.h>

// Only macOS has pools to empty.
void *objc_autoreleasePoolPush(void) { return NULL; }
void objc_autoreleasePoolPop(void *pool) { (void)pool; }

static bool text_of(const uint8_t *path, size_t length, char to[PATH_MAX]) {
    if (length == 0 || length >= PATH_MAX || memchr(path, 0, length)) return false;
    memcpy(to, path, length);
    to[length] = 0;
    return true;
}

// Opens the folder that `path` is in, on a way without links. 0, or why not: also when it isn't the file `id`, unless
// that is NULL.
static int open_around(const char *path, const uint64_t *id, int *folder, struct stat *it) {
    char around[PATH_MAX];
    const char *name = strrchr(path, '/');
    *folder = -1;
    if (path[0] != '/' || !name[1]) return EINVAL;
    size_t n = name == path ? 1 : (size_t)(name - path);
    memcpy(around, path, n);
    around[n] = 0;
    struct open_how how = {.flags = O_PATH | O_DIRECTORY | O_CLOEXEC, .resolve = RESOLVE_NO_SYMLINKS};
    *folder = (int)syscall(SYS_openat2, AT_FDCWD, around, &how, sizeof how);
    if (*folder < 0) return errno;
    if (!it) return 0;
    if (fstatat(*folder, name + 1, it, AT_SYMLINK_NOFOLLOW) != 0) return errno;
    return !id || (id[0] == (uint64_t)it->st_dev && id[1] == (uint64_t)it->st_ino) ? 0 : ESTALE;
}
// A list with nothing in it means any file, and becomes NULL. A number of 0 is one that nobody knows.
static int wanted(const uint64_t **id, size_t count) {
    if (count == 0) *id = NULL;
    else if (count != 2) return EINVAL;
    else if ((*id)[1] == 0) return ESTALE;
    return 0;
}

// The volume and the number of what is at a path without links. 0, or why not.
int32_t disk_id(const uint8_t *path, size_t length, uint64_t *id, size_t count) {
    char file[PATH_MAX];
    int folder;
    struct stat it;
    if (!text_of(path, length, file) || count != 2) return EINVAL;
    int why = open_around(file, NULL, &folder, &it);
    if (why == 0) {
        id[0] = (uint64_t)it.st_dev;
        id[1] = (uint64_t)it.st_ino;
    }
    if (folder >= 0) close(folder);
    return why;
}

// Gives something another path, both without links in them. 0, or why not: EEXIST if there is something already, and
// ESTALE if it isn't the file `id`.
int32_t disk_rename(const uint8_t *from, size_t from_length, const uint8_t *to, size_t to_length, const uint64_t *id,
                    size_t count) {
    char a[PATH_MAX], b[PATH_MAX];
    if (!text_of(from, from_length, a) || !text_of(to, to_length, b)) return EINVAL;
    int why = wanted(&id, count);
    if (why) return why;
    int old = -1, new = -1;
    struct stat it;
    why = open_around(a, id, &old, &it);
    if (why == 0) why = open_around(b, NULL, &new, NULL);
    if (why == 0 && renameat2(old, strrchr(a, '/') + 1, new, strrchr(b, '/') + 1, RENAME_NOREPLACE) != 0) why = errno;
    if (old >= 0) close(old);
    if (new >= 0) close(new);
    return why;
}
// For tests of volumes that can't promise as much. Linux asks the system in one step.
int32_t disk_rename_held(const uint8_t *from, size_t from_length, const uint8_t *to, size_t to_length) {
    return disk_rename(from, from_length, to, to_length, NULL, 0);
}

// -1 says that the volume has no Trash.
int32_t disk_trash(const uint8_t *path, size_t length, const uint64_t *id, size_t ids, uint8_t *place, size_t room,
                   uint64_t *used, size_t count) {
    (void)path;
    (void)length;
    (void)id;
    (void)ids;
    (void)place;
    (void)room;
    if (count > 0) used[0] = 0;
    return -1;
}

static void copy_tags(const char *from, const char *to) {
    char names[4096], value[4096];
    ssize_t all = listxattr(from, names, sizeof names);
    for (char *name = names; all > 0 && name < names + all; name += strlen(name) + 1) {
        ssize_t n = getxattr(from, name, value, sizeof value);
        if (n >= 0) (void)setxattr(to, name, value, (size_t)n, 0);
    }
}
// Gives `to` the permissions and the extended attributes of `from`. 0, or what went wrong.
int32_t disk_copy_facts(const uint8_t *from, size_t from_length, const uint8_t *to, size_t to_length) {
    char a[PATH_MAX], b[PATH_MAX];
    struct stat it;
    if (!text_of(from, from_length, a) || !text_of(to, to_length, b)) return EINVAL;
    if (stat(a, &it) != 0 || chmod(b, it.st_mode & 07777) != 0) return errno;
    // Those of the system may not be ours to give.
    copy_tags(a, b);
    return 0;
}
// Where the disk can, both share their bytes until one of them changes.
int32_t disk_copy(const uint8_t *from, size_t from_length, const uint8_t *to, size_t to_length) {
    char a[PATH_MAX], b[PATH_MAX];
    struct stat it;
    if (!text_of(from, from_length, a) || !text_of(to, to_length, b)) return EINVAL;
    int in = open(a, O_RDONLY | O_CLOEXEC);
    if (in < 0) return errno;
    int why = fstat(in, &it) == 0 ? S_ISREG(it.st_mode) ? 0 : EINVAL : errno;
    int out = why ? -1 : open(b, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, it.st_mode & 0777);
    if (!why && out < 0) why = errno;
    if (!why && ioctl(out, FICLONE, in) != 0) {
        char *room = malloc(1 << 20);
        ssize_t n = room ? 0 : -1;
        while (room && (n = read(in, room, 1 << 20)) > 0) {
            for (ssize_t done = 0, now; done < n && !why; done += now) {
                now = write(out, room + done, (size_t)(n - done));
                if (now < 0) {
                    why = errno;
                    break;
                }
            }
            if (why) break;
        }
        if (n < 0 && !why) why = errno;
        free(room);
    }
    if (out >= 0) {
        close(out);
        if (why) unlink(b);
        else copy_tags(a, b);
    }
    close(in);
    return why;
}

// ---- Hearing of changes. The kernel tells of one folder at a time, so each folder below is listened to as well, up to
// a number that leaves room for other programs.

enum { MOST_FOLDERS = 8192, MOST_MOVED = 512, MOST_ROOTS = 64 };
enum { WHAT = IN_CREATE | IN_DELETE | IN_CLOSE_WRITE | IN_MODIFY | IN_MOVED_FROM | IN_MOVED_TO | IN_ATTRIB | IN_DELETE_SELF | IN_MOVE_SELF };

typedef struct {
    pthread_mutex_t rest;
    pthread_cond_t news;
    // `rest` guards these.
    char *moved[MOST_MOVED];
    size_t moved_n;
    bool everything, stopped;
    // The folder of each number that the kernel gave, by that number.
    char **folders;
    int folders_n;
    size_t held;
    char *roots[MOST_ROOTS];
    bool here[MOST_ROOTS];
    size_t roots_n;
    double seconds;
    int kernel, end[2];
    pthread_t thread;
    bool runs;
} Watch;

static void listen_to(Watch *w, const char *folder, bool deep) {
    if (w->held >= MOST_FOLDERS) return;
    int n = inotify_add_watch(w->kernel, folder, WHAT | IN_ONLYDIR | IN_EXCL_UNLINK);
    if (n < 0) return;
    if (n >= w->folders_n) {
        int count = n * 2 + 16;
        char **grown = realloc(w->folders, (size_t)count * sizeof *grown);
        if (!grown) return;
        memset(grown + w->folders_n, 0, (size_t)(count - w->folders_n) * sizeof *grown);
        w->folders = grown;
        w->folders_n = count;
    }
    if (!w->folders[n]) w->held++;
    free(w->folders[n]);
    w->folders[n] = strdup(folder);
    DIR *dir = deep ? opendir(folder) : NULL;
    if (!dir) return;
    for (struct dirent *e; (e = readdir(dir));) {
        char path[PATH_MAX];
        if (strcmp(e->d_name, ".") == 0 || strcmp(e->d_name, "..") == 0) continue;
        if (e->d_type != DT_DIR && e->d_type != DT_UNKNOWN) continue;
        if (snprintf(path, sizeof path, "%s/%s", strcmp(folder, "/") == 0 ? "" : folder, e->d_name) >= (int)sizeof path) continue;
        struct stat it;
        if (e->d_type == DT_UNKNOWN && (lstat(path, &it) != 0 || !S_ISDIR(it.st_mode))) continue;
        listen_to(w, path, true);
    }
    closedir(dir);
}

static void add_moved(Watch *w, const char *folder) {
    for (size_t i = 0; i < w->moved_n; i++) if (strcmp(w->moved[i], folder) == 0) return;
    if (w->moved_n == MOST_MOVED) {
        w->everything = true;
        return;
    }
    char *own = strdup(folder);
    if (own) w->moved[w->moved_n++] = own;
}

// With `rest` locked by the caller.
static void take_events(Watch *w) {
    _Alignas(struct inotify_event) char room[65536];
    for (ssize_t n; (n = read(w->kernel, room, sizeof room)) > 0;) {
        for (char *at = room; at < room + n;) {
            const struct inotify_event *e = (const struct inotify_event *)at;
            at += sizeof *e + e->len;
            if (e->mask & IN_Q_OVERFLOW) w->everything = true;
            if (e->wd < 0 || e->wd >= w->folders_n || !w->folders[e->wd]) continue;
            char *folder = w->folders[e->wd];
            if (e->mask & IN_IGNORED) {
                free(folder);
                w->folders[e->wd] = NULL;
                w->held--;
                continue;
            }
            if (e->mask & (IN_DELETE_SELF | IN_MOVE_SELF)) {
                for (size_t i = 0; i < w->roots_n; i++) {
                    if (strcmp(w->roots[i], folder) != 0) continue;
                    w->here[i] = false;
                    w->everything = true;
                }
                // One that moved has another path from now on, and is found again there.
                if (e->mask & IN_MOVE_SELF) inotify_rm_watch(w->kernel, e->wd);
                continue;
            }
            add_moved(w, folder);
            if ((e->mask & IN_ISDIR) && (e->mask & (IN_CREATE | IN_MOVED_TO)) && e->len > 0) {
                char path[PATH_MAX];
                if (snprintf(path, sizeof path, "%s/%s", folder, e->name) < (int)sizeof path) {
                    listen_to(w, path, true);
                    // Something can be in it already.
                    add_moved(w, path);
                }
            }
        }
    }
    if (w->everything || w->moved_n > 0) pthread_cond_broadcast(&w->news);
}

static void *hear(void *ctx) {
    Watch *w = ctx;
    for (;;) {
        bool all_here = true;
        pthread_mutex_lock(&w->rest);
        for (size_t i = 0; i < w->roots_n; i++) {
            struct stat it;
            if (w->here[i]) continue;
            if (stat(w->roots[i], &it) == 0 && S_ISDIR(it.st_mode)) {
                w->here[i] = true;
                listen_to(w, w->roots[i], true);
                add_moved(w, w->roots[i]);
                pthread_cond_broadcast(&w->news);
            } else {
                all_here = false;
            }
        }
        pthread_mutex_unlock(&w->rest);
        struct pollfd from[2] = {{.fd = w->end[0], .events = POLLIN}, {.fd = w->kernel, .events = POLLIN}};
        // Nobody tells when a root comes that isn't there.
        int n = poll(from, 2, all_here ? -1 : 500);
        if (from[0].revents) return NULL;
        if (n <= 0 || !from[1].revents) continue;
        // What comes in a row is told at once.
        if (poll(from, 1, (int)(w->seconds * 1000)) > 0) return NULL;
        pthread_mutex_lock(&w->rest);
        take_events(w);
        pthread_mutex_unlock(&w->rest);
    }
}

static Watch *watch_of(uint64_t handle) { return (Watch *)(uintptr_t)handle; }

// All ways to hear are the kernel's here.
uint64_t disk_watch_new(uint64_t how) {
    (void)how;
    Watch *w = calloc(1, sizeof *w);
    if (!w) abort();
    pthread_mutex_init(&w->rest, NULL);
    pthread_cond_init(&w->news, NULL);
    w->kernel = w->end[0] = w->end[1] = -1;
    return (uint64_t)(uintptr_t)w;
}

// Ends the watching of a folder, and forgets what nobody took.
void disk_watch_close(uint64_t handle) {
    Watch *w = watch_of(handle);
    if (w->runs) {
        (void)!write(w->end[1], "", 1);
        pthread_join(w->thread, NULL);
        w->runs = false;
    }
    pthread_mutex_lock(&w->rest);
    for (int i = 0; i < 2; i++) {
        if (w->end[i] >= 0) close(w->end[i]);
        w->end[i] = -1;
    }
    if (w->kernel >= 0) close(w->kernel);
    w->kernel = -1;
    for (int i = 0; i < w->folders_n; i++) free(w->folders[i]);
    free(w->folders);
    w->folders = NULL;
    w->folders_n = 0;
    w->held = 0;
    for (size_t i = 0; i < w->roots_n; i++) free(w->roots[i]);
    w->roots_n = 0;
    for (size_t i = 0; i < w->moved_n; i++) free(w->moved[i]);
    w->moved_n = 0;
    w->everything = false;
    pthread_mutex_unlock(&w->rest);
}

// Watches folders in place of those before, each with a 0 after it, also ones that aren't there yet. Changes are gathered
// for `seconds`.
bool disk_watch_open(uint64_t handle, const uint8_t *paths, size_t length, double seconds) {
    Watch *w = watch_of(handle);
    disk_watch_close(handle);
    pthread_mutex_lock(&w->rest);
    w->seconds = seconds;
    for (size_t at = 0; at < length && w->roots_n < MOST_ROOTS;) {
        size_t n = strnlen((const char *)paths + at, length - at);
        struct stat it;
        char *root = n > 0 ? strndup((const char *)paths + at, n) : NULL;
        at += n + 1;
        if (!root) continue;
        w->here[w->roots_n] = stat(root, &it) == 0 && S_ISDIR(it.st_mode);
        w->roots[w->roots_n++] = root;
    }
    bool ok = w->roots_n > 0;
    if (ok) {
        w->kernel = inotify_init1(IN_NONBLOCK | IN_CLOEXEC);
        ok = w->kernel >= 0 && pipe2(w->end, O_CLOEXEC) == 0;
    }
    for (size_t i = 0; ok && i < w->roots_n; i++) if (w->here[i]) listen_to(w, w->roots[i], true);
    if (ok) ok = w->runs = pthread_create(&w->thread, NULL, hear, w) == 0;
    pthread_mutex_unlock(&w->rest);
    if (!ok) disk_watch_close(handle);
    return ok;
}

// Listens to these too, each with a 0 after it. Those inside of the watched folders are heard anyway.
void disk_watch_mind(uint64_t handle, const uint8_t *paths, size_t length) {
    Watch *w = watch_of(handle);
    pthread_mutex_lock(&w->rest);
    for (size_t at = 0; w->runs && at < length;) {
        size_t n = strnlen((const char *)paths + at, length - at);
        char path[PATH_MAX];
        struct stat it;
        if (text_of(paths + at, n, path) && stat(path, &it) == 0) {
            char *name = strrchr(path, '/');
            if (!S_ISDIR(it.st_mode) && name && name != path) *name = 0;
            listen_to(w, path, false);
        }
        at += n + 1;
    }
    pthread_mutex_unlock(&w->rest);
}

// Waits for changes. Fills `out` with the folders, each with a 0 after it, or with a single `*` when any folder can
// have changed. 0 means that the watch was stopped.
uint64_t disk_watch_wait(uint64_t handle, uint8_t *out, size_t room) {
    Watch *w = watch_of(handle);
    size_t used = 0;
    pthread_mutex_lock(&w->rest);
    while (!w->stopped && !w->everything && w->moved_n == 0) pthread_cond_wait(&w->news, &w->rest);
    if (!w->stopped) {
        for (size_t i = 0; i < w->moved_n && !w->everything; i++) {
            size_t length = strlen(w->moved[i]) + 1;
            if (used + length > room) w->everything = true;
            else memcpy(out + used, w->moved[i], length);
            used += length;
        }
        if (w->everything) {
            out[0] = '*';
            used = 1;
        }
        for (size_t i = 0; i < w->moved_n; i++) free(w->moved[i]);
        w->moved_n = 0;
        w->everything = false;
    }
    pthread_mutex_unlock(&w->rest);
    return used;
}

// Ends `disk_watch_wait`, now and from now on.
void disk_watch_stop(uint64_t handle) {
    Watch *w = watch_of(handle);
    pthread_mutex_lock(&w->rest);
    w->stopped = true;
    pthread_cond_broadcast(&w->news);
    pthread_mutex_unlock(&w->rest);
}
void disk_watch_free(uint64_t handle) {
    Watch *w = watch_of(handle);
    disk_watch_close(handle);
    pthread_cond_destroy(&w->news);
    pthread_mutex_destroy(&w->rest);
    free(w);
}

// For the tests of what macOS loses, which don't run here.
void disk_watch_told(uint64_t handle, const uint8_t *paths, size_t length, uint32_t flags) {
    (void)handle;
    (void)paths;
    (void)length;
    (void)flags;
}
void disk_watch_to_front(void) {}
void disk_watch_meet(uint64_t handle) { (void)handle; }
uint64_t disk_watch_holds(uint64_t handle) {
    Watch *w = watch_of(handle);
    pthread_mutex_lock(&w->rest);
    uint64_t count = w->held;
    pthread_mutex_unlock(&w->rest);
    return count;
}
