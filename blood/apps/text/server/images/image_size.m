#include <Foundation/Foundation.h>
#include <ImageIO/ImageIO.h>
#include <stdbool.h>
#include <stdint.h>
#include "records_gen.h"

// The size of an image in pixels, as it is shown: an image can say that it has to be turned. Doesn't decode it.
bool miso_text_image_size(const uint8_t *bytes, size_t length, ImageSize *size, size_t count) {
    @autoreleasepool {
        if (count != 1) return false;
        NSData *data = [NSData dataWithBytesNoCopy:(void *)bytes length:length freeWhenDone:NO];
        CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)data, NULL);
        if (!source) return false;
        NSDictionary *facts = CFBridgingRelease(
            CGImageSourceCopyPropertiesAtIndex(source, CGImageSourceGetPrimaryImageIndex(source), NULL));
        CFRelease(source);
        uint32_t width = [facts[(__bridge NSString *)kCGImagePropertyPixelWidth] unsignedIntValue];
        uint32_t height = [facts[(__bridge NSString *)kCGImagePropertyPixelHeight] unsignedIntValue];
        if (width == 0 || height == 0) return false;
        // From 5 on, the sides change places.
        bool turned = [facts[(__bridge NSString *)kCGImagePropertyOrientation] unsignedIntValue] >= 5;
        *size = (ImageSize){.width = turned ? height : width, .height = turned ? width : height};
        return true;
    }
}
