// How large the image in a file is, as it shows: a photo that was taken sideways is turned. Only the header is read, of
// the kinds that the agents take: PNG, JPEG, GIF and WebP.
#define _GNU_SOURCE
#include <fcntl.h>
#include <limits.h>
#include <stdbool.h>
#include <stdint.h>
#include <string.h>
#include <unistd.h>

// macOS alone has to find its bundle early.
void build_app_know_bundle(void) {}

static uint32_t big(const uint8_t *at, int n) {
    uint32_t v = 0;
    for (int i = 0; i < n; i++) v = v << 8 | at[i];
    return v;
}
static uint32_t little(const uint8_t *at, int n) {
    uint32_t v = 0;
    for (int i = n; i-- > 0;) v = v << 8 | at[i];
    return v;
}
static bool get(int fd, uint64_t at, uint8_t *to, size_t n) { return pread(fd, to, n, (off_t)at) == (ssize_t)n; }

// Which way up a photo is, from the Exif part at `at`. 1 when it doesn't say.
static uint32_t turn_of(int fd, uint64_t at, uint32_t len) {
    uint8_t head[14], entry[12];
    if (len < sizeof head || !get(fd, at, head, sizeof head) || memcmp(head, "Exif\0\0", 6) != 0) return 1;
    uint32_t (*number)(const uint8_t *, int) = head[6] == 'M' ? big : little;
    uint64_t list = at + 6 + number(head + 10, 4);
    uint8_t count[2];
    if (list > at + len || !get(fd, list, count, 2)) return 1;
    for (uint32_t i = 0, n = number(count, 2); i < n && i < 64; i++) {
        if (!get(fd, list + 2 + 12 * i, entry, sizeof entry)) return 1;
        if (number(entry, 2) == 0x0112) return number(entry + 8, 2);
    }
    return 1;
}
static bool size_of_jpeg(int fd, uint32_t *w, uint32_t *h) {
    uint32_t turn = 1;
    uint8_t part[9];
    for (uint64_t at = 2; get(fd, at, part, 4);) {
        if (part[0] != 0xFF) return false;
        if (part[1] == 0xFF) { at++; continue; }
        uint32_t len = big(part + 2, 2);
        bool is_frame = part[1] >= 0xC0 && part[1] <= 0xCF && part[1] != 0xC4 && part[1] != 0xC8 && part[1] != 0xCC;
        if (is_frame) {
            if (!get(fd, at, part, 9)) return false;
            *w = big(part + 7, 2);
            *h = big(part + 5, 2);
            if (turn >= 5 && turn <= 8) { uint32_t side = *w; *w = *h; *h = side; }
            return true;
        }
        // What comes after this is the picture itself.
        if (part[1] == 0xDA || len < 2) return false;
        if (part[1] == 0xE1 && turn == 1) turn = turn_of(fd, at + 4, len - 2);
        at += 2 + len;
    }
    return false;
}
static bool size_of_webp(const uint8_t *head, uint32_t *w, uint32_t *h) {
    if (memcmp(head + 12, "VP8X", 4) == 0) {
        *w = little(head + 24, 3) + 1;
        *h = little(head + 27, 3) + 1;
    } else if (memcmp(head + 12, "VP8L", 4) == 0) {
        uint32_t bits = little(head + 21, 4);
        *w = (bits & 0x3FFF) + 1;
        *h = (bits >> 14 & 0x3FFF) + 1;
    } else {
        *w = little(head + 26, 2) & 0x3FFF;
        *h = little(head + 28, 2) & 0x3FFF;
    }
    return true;
}

// `size` gets the width and the height in pixels. False if there is no image that can be read here.
bool build_app_picture_size(const uint8_t *path, uint64_t len, uint32_t *size, uint64_t room) {
    char text[PATH_MAX];
    if (room < 2 || len >= sizeof text) return false;
    memcpy(text, path, len);
    text[len] = 0;
    int fd = open(text, O_RDONLY | O_CLOEXEC | O_NONBLOCK);
    if (fd < 0) return false;
    uint8_t head[30] = {0};
    bool known = pread(fd, head, sizeof head, 0) >= 10;
    uint32_t w = 0, h = 0;
    if (known && memcmp(head, "\x89PNG\r\n\x1a\n", 8) == 0) {
        w = big(head + 16, 4);
        h = big(head + 20, 4);
    } else if (known && memcmp(head, "GIF8", 4) == 0) {
        w = little(head + 6, 2);
        h = little(head + 8, 2);
    } else if (known && memcmp(head, "RIFF", 4) == 0 && memcmp(head + 8, "WEBP", 4) == 0) {
        known = size_of_webp(head, &w, &h);
    } else if (known && head[0] == 0xFF && head[1] == 0xD8) {
        known = size_of_jpeg(fd, &w, &h);
    }
    close(fd);
    size[0] = w;
    size[1] = h;
    return known && w > 0 && h > 0;
}
