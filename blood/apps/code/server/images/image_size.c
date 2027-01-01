// How large the image in a file is, as it shows: a photo that was taken sideways is turned.
#include <CoreFoundation/CoreFoundation.h>
#include <ImageIO/ImageIO.h>
#include <stdbool.h>
#include <stdint.h>
#include "records_gen.h"

static uint32_t number_in(CFDictionaryRef all, CFStringRef key) {
    CFNumberRef n = CFDictionaryGetValue(all, key);
    int32_t value = 0;
    return n && CFNumberGetValue(n, kCFNumberSInt32Type, &value) && value > 0 ? (uint32_t)value : 0;
}

// An update replaces the folder of a server that runs. ImageIO asks for the main bundle, which is then nowhere to be
// found, and crashes. Once found it stays known, so the server looks for it when it starts.
void miso_code_load_bundle_info(void) { (void)CFBundleGetMainBundle(); }

// `size` gets the width and the height in pixels. False if there is no image that this Mac can read.
bool miso_code_image_size(const uint8_t *path, uint64_t len, ImageSize *size, uint64_t room) {
    if (room < 1) return false;
    CFURLRef url = CFURLCreateFromFileSystemRepresentation(NULL, path, (CFIndex)len, false);
    CGImageSourceRef file = url ? CGImageSourceCreateWithURL(url, NULL) : NULL;
    if (url) CFRelease(url);
    CFDictionaryRef all = file ? CGImageSourceCopyPropertiesAtIndex(file, 0, NULL) : NULL;
    if (file) CFRelease(file);
    if (!all) return false;
    uint32_t w = number_in(all, kCGImagePropertyPixelWidth), h = number_in(all, kCGImagePropertyPixelHeight);
    // From 5 on it lies on its side.
    bool turned = number_in(all, kCGImagePropertyOrientation) >= 5;
    CFRelease(all);
    *size = (ImageSize){.width = turned ? h : w, .height = turned ? w : h};
    return w > 0 && h > 0;
}

// The smallest picture of it is made from all of its pixels, which is the only way to know.
bool miso_code_can_draw_image(const uint8_t *path, uint64_t len) {
    CFURLRef url = CFURLCreateFromFileSystemRepresentation(NULL, path, (CFIndex)len, false);
    CGImageSourceRef file = url ? CGImageSourceCreateWithURL(url, NULL) : NULL;
    if (url) CFRelease(url);
    int32_t side = 16;
    CFNumberRef most = CFNumberCreate(NULL, kCFNumberSInt32Type, &side);
    const void *keys[] = { kCGImageSourceCreateThumbnailFromImageAlways, kCGImageSourceThumbnailMaxPixelSize };
    const void *values[] = { kCFBooleanTrue, most };
    CFDictionaryRef how = CFDictionaryCreate(NULL, keys, values, 2, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    CGImageRef image = file ? CGImageSourceCreateThumbnailAtIndex(file, 0, how) : NULL;
    bool can_draw = image != NULL;
    CGImageRelease(image);
    CFRelease(how);
    CFRelease(most);
    if (file) CFRelease(file);
    return can_draw;
}
