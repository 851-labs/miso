// Generated from images.blood: ./b headers writes it.
#ifndef MISO_TEXT_IMAGES_RECORDS_GEN_H
#define MISO_TEXT_IMAGES_RECORDS_GEN_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

typedef struct ImageSize {
    uint32_t width;
    uint32_t height;
} ImageSize;
_Static_assert(sizeof(ImageSize) == 8, "ImageSize: size");
_Static_assert(_Alignof(ImageSize) == 4, "ImageSize: align");
_Static_assert(offsetof(ImageSize, width) == 0, "ImageSize.width: offset");
_Static_assert(offsetof(ImageSize, height) == 4, "ImageSize.height: offset");

#endif
