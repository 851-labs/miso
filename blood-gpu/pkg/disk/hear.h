// Where a watch hears of changes in folders. Only this opens streams of the system.
#pragma once
#include <CoreServices/CoreServices.h>
#include <Foundation/Foundation.h>
#include <stdint.h>

// `hearing_number` in `watch.blood` has the same numbers.
enum {
    HEAR_SYSTEM = 0,
    // For tests: looks at everything in the folders again and again. While many streams are opened and closed, macOS
    // loses changes for every program.
    HEAR_LOOKS = 1,
    // For tests: macOS while it loses everything.
    HEAR_NOTHING = 2,
};
// Paths and the system's flags of each. By folder they end with a slash.
typedef void (^DiskHeard)(NSArray<NSString *> *paths, const FSEventStreamEventFlags *flags);
typedef enum { HEAR_BY_FOLDER, HEAR_BY_FILE } DiskDetail;

@class DiskEar;
// Tells on `queue` of changes in folders from now on, also in ones that aren't there yet. Nil if the system refuses.
DiskEar *disk_hear(NSArray<NSString *> *folders, double seconds, DiskDetail detail, uint64_t how,
                   dispatch_queue_t queue, DiskHeard heard);
// A call that has begun on another thread can still go on.
void disk_hear_end(DiskEar *ear);
