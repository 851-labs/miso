// What the system itself says about whoever runs this, as person.c does it on a Mac.
#define _GNU_SOURCE
#include <pwd.h>
#include <stdint.h>
#include <string.h>
#include <unistd.h>

// Copies the path if it fits. Returns its length, or 0 when nobody knows.
uint64_t trial_home(uint8_t *out, uint64_t cap) {
    char room[4096];
    struct passwd entry, *found = NULL;
    if (getpwuid_r(getuid(), &entry, room, sizeof room, &found) != 0 || !found || !found->pw_dir) return 0;
    uint64_t len = strlen(found->pw_dir);
    if (len <= cap) memcpy(out, found->pw_dir, len);
    return len;
}

// The folder for temporary files, which everybody shares here. $TMPDIR can say anything. Works as the one above.
uint64_t trial_temporary(uint8_t *out, uint64_t cap) {
    static const char path[] = "/tmp/";
    uint64_t len = sizeof path - 1;
    if (len <= cap) memcpy(out, path, len);
    return len;
}
