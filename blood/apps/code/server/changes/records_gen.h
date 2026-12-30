// Generated from undo.blood: ./b headers writes it.
#ifndef MISO_CODE_CHANGES_RECORDS_GEN_H
#define MISO_CODE_CHANGES_RECORDS_GEN_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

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

#endif
