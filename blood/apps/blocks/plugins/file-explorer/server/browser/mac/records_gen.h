// Generated from mac.blood: ./b headers writes it.
#ifndef FILE_EXPLORER_RECORDS_GEN_H
#define FILE_EXPLORER_RECORDS_GEN_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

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

#endif
