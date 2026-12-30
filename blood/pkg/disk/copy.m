// Copies that can be stopped, for `copy.blood`.
#include <Foundation/Foundation.h>
#include <copyfile.h>
#include <errno.h>
#include <limits.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

static NSString *text_of(const uint8_t *path, size_t length) {
    return [[NSString alloc] initWithBytes:path length:length encoding:NSUTF8StringEncoding];
}

// The number of the last copy that was stopped. UINT64_MAX stops all of them for good.
typedef struct { _Atomic uint64_t stopped; } CopyStop;
typedef struct { CopyStop *stop; uint64_t copy; } Running;

static bool is_stopped(CopyStop *stop, uint64_t copy) {
    uint64_t stopped = atomic_load(&stop->stopped);
    return stopped == copy || stopped == UINT64_MAX;
}
uint64_t disk_copy_stop_new(void) { return (uint64_t)(uintptr_t)calloc(1, sizeof(CopyStop)); }
void disk_copy_stop(uint64_t stop, uint64_t copy) {
    CopyStop *s = (CopyStop *)(uintptr_t)stop;
    uint64_t before = atomic_load(&s->stopped);
    while (before != UINT64_MAX && !atomic_compare_exchange_weak(&s->stopped, &before, copy)) {}
}
bool disk_copy_is_stopped(uint64_t stop, uint64_t copy) { return is_stopped((CopyStop *)(uintptr_t)stop, copy); }
void disk_copy_stop_free(uint64_t stop) { free((CopyStop *)(uintptr_t)stop); }

static int on_progress(int what, int stage, copyfile_state_t state, const char *from, const char *to, void *context) {
    const Running *r = context;
    return is_stopped(r->stop, r->copy) ? COPYFILE_QUIT : COPYFILE_CONTINUE;
}
// Copies a file or a link with all that belongs to it, where nothing is. Where the disk can, both share their bytes until
// one of them changes. 0, or what went wrong: ECANCELED after a stop, with a part of the copy left.
int32_t disk_copy_item(uint64_t stop, uint64_t copy, const uint8_t *from, size_t from_length, const uint8_t *to,
                       size_t to_length) {
    @autoreleasepool {
        NSString *old = text_of(from, from_length), *new = text_of(to, to_length);
        if (!old || !new) return EINVAL;
        Running running = {(CopyStop *)(uintptr_t)stop, copy};
        if (is_stopped(running.stop, copy)) return ECANCELED;
        copyfile_state_t state = copyfile_state_alloc();
        if (!state) return ENOMEM;
        copyfile_state_set(state, COPYFILE_STATE_STATUS_CB, (const void *)on_progress);
        copyfile_state_set(state, COPYFILE_STATE_STATUS_CTX, &running);
        int why = copyfile(old.UTF8String, new.UTF8String, state, COPYFILE_CLONE | COPYFILE_NOFOLLOW_DST) == 0 ? 0 : errno;
        copyfile_state_free(state);
        if (why) return why;
        // A locked one could neither get its place nor go away.
        struct stat it;
        if (lstat(new.UTF8String, &it) == 0 && it.st_flags & (UF_IMMUTABLE | UF_APPEND)) {
            if (lchflags(new.UTF8String, it.st_flags & ~(uint32_t)(UF_IMMUTABLE | UF_APPEND)) != 0) return errno;
        }
        return 0;
    }
}

// Makes a folder of its own on the volume of `near`, outside of what people see. macOS clears away what a crash leaves
// there. Writes its path without links. 0, or why not.
int32_t disk_temporary_folder(const uint8_t *near, size_t length, uint8_t *place, size_t room, uint64_t *used,
                              size_t count) {
    @autoreleasepool {
        NSString *path = text_of(near, length);
        if (!path || count != 1) return EINVAL;
        NSError *error = nil;
        NSURL *made = [NSFileManager.defaultManager URLForDirectory:NSItemReplacementDirectory
                                                           inDomain:NSUserDomainMask
                                                  appropriateForURL:[NSURL fileURLWithPath:path isDirectory:YES]
                                                             create:YES
                                                              error:&error];
        char real[PATH_MAX];
        if (!made) {
            if (error.code == NSFileWriteNoPermissionError) return EACCES;
            if (error.code == NSFileWriteVolumeReadOnlyError) return EROFS;
            if (error.code == NSFileWriteOutOfSpaceError) return ENOSPC;
            NSError *below = error.userInfo[NSUnderlyingErrorKey];
            return [below.domain isEqualToString:NSPOSIXErrorDomain] && below.code > 0 ? (int32_t)below.code : EIO;
        }
        if (!realpath(made.fileSystemRepresentation, real)) return errno;
        size_t size = strlen(real);
        if (size > room) return ENAMETOOLONG;
        memcpy(place, real, size);
        used[0] = size;
        return 0;
    }
}
