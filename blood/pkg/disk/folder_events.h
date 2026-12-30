// Where a watch gets changes in folders from. Only this opens streams of the system.
#pragma once
#include <CoreServices/CoreServices.h>
#include <Foundation/Foundation.h>
#include <stdint.h>

// `backend_number` in `watch.blood` has the same numbers.
enum {
    DISK_EVENTS_SYSTEM = 0,
    // For tests: looks at everything in the folders again and again. While many streams are opened and closed, macOS
    // loses changes for every program.
    DISK_EVENTS_POLLING = 1,
    // For tests: macOS while it loses everything.
    DISK_EVENTS_NONE = 2,
};
// Paths and the system's flags of each. By folder they end with a slash.
typedef void (^DiskEventHandler)(NSArray<NSString *> *paths, const FSEventStreamEventFlags *flags);
typedef enum { DISK_EVENTS_BY_FOLDER, DISK_EVENTS_BY_FILE } DiskEventDetail;

@class DiskEventStream;
// Reports changes in folders on `queue` from now on, also in ones that aren't there yet. Nil if the system refuses.
DiskEventStream *disk_events_start(NSArray<NSString *> *folders, double seconds, DiskEventDetail detail, uint64_t how,
                   dispatch_queue_t queue, DiskEventHandler handler);
// A call that has begun on another thread can still go on.
void disk_events_stop(DiskEventStream *events);
