// What the Mac knows about a folder and its files, for `mac.blood`.
#include <AppKit/AppKit.h>
#include <Foundation/Foundation.h>
#include <ImageIO/ImageIO.h>
#include <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>
#include "records_gen.h"

static NSString *text_of(const uint8_t *path, size_t length) {
    return [[NSString alloc] initWithBytes:path length:length encoding:NSUTF8StringEncoding];
}
// Whether this user may write the file: 0, or why not. A rename wouldn't ask.
int32_t project_can_write(const uint8_t *path, size_t length) {
    @autoreleasepool {
        NSString *file = text_of(path, length);
        if (!file) return EINVAL;
        return access(file.UTF8String, W_OK) == 0 ? 0 : errno;
    }
}
void project_reveal(const uint8_t *path, size_t length) {
    @autoreleasepool {
        NSString *file = text_of(path, length);
        if (!file) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            [NSWorkspace.sharedWorkspace activateFileViewerSelectingURLs:@[ [NSURL fileURLWithPath:file] ]];
        });
    }
}

// The size of an image in pixels, as it is shown: an image can say that it has to be turned. Doesn't decode it.
bool project_image_size(const uint8_t *bytes, size_t length, ImageSize *size, size_t count) {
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

// Whether to open a file only shows what is in it. The Mac runs some without a question, so only a declared type for
// documents, pictures, sound and text counts, never a script or anything executable, and never one that belongs to a
// program that would run it.
bool project_is_safe_to_open(const uint8_t *path, size_t length) {
    @autoreleasepool {
        NSString *file = text_of(path, length);
        struct stat it;
        if (!file || stat(file.UTF8String, &it) != 0 || !S_ISREG(it.st_mode) || it.st_mode & 0111) return false;
        NSURL *url = [NSURL fileURLWithPath:file isDirectory:NO];
        UTType *type = nil;
        if (![url getResourceValue:&type forKey:NSURLContentTypeKey error:NULL] || !type || type.isDynamic) return false;
        if (![type conformsToType:UTTypeContent]) return false;
        for (UTType *runs in @[ UTTypeExecutable, UTTypeScript, UTTypeApplication, UTTypeInternetLocation ]) {
            if ([type conformsToType:runs]) return false;
        }
        // These can hold a link to a program or commands, whatever type an app gives them.
        NSSet *endings = [NSSet setWithObjects:@"command", @"tool", @"terminal", @"term", @"jar", @"jnlp", @"workflow", @"action",
                                               @"scpt", @"scptd", @"applescript", @"pkg", @"mpkg", @"inetloc", @"fileloc",
                                               @"webloc", @"ftploc", @"url", @"mobileconfig", @"shortcut", @"desktop", nil];
        if ([endings containsObject:file.pathExtension.lowercaseString]) return false;
        NSURL *app = [NSWorkspace.sharedWorkspace URLForApplicationToOpenURL:url];
        NSString *name = [NSBundle bundleWithURL:app].bundleIdentifier.lowercaseString;
        if (!name) return false;
        NSSet *shells = [NSSet setWithObjects:@"com.apple.terminal", @"com.googlecode.iterm2", @"com.mitchellh.ghostty",
                                              @"dev.warp.warp-stable", @"net.kovidgoyal.kitty", @"org.python.pythonlauncher",
                                              @"com.apple.javalauncher", @"com.apple.installer", nil];
        return ![shells containsObject:name];
    }
}
void project_open(const uint8_t *path, size_t length) {
    @autoreleasepool {
        NSString *file = text_of(path, length);
        if (!file) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            [NSWorkspace.sharedWorkspace openURL:[NSURL fileURLWithPath:file isDirectory:NO]];
        });
    }
}
