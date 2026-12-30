// Generated from mac.blood: ./b headers writes it.
#ifndef FILE_EXPLORER_RECORDS_GEN_H
#define FILE_EXPLORER_RECORDS_GEN_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

typedef struct FileIdentity {
    uint64_t volume;
    uint64_t number;
} FileIdentity;
_Static_assert(sizeof(FileIdentity) == 16, "FileIdentity: size");
_Static_assert(_Alignof(FileIdentity) == 8, "FileIdentity: align");
_Static_assert(offsetof(FileIdentity, volume) == 0, "FileIdentity.volume: offset");
_Static_assert(offsetof(FileIdentity, number) == 8, "FileIdentity.number: offset");

typedef struct DiskEventFacts {
    uint64_t size;
    uint64_t on_disk;
    uint64_t items;
    uint64_t volume_free;
    uint64_t volume_total;
    uint64_t mode;
    uint64_t source_count;
    uint64_t hides_extension;
} DiskEventFacts;
_Static_assert(sizeof(DiskEventFacts) == 64, "DiskEventFacts: size");
_Static_assert(_Alignof(DiskEventFacts) == 8, "DiskEventFacts: align");
_Static_assert(offsetof(DiskEventFacts, size) == 0, "DiskEventFacts.size: offset");
_Static_assert(offsetof(DiskEventFacts, on_disk) == 8, "DiskEventFacts.on_disk: offset");
_Static_assert(offsetof(DiskEventFacts, items) == 16, "DiskEventFacts.items: offset");
_Static_assert(offsetof(DiskEventFacts, volume_free) == 24, "DiskEventFacts.volume_free: offset");
_Static_assert(offsetof(DiskEventFacts, volume_total) == 32, "DiskEventFacts.volume_total: offset");
_Static_assert(offsetof(DiskEventFacts, mode) == 40, "DiskEventFacts.mode: offset");
_Static_assert(offsetof(DiskEventFacts, source_count) == 48, "DiskEventFacts.source_count: offset");
_Static_assert(offsetof(DiskEventFacts, hides_extension) == 56, "DiskEventFacts.hides_extension: offset");

typedef struct DiskEventHead {
    uint64_t kind;
    uint64_t request_id;
    uint64_t flags;
    uint64_t item_count;
    uint64_t volume_kind_count;
    uint64_t text_bytes;
    DiskEventFacts facts;
} DiskEventHead;
_Static_assert(sizeof(DiskEventHead) == 112, "DiskEventHead: size");
_Static_assert(_Alignof(DiskEventHead) == 8, "DiskEventHead: align");
_Static_assert(offsetof(DiskEventHead, kind) == 0, "DiskEventHead.kind: offset");
_Static_assert(offsetof(DiskEventHead, request_id) == 8, "DiskEventHead.request_id: offset");
_Static_assert(offsetof(DiskEventHead, flags) == 16, "DiskEventHead.flags: offset");
_Static_assert(offsetof(DiskEventHead, item_count) == 24, "DiskEventHead.item_count: offset");
_Static_assert(offsetof(DiskEventHead, volume_kind_count) == 32, "DiskEventHead.volume_kind_count: offset");
_Static_assert(offsetof(DiskEventHead, text_bytes) == 40, "DiskEventHead.text_bytes: offset");
_Static_assert(offsetof(DiskEventHead, facts) == 48, "DiskEventHead.facts: offset");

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

typedef struct ProcessTimes {
    uint64_t began_us;
    uint64_t now_us;
} ProcessTimes;
_Static_assert(sizeof(ProcessTimes) == 16, "ProcessTimes: size");
_Static_assert(_Alignof(ProcessTimes) == 8, "ProcessTimes: align");
_Static_assert(offsetof(ProcessTimes, began_us) == 0, "ProcessTimes.began_us: offset");
_Static_assert(offsetof(ProcessTimes, now_us) == 8, "ProcessTimes.now_us: offset");

typedef struct CopyCount {
    uint64_t bytes;
    uint64_t items;
} CopyCount;
_Static_assert(sizeof(CopyCount) == 16, "CopyCount: size");
_Static_assert(_Alignof(CopyCount) == 8, "CopyCount: align");
_Static_assert(offsetof(CopyCount, bytes) == 0, "CopyCount.bytes: offset");
_Static_assert(offsetof(CopyCount, items) == 8, "CopyCount.items: offset");

#endif
