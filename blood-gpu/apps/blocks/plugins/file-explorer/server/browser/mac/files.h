// Shared by the parts of `mac.blood`'s native side. Nothing here is global: everything belongs to a `MisoFiles`.
#pragma once
#include <Foundation/Foundation.h>
#include <errno.h>
#include <stdint.h>
#include <sys/mount.h>
#include <sys/stat.h>

// What a piece of news is. In the order of `DiskEventKind` in `events.blood`.
enum {
    NEWS_LISTED = 1,   // items; `extra` is 1 for the last piece, plus 2 when a whole folder is read once more
    NEWS_CHANGED = 2,  // items, and those that are gone, which have only a path
    NEWS_MOVED = 3,    // the text is the new path
    NEWS_FAILED = 4,   // `extra` is the number of what went wrong
    NEWS_FOUND = 5,    // one item
    NEWS_DETAILS = 6,  // one item, other numbers and texts: `files_details`
    NEWS_MEASURED = 7, // size, size on the disk, items
    NEWS_VOLUMES = 8,  // an item for each volume, and as many numbers: what it is
    NEWS_FREE_SPACE = 9, // free, total
    NEWS_COPIED = 10,  // bytes and items of a job so far
    NEWS_DONE = 11,    // opened or ejected
    NEWS_APPS = 12,    // path and title of each, with a 0 after both; `extra` is 1 if the first is the usual one
    NEWS_RESOLVED = 13, // nothing in it: whoever waits has something else to look at
    NEWS_SAVED = 14,   // one item, and texts: the question and where it looks; `extra` is 1 if nothing else is in it
};
// The numbers of `events.blood`. How many numbers an item has: kind, flags, size, size on the disk, four dates, disk, file, stamp, and the lengths of
// path, title, type, words, tags and target.
enum { ITEM_NUMBERS = 17 };
// The numbers of `events.blood`.
enum { KIND_FOLDER, KIND_FILE, KIND_PACKAGE, KIND_VOLUME, KIND_LINK_FOLDER, KIND_LINK_FILE, KIND_LINK_NOTHING, KIND_ALIAS, KIND_GONE = 99 };
// The numbers of `events.blood`.
enum { FLAG_HIDDEN = 1, FLAG_LOCKED = 2, FLAG_READ_ONLY = 4, FLAG_EXTENSION_HIDDEN = 8, FLAG_IN_CLOUD = 16 };
// Copies are made under such a name, and nobody is shown one. The numbers of `deletion.blood`.
#define TEMPORARY_PREFIX ".miso-copy-"
// In the app's own folder: an alias before it goes to its place. The numbers of `mac.blood`.
#define ALIAS_PREFIX "Alias-"

@interface MisoNews : NSObject {
@public
    uint64_t kind, ticket, extra;
    NSMutableData *numbers, *text;
}
+ (MisoNews *)kind:(uint64_t)kind ticket:(uint64_t)ticket;
- (void)number:(uint64_t)n;
// Without a length: the texts of an item have theirs among its numbers.
- (void)chars:(const char *)text;
@end

@interface MisoFiles : NSObject {
@public
    NSCondition *rest;
    NSMutableArray<MisoNews *> *news;
    // By ticket: what is looked at, and what was told to stop.
    NSMutableDictionary<NSNumber *, id> *looks;
    // Where looks hear of changes, for `disk_hear`.
    uint64_t hearing;
    NSMutableSet<NSNumber *> *stopped;
    // Of file types, by their extension.
    NSMutableDictionary<NSString *, NSArray *> *classes;
    dispatch_source_t volumes;
    id front;
    // By ticket and then by path: what each original was when it was copied, for a move that deletes it afterwards.
    NSMutableDictionary<NSNumber *, NSMutableDictionary<NSString *, NSData *> *> *originals;
    // The folders to stay in, which `fence.m` knows how to read.
    NSMutableData *sandbox;
    // Those that may only be looked at, in the same way.
    NSMutableData *shown;
    // Nothing in the sandbox is ever deleted, but for our own temporary files, and no Trash can be looked at or be filled.
    bool keeps;
    // The home is that of whoever runs this. They also work on their other disks, and see all that the Mac shows them.
    bool whole;
    // Jobs read it while they work, without the lock of the news.
    _Atomic bool over;
}
- (void)post:(MisoNews *)news;
// Ticket 0 is what has to be done in any case, like removing our own temporary files. It never stops.
- (bool)isStopped:(uint64_t)ticket;
@end
static inline MisoFiles *files_of(uint64_t handle) { return (__bridge MisoFiles *)(void *)(uintptr_t)handle; }
static inline NSString *text_of(const uint8_t *bytes, size_t length) {
    return [[NSString alloc] initWithBytes:bytes length:length encoding:NSUTF8StringEncoding] ?: @"";
}

// Instead of EPERM where macOS said no and not the sandbox, as for a folder that it asks the person about.
enum { REFUSED = 1000 };
static inline int refused(int why) { return why == EPERM ? REFUSED : why; }

// Whether an open file or folder is inside.
bool fence_holds(MisoFiles *f, int file);
// The same for a path, where a link at the end is only that link: 0, EPERM for one outside, or ENOENT.
int fence_at(MisoFiles *f, const char *path);
// And for what a link at the end leads to.
int fence_through(MisoFiles *f, const char *path);
// What is only looked at can also be where the Mac has its apps. Nothing that changes, opens or copies a file may ask
// these two, or `hold_to_see`, `item_see` and `fence_open`.
bool fence_shows(MisoFiles *f, int file);
int fence_shows_through(MisoFiles *f, const char *path);
// The folders of the apps, for `shown`.
NSMutableData *fence_make_shown(void);
// Opens a folder to read it. 0, or why not.
int fence_open(MisoFiles *f, const char *path, int *folder);
NSArray<NSString *> *fence_folders(MisoFiles *f);
// Whether an open folder is the app's own or in it.
bool fence_is_own(MisoFiles *f, int folder);
// Whether something is a folder of the sandbox, or has one somewhere in it. It stays where it is, whoever asks.
bool fence_needs(MisoFiles *f, const struct stat *it);
// From folders with a 0 after each. nil if one of them isn't there or can't be used.
NSMutableData *fence_make(NSString *folders);
// Whether this is a folder of the person's home that macOS asks them about when somebody opens it. To list the home is
// no reason for that.
bool fence_asks(MisoFiles *f, int folder, const char *name);
// For a person's own files: their home, and the app's folder in it. nil if it is another home. With `as_if`, for tests,
// it has to be a throwaway folder instead, and never a home.
NSMutableData *fence_make_own(NSString *folders, bool as_if);
void fence_free(NSMutableData *sandbox);

// Something in a folder that is held open. `name` points into the path that it was made from.
typedef struct {
    int folder;
    const char *name;
    struct stat it;
} Held;
// Opens the folder of something inside and looks at it there: 0, or why not. No link may be on the way to it. Unless it
// is 0, there is nothing to let go.
int hold(MisoFiles *f, const char *path, Held *h);
// The same where links on the way are fine: they are followed once.
int hold_through(MisoFiles *f, const char *path, Held *h);
// The same for what is only looked at.
int hold_to_see(MisoFiles *f, const char *path, Held *h);
// For a place where nothing is yet, so `it` says nothing.
int hold_free(MisoFiles *f, const char *path, Held *h);
void let_go(Held *h);
// Whether the same thing is still there.
bool is_still(const Held *h);
// Opens a file, a folder or a link itself, to read it and to change what belongs to it. ESTALE if it isn't `it`.
int open_at(int folder, const char *name, const struct stat *it, int *file);
bool held_makes_up(const Held *h);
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
int walk(MisoFiles *f, const Held *top, const char *path, bool stays, int (^visit)(const Visit *));

// Adds what is at `path` to the news. 0, or why not. `gone` puts one without anything but its path there instead.
int item_read(MisoFiles *f, MisoNews *into, const char *path, bool gone);
// The same for what is only looked at.
int item_see(MisoFiles *f, MisoNews *into, const char *path);
// The same for something that is held.
int item_read_at(MisoFiles *f, MisoNews *into, const Held *h, const char *path);
// Reads a folder and gives each piece to `piece`, which returns whether to go on. 0, or why not.
int items_read(MisoFiles *f, uint64_t ticket, const char *folder, bool (^piece)(MisoNews *));
// Free and all bytes of the volume around `path`.
void add_room(MisoNews *into, NSString *path);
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
