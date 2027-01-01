// Generated from disk.blood: ./b headers writes it.
#ifndef DISK_RECORDS_GEN_H
#define DISK_RECORDS_GEN_H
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

#endif
