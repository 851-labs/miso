// Shared by the parts of `mac.blood`'s native side. Nothing here is global: everything belongs to a `MisoFiles`.
#pragma once
#include <Foundation/Foundation.h>
#include <errno.h>
#include <stddef.h>
#include <stdint.h>
#include <sys/mount.h>
#include <sys/stat.h>

// What an event is. In the order of `DiskEventKind` in `events.blood`.
enum {
    EVENT_LISTED = 1,   // items; `extra` is 1 for the last piece, plus 2 when a whole folder is read once more
    EVENT_CHANGED = 2,  // items, and those that are gone, which have only a path
    EVENT_MOVED = 3,    // the text is the new path
    EVENT_FAILED = 4,   // `extra` is the number of what went wrong
    EVENT_FOUND = 5,    // one item
    EVENT_DETAILS = 6,  // one item, numbers and other texts: `files_details`
    EVENT_MEASURED = 7, // size, size on the disk, items
    EVENT_VOLUMES = 8,  // an item for each volume, and as many numbers: what it is
    EVENT_FREE_SPACE = 9, // free, total
    EVENT_COPIED = 10,  // bytes and items of a job so far
    EVENT_DONE = 11,    // opened or ejected
    EVENT_APPS = 12,    // path and title of each, with a 0 after both; `extra` is 1 if the first is the usual one
    EVENT_RESOLVED = 13, // nothing in it: whoever waits has something else to look at
    EVENT_SAVED = 14,   // one item, and texts: the question and where it looks; `extra` is 1 if nothing else is in it
};
// The same as in `mac.blood`, field by field.
typedef struct DiskEventHead {
    uint64_t kind;
    uint64_t request_id;
    uint64_t flags;
    uint64_t item_count;
    uint64_t number_count;
    uint64_t text_bytes;
} DiskEventHead;
_Static_assert(sizeof(DiskEventHead) == 48, "DiskEventHead: size");
_Static_assert(_Alignof(DiskEventHead) == 8, "DiskEventHead: align");
_Static_assert(offsetof(DiskEventHead, kind) == 0, "DiskEventHead.kind: offset");
_Static_assert(offsetof(DiskEventHead, request_id) == 8, "DiskEventHead.request_id: offset");
_Static_assert(offsetof(DiskEventHead, flags) == 16, "DiskEventHead.flags: offset");
_Static_assert(offsetof(DiskEventHead, item_count) == 24, "DiskEventHead.item_count: offset");
_Static_assert(offsetof(DiskEventHead, number_count) == 32, "DiskEventHead.number_count: offset");
_Static_assert(offsetof(DiskEventHead, text_bytes) == 40, "DiskEventHead.text_bytes: offset");
typedef struct DiskItem {
    uint64_t kind;
    uint64_t flags;
    uint64_t size_plus_one;
    uint64_t on_disk_plus_one;
    uint64_t created;
    uint64_t modified;
    uint64_t added;
    uint64_t opened;
    uint64_t disk;
    uint64_t file;
    uint64_t version;
    uint64_t path_bytes;
    uint64_t title_bytes;
    uint64_t uti_bytes;
    uint64_t description_bytes;
    uint64_t tags_bytes;
} DiskItem;
_Static_assert(sizeof(DiskItem) == 128, "DiskItem: size");
_Static_assert(_Alignof(DiskItem) == 8, "DiskItem: align");
_Static_assert(offsetof(DiskItem, kind) == 0, "DiskItem.kind: offset");
_Static_assert(offsetof(DiskItem, flags) == 8, "DiskItem.flags: offset");
_Static_assert(offsetof(DiskItem, size_plus_one) == 16, "DiskItem.size_plus_one: offset");
_Static_assert(offsetof(DiskItem, on_disk_plus_one) == 24, "DiskItem.on_disk_plus_one: offset");
_Static_assert(offsetof(DiskItem, created) == 32, "DiskItem.created: offset");
_Static_assert(offsetof(DiskItem, modified) == 40, "DiskItem.modified: offset");
_Static_assert(offsetof(DiskItem, added) == 48, "DiskItem.added: offset");
_Static_assert(offsetof(DiskItem, opened) == 56, "DiskItem.opened: offset");
_Static_assert(offsetof(DiskItem, disk) == 64, "DiskItem.disk: offset");
_Static_assert(offsetof(DiskItem, file) == 72, "DiskItem.file: offset");
_Static_assert(offsetof(DiskItem, version) == 80, "DiskItem.version: offset");
_Static_assert(offsetof(DiskItem, path_bytes) == 88, "DiskItem.path_bytes: offset");
_Static_assert(offsetof(DiskItem, title_bytes) == 96, "DiskItem.title_bytes: offset");
_Static_assert(offsetof(DiskItem, uti_bytes) == 104, "DiskItem.uti_bytes: offset");
_Static_assert(offsetof(DiskItem, description_bytes) == 112, "DiskItem.description_bytes: offset");
_Static_assert(offsetof(DiskItem, tags_bytes) == 120, "DiskItem.tags_bytes: offset");
typedef struct DiskClock {
    int64_t now;
    int64_t utc_offset_seconds;
} DiskClock;
_Static_assert(sizeof(DiskClock) == 16, "DiskClock: size");
_Static_assert(_Alignof(DiskClock) == 8, "DiskClock: align");
_Static_assert(offsetof(DiskClock, now) == 0, "DiskClock.now: offset");
_Static_assert(offsetof(DiskClock, utc_offset_seconds) == 8, "DiskClock.utc_offset_seconds: offset");
// The numbers of `events.blood`.
enum { KIND_FOLDER, KIND_FILE, KIND_PACKAGE, KIND_VOLUME, KIND_LINK_FOLDER, KIND_LINK_FILE, KIND_LINK_NOTHING, KIND_ALIAS, KIND_GONE = 99 };
// The numbers of `events.blood`.
enum { FLAG_HIDDEN = 1, FLAG_LOCKED = 2, FLAG_READ_ONLY = 4, FLAG_EXTENSION_HIDDEN = 8, FLAG_IN_CLOUD = 16 };
// Copies are made under such a name, and nobody is shown one. The numbers of `deletion.blood`.
#define TEMPORARY_PREFIX ".miso-copy-"
// In the app's own folder: an alias before it goes to its place. The numbers of `mac.blood`.
#define ALIAS_PREFIX "Alias-"

@interface MisoEvent : NSObject {
@public
    uint64_t kind, request_id, extra;
    // `DiskItem`s, other numbers, and the texts of both.
    NSMutableData *items, *numbers, *text;
}
+ (MisoEvent *)kind:(uint64_t)kind request_id:(uint64_t)request_id;
- (void)number:(uint64_t)n;
// Without a length: the texts of an item have theirs in its `DiskItem`.
- (void)chars:(const char *)text;
@end

@interface MisoFiles : NSObject {
@public
    NSCondition *condition;
    NSMutableArray<MisoEvent *> *events;
    // By request id: what is looked at, and what was told to stop.
    NSMutableDictionary<NSNumber *, id> *watched_folders;
    // Where watched folders get changes from, for `disk_events_start`.
    uint64_t watch_backend;
    NSMutableSet<NSNumber *> *stopped;
    // Of file types, by their extension.
    NSMutableDictionary<NSString *, NSArray *> *classes;
    dispatch_source_t volumes;
    id front;
    // By request id and then by path: what each original was when it was copied, for a move that deletes it afterwards.
    NSMutableDictionary<NSNumber *, NSMutableDictionary<NSString *, NSData *> *> *originals;
    // The folders to stay in, which `sandbox.m` knows how to read.
    NSMutableData *sandbox;
    // Those that may only be looked at, in the same way.
    NSMutableData *readable;
    // Nothing in the sandbox is ever deleted, but for our own temporary files, and no Trash can be looked at or be filled.
    bool forbids_deletion;
    // The home is that of whoever runs this. They also work on their other disks, and see all that the Mac shows them.
    bool is_user_home;
    // Jobs read it while they work, without the lock of the events.
    _Atomic bool is_stopped;
}
- (void)post:(MisoEvent *)event;
// Request id 0 is what has to be done in any case, like removing our own temporary files. It never stops.
- (bool)isStopped:(uint64_t)request_id;
@end
static inline MisoFiles *files_of(uint64_t handle) { return (__bridge MisoFiles *)(void *)(uintptr_t)handle; }
static inline NSString *text_of(const uint8_t *bytes, size_t length) {
    return [[NSString alloc] initWithBytes:bytes length:length encoding:NSUTF8StringEncoding] ?: @"";
}

// Instead of EPERM where macOS said no and not the sandbox, as for a folder that it asks the person about.
enum { REFUSED = 1000 };
static inline int refused(int why) { return why == EPERM ? REFUSED : why; }

// Whether an open file or folder is inside.
bool sandbox_contains(MisoFiles *f, int file);
// The same for a path, where a link at the end is only that link: 0, EPERM for one outside, or ENOENT.
int sandbox_check_path(MisoFiles *f, const char *path);
// And for what a link at the end leads to.
int sandbox_check_target(MisoFiles *f, const char *path);
// What is only looked at can also be where the Mac has its apps. Nothing that changes, opens or copies a file may ask
// these two, or `open_item_to_read`, `item_read_visible` and `sandbox_open_folder`.
bool sandbox_can_read(MisoFiles *f, int file);
int sandbox_check_readable(MisoFiles *f, const char *path);
// The folders of the apps, for `readable`.
NSMutableData *sandbox_new_readable(void);
// Opens a folder to read it. 0, or why not.
int sandbox_open_folder(MisoFiles *f, const char *path, int *folder);
NSArray<NSString *> *sandbox_folders(MisoFiles *f);
// Whether an open folder is the app's own or in it.
bool sandbox_is_app_folder(MisoFiles *f, int folder);
// Whether something is a folder of the sandbox, or has one somewhere in it. It stays where it is, whoever asks.
bool sandbox_is_immovable(MisoFiles *f, const struct stat *it);
// From folders with a 0 after each. nil if one of them isn't there or can't be used.
NSMutableData *sandbox_new_for_trial(NSString *folders);
// Whether this is a folder of the person's home that macOS asks them about when somebody opens it. To list the home is
// no reason for that.
bool sandbox_needs_permission(MisoFiles *f, int folder, const char *name);
// For a person's own files: their home, and the app's folder in it. nil if it is another home. With `as_if`, for tests,
// it has to be a throwaway folder instead, and never a home.
NSMutableData *sandbox_new_for_user(NSString *folders, bool as_if);
void sandbox_free(NSMutableData *sandbox);

// Something in a folder that is held open. `name` points into the path that it was made from.
typedef struct {
    int folder;
    const char *name;
    struct stat it;
} OpenItem;
// Opens the folder of something inside and looks at it there: 0, or why not. No link may be on the way to it. Unless it
// is 0, there is nothing to close.
int open_item(MisoFiles *f, const char *path, OpenItem *h);
// The same where links on the way are fine: they are followed once.
int open_item_through_links(MisoFiles *f, const char *path, OpenItem *h);
// The same for what is only looked at.
int open_item_to_read(MisoFiles *f, const char *path, OpenItem *h);
// For a place where nothing is yet, so `it` says nothing.
int open_free_place(MisoFiles *f, const char *path, OpenItem *h);
void close_item(OpenItem *h);
// Whether the same thing is still there.
bool is_same_item(const OpenItem *h);
// Opens a file, a folder or a link itself, to read it and to change what belongs to it. ESTALE if it isn't `it`.
int open_at(int folder, const char *name, const struct stat *it, int *file);
bool item_has_made_up_ids(const OpenItem *h);
// Sets the flags also of what can't be opened. 0, or why not.
int flags_at(int folder, const char *name, uint32_t flags);
// All names in an open folder, those with "._" last. With a 0 after each.
int names_in(int folder, NSMutableArray<NSData *> *names);

// What a walk comes to: a folder before and after what is in it, anything else, or what can't be read.
enum { WALK_IN, WALK_OUT, WALK_ITEM, WALK_BAD };
// From WALK_IN: don't look into that folder.
enum { WALK_SKIP = -1 };
typedef struct {
    int what, folder;
    const char *name, *path;
    const struct stat *it;
    // The open folder.
    int file, level, why;
} Visit;
// Goes through something and all below it, never through a link. `path` is only for the words of it. With `stays`, disks
// that are mounted in there are left out. Otherwise one outside ends it. Ends with what `visit` returns unless that is 0.
int walk(MisoFiles *f, const OpenItem *top, const char *path, bool stays, int (^visit)(const Visit *));

// Adds what is at `path` to the events. 0, or why not. `gone` puts one without anything but its path there instead.
int item_read(MisoFiles *f, MisoEvent *into, const char *path, bool gone);
// The same for what is only looked at.
int item_read_visible(MisoFiles *f, MisoEvent *into, const char *path);
// The same for something that is held.
int item_read_at(MisoFiles *f, MisoEvent *into, const OpenItem *h, const char *path);
// Reads a folder and gives each piece to `piece`, which returns whether to go on. 0, or why not.
int items_read(MisoFiles *f, uint64_t request_id, const char *folder, bool (^piece)(MisoEvent *));
// Free and all bytes of the volume around `path`.
void add_free_space(MisoEvent *into, NSString *path);
// What an open file has under this name. Nil with 0 if it has none, or else nil and why it can't be read.
NSData *extra_of(int file, const char *name, int *why);
// The tags of an open file, each "Red\n6". `whole` says whether these are all: some can't be read or told.
NSArray<NSString *> *tags_of(int file, bool *whole);
// Whether what is there is one of ours, or nothing for a person.
bool item_is_ours(const char *name);

// From `pkg/disk`, which says what they do.
bool disk_makes_up(const struct statfs *volume);
uint64_t disk_number(uint64_t inode, bool is_empty, struct timespec born, bool made_up);
int disk_wanted(const uint64_t **id, size_t count);
int disk_open(const char *path, const uint64_t *id, int *folder, struct stat *it);
static inline uint64_t number_of(const struct stat *it, bool made_up) {
    return disk_number(it->st_ino, S_ISREG(it->st_mode) && it->st_size == 0, it->st_birthtimespec, made_up);
}
