// The folders that everything here has to stay in. They are held open, and whatever is asked for is opened too and
// compared with them, so that a link, "..", another spelling or a mounted disk doesn't lead out. Without a sandbox there
// is no `MisoFiles`, and nothing here works without one.
#include "files.h"
#include <errno.h>
#include <fcntl.h>
#include <pwd.h>
#include <string.h>
#include <unistd.h>

typedef struct {
    int folder;
    dev_t disk;
} SandboxFolder;

// A path is in a folder, or it is that folder.
static bool is_in(const char *path, const char *folder) {
    size_t size = strlen(folder);
    if (strcmp(folder, "/") == 0) return true;
    return strncmp(path, folder, size) == 0 && (path[size] == 0 || path[size] == '/');
}
static bool is_within(NSData *folders, int file) {
    struct stat it;
    char path[PATH_MAX], folder[PATH_MAX];
    if (fstat(file, &it) != 0 || fcntl(file, F_GETPATH, path) != 0) return false;
    const SandboxFolder *all = folders.bytes;
    for (size_t i = 0; i < folders.length / sizeof(SandboxFolder); i++) {
        // A disk that is mounted in one of them is not a part of it.
        if (all[i].disk != it.st_dev || fcntl(all[i].folder, F_GETPATH, folder) != 0) continue;
        if (is_in(path, folder)) return true;
    }
    return false;
}
// Whether a path goes through a Trash, that of a home or that of a disk.
static bool is_in_trash(const char *path) {
    for (const char *at = path; (at = strchr(at, '/')); at++) {
        size_t size = strcspn(at + 1, "/");
        if ((size == 6 && strncasecmp(at + 1, ".Trash", size) == 0) || (size == 8 && strncasecmp(at + 1, ".Trashes", size) == 0)) return true;
    }
    return false;
}
// Whether nobody may even look there. macOS empties a Trash by itself, so to move something into one is to delete it.
static bool is_barred(MisoFiles *f, int file) {
    char path[PATH_MAX];
    return f->forbids_deletion && (fcntl(file, F_GETPATH, path) != 0 || is_in_trash(path));
}
// A disk of its own where disks are. The system's never are.
static bool is_other_disk(int file) {
    static const char *const DISKS = "/Volumes/";
    struct statfs disk;
    if (fstatfs(file, &disk) != 0 || disk.f_flags & MNT_ROOTFS) return false;
    return strncmp(disk.f_mntonname, DISKS, strlen(DISKS)) == 0 && !strchr(disk.f_mntonname + strlen(DISKS), '/');
}
bool sandbox_contains(MisoFiles *f, int file) {
    return f && !is_barred(f, file) && (is_within(f->sandbox, file) || (f->is_user_home && is_other_disk(file)));
}
bool sandbox_can_read(MisoFiles *f, int file) {
    return sandbox_contains(f, file) || (f && !is_barred(f, file) && (f->is_user_home || is_within(f->readable, file)));
}
bool sandbox_is_app_folder(MisoFiles *f, int folder) {
    NSData *own = [f->sandbox subdataWithRange:NSMakeRange(sizeof(SandboxFolder), sizeof(SandboxFolder))];
    return is_within(own, folder);
}
bool sandbox_needs_permission(MisoFiles *f, int folder, const char *name) {
    static const char *const ASKED[] = {"Desktop", "Documents", "Downloads"};
    struct stat it, home;
    if (!f->is_user_home) return false;
    for (size_t i = 0; i < sizeof ASKED / sizeof *ASKED; i++) {
        if (strcasecmp(name, ASKED[i]) != 0) continue;
        int own = ((const SandboxFolder *)f->sandbox.bytes)[0].folder;
        return fstat(folder, &it) == 0 && fstat(own, &home) == 0 && it.st_dev == home.st_dev && it.st_ino == home.st_ino;
    }
    return false;
}
// The folder that something is in, with links followed. What isn't a folder has the place of the one that it is in: a
// file with two names could tell the other one.
static int check_around(MisoFiles *f, const char *path) {
    const char *name = strrchr(path, '/');
    if (path[0] != '/') return EINVAL;
    char around[PATH_MAX];
    size_t size = name == path ? 1 : (size_t)(name - path);
    if (size >= sizeof around) return ENAMETOOLONG;
    memcpy(around, path, size);
    around[size] = 0;
    int folder = open(around, O_SEARCH | O_DIRECTORY | O_CLOEXEC);
    if (folder < 0) {
        int why = errno;
        // Nothing is said about a place outside, not even that nothing is there.
        return why == ENOENT && size > 1 ? check_around(f, around) ?: ENOENT : EPERM;
    }
    int why = sandbox_contains(f, folder) ? 0 : EPERM;
    close(folder);
    return why;
}
int sandbox_check_path(MisoFiles *f, const char *path) {
    if (path[0] != '/') return EINVAL;
    // Also where macOS lets nobody open it, and before it asks the person.
    if (f && f->forbids_deletion && is_in_trash(path)) return EPERM;
    int file = open(path, O_EVTONLY | O_SYMLINK | O_CLOEXEC | O_NONBLOCK);
    struct stat it;
    if (file >= 0 && fstat(file, &it) == 0 && S_ISDIR(it.st_mode)) {
        int why = sandbox_contains(f, file) ? 0 : EPERM;
        close(file);
        return why;
    }
    if (file >= 0) close(file);
    return check_around(f, path);
}
int sandbox_check_target(MisoFiles *f, const char *path) {
    char real[PATH_MAX];
    if (path[0] != '/') return EINVAL;
    if (!realpath(path, real)) return sandbox_check_path(f, path) ?: ENOENT;
    return sandbox_check_path(f, real);
}
int sandbox_check_readable(MisoFiles *f, const char *path) {
    if (f && f->is_user_home) {
        if (path[0] != '/') return EINVAL;
        if (is_in_trash(path)) return EPERM;
        int any = open(path, O_EVTONLY | O_CLOEXEC | O_NONBLOCK);
        if (any < 0) return refused(errno);
        bool sees = sandbox_can_read(f, any);
        close(any);
        return sees ? 0 : EPERM;
    }
    int file = path[0] == '/' ? open(path, O_EVTONLY | O_DIRECTORY | O_CLOEXEC) : -1;
    bool shows = file >= 0 && sandbox_can_read(f, file);
    if (file >= 0) close(file);
    return shows ? 0 : sandbox_check_target(f, path);
}
int sandbox_open_folder(MisoFiles *f, const char *path, int *folder) {
    *folder = -1;
    if (f && f->forbids_deletion && is_in_trash(path)) return EPERM;
    *folder = open(path, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    if (*folder < 0) {
        int why = refused(errno);
        return (f && f->is_user_home ? 0 : sandbox_check_target(f, path)) ?: why ?: EIO;
    }
    if (sandbox_can_read(f, *folder)) return 0;
    close(*folder);
    *folder = -1;
    return EPERM;
}
NSArray<NSString *> *sandbox_folders(MisoFiles *f) {
    NSMutableArray<NSString *> *all = [NSMutableArray new];
    const SandboxFolder *folders = f->sandbox.bytes;
    char path[PATH_MAX];
    for (size_t i = 0; i < f->sandbox.length / sizeof(SandboxFolder); i++)
        if (fcntl(folders[i].folder, F_GETPATH, path) == 0) [all addObject:@(path)];
    return all;
}

bool sandbox_is_immovable(MisoFiles *f, const struct stat *it) {
    const SandboxFolder *folders = f->sandbox.bytes;
    for (size_t i = 0; i < f->sandbox.length / sizeof(SandboxFolder); i++) {
        // Up from there, by the folders themselves: a path could be written in another way.
        int at = openat(folders[i].folder, ".", O_SEARCH | O_DIRECTORY | O_CLOEXEC);
        struct stat own, last = {0};
        bool found = false;
        while (at >= 0 && fstat(at, &own) == 0) {
            found = own.st_dev == it->st_dev && own.st_ino == it->st_ino;
            if (found || (own.st_dev == last.st_dev && own.st_ino == last.st_ino)) break;
            last = own;
            int up = openat(at, "..", O_SEARCH | O_DIRECTORY | O_CLOEXEC);
            close(at);
            at = up;
        }
        if (at >= 0) close(at);
        if (found) return true;
    }
    return false;
}

// The home of whoever runs this, by its real path.
static bool find_home(char home[PATH_MAX]) {
    char room[4096];
    struct passwd entry, *found = NULL;
    return getpwuid_r(getuid(), &entry, room, sizeof room, &found) == 0 && found && realpath(found->pw_dir, home);
}
// A trial never gets to a person's own files: their home is refused, with all in it and around it.
static bool is_home(const char *folder) {
    char home[PATH_MAX];
    return !find_home(home) || is_in(folder, home) || is_in(home, folder);
}
// In a folder for temporary files, and not that folder itself. The rest of the disk belongs to the system or to people.
static bool is_throwaway(const char *folder) {
    char own[PATH_MAX], real[PATH_MAX];
    size_t size = confstr(_CS_DARWIN_USER_TEMP_DIR, own, sizeof own);
    bool in_own = size > 0 && size <= sizeof own && realpath(own, real) && is_in(folder, real) && strcmp(folder, real) != 0;
    return in_own || strncmp(folder, "/private/tmp/", strlen("/private/tmp/")) == 0;
}
// What else may be named: a folder in the home, or a disk of its own where disks are, which the system's never are.
static bool may_be_named(int file, const char *folder, NSString *home) {
    struct statfs disk;
    if (home && is_in(folder, home.UTF8String)) return true;
    return is_other_disk(file) && fstatfs(file, &disk) == 0 && strcmp(disk.f_mntonname, folder) == 0;
}
// The home and the app's own folder come first.
NSMutableData *sandbox_new_for_trial(NSString *folders) {
    NSMutableData *all = [NSMutableData new];
    bool good = true;
    NSString *home = nil;
    for (NSString *path in [folders componentsSeparatedByString:@"\0"]) {
        if (!path.length) continue;
        SandboxFolder one = {.folder = open(path.UTF8String, O_EVTONLY | O_DIRECTORY | O_CLOEXEC)};
        struct stat it;
        char real[PATH_MAX];
        if (one.folder < 0) {
            good = false;
            continue;
        }
        if (fstat(one.folder, &it) != 0 || fcntl(one.folder, F_GETPATH, real) != 0 || is_home(real)) good = false;
        else if (all.length < 2 * sizeof one) good = good && is_throwaway(real);
        else good = good && may_be_named(one.folder, real, home);
        if (good && !home) home = @(real);
        one.disk = it.st_dev;
        [all appendBytes:&one length:sizeof one];
    }
    if (good && all.length) return all;
    sandbox_free(all);
    return nil;
}
NSMutableData *sandbox_new_for_user(NSString *folders, bool as_if) {
    NSMutableArray<NSString *> *paths = [[folders componentsSeparatedByString:@"\0"] mutableCopy];
    [paths removeObject:@""];
    NSMutableData *all = [NSMutableData new];
    char home[PATH_MAX], real[2][PATH_MAX];
    bool good = paths.count == 2;
    for (size_t i = 0; good && i < 2; i++) {
        SandboxFolder one = {.folder = open(paths[i].UTF8String, O_EVTONLY | O_DIRECTORY | O_CLOEXEC)};
        struct stat it;
        if (one.folder < 0) {
            good = false;
            break;
        }
        good = fstat(one.folder, &it) == 0 && fcntl(one.folder, F_GETPATH, real[i]) == 0;
        one.disk = it.st_dev;
        [all appendBytes:&one length:sizeof one];
    }
    if (good) good = as_if ? is_throwaway(real[0]) && !is_home(real[0]) : find_home(home) && strcmp(home, real[0]) == 0;
    if (good && is_in(real[1], real[0]) && strcmp(real[0], real[1]) != 0) return all;
    sandbox_free(all);
    return nil;
}
// Named here and nowhere else, so nobody can ask for another. The Mac has its own apps in the second, and Safari in the
// third.
NSMutableData *sandbox_new_readable(void) {
    static const char *const APPS[] = {"/Applications", "/System/Applications", "/System/Cryptexes/App/System/Applications"};
    NSMutableData *all = [NSMutableData new];
    for (size_t i = 0; i < sizeof APPS / sizeof *APPS; i++) {
        SandboxFolder one = {.folder = open(APPS[i], O_EVTONLY | O_DIRECTORY | O_CLOEXEC)};
        struct stat it;
        if (one.folder < 0) continue;
        if (fstat(one.folder, &it) != 0) {
            close(one.folder);
            continue;
        }
        one.disk = it.st_dev;
        [all appendBytes:&one length:sizeof one];
    }
    return all;
}
void sandbox_free(NSMutableData *sandbox) {
    const SandboxFolder *all = sandbox.bytes;
    for (size_t i = 0; i < sandbox.length / sizeof(SandboxFolder); i++) close(all[i].folder);
}

// Whether something can't go anywhere: a folder of the sandbox, what has one in it, and the top of a disk.
bool files_stays(uint64_t handle, const uint8_t *path, size_t length) {
    @autoreleasepool {
        NSString *at = text_of(path, length);
        struct stat it, around;
        if (lstat(at.UTF8String, &it) != 0) return false;
        if (!S_ISDIR(it.st_mode)) return false;
        // By its own path: nobody may look into the thing itself, perhaps.
        if (stat(at.stringByDeletingLastPathComponent.UTF8String, &around) != 0) return true;
        return around.st_dev != it.st_dev || sandbox_is_immovable(files_of(handle), &it);
    }
}
// For the calls that go by a path in other files: 0, ENOENT if its folder isn't there, or EPERM for one outside.
int32_t files_allows(uint64_t handle, const uint8_t *path, size_t length) {
    @autoreleasepool { return sandbox_check_path(files_of(handle), text_of(path, length).UTF8String); }
}
