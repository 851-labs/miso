// What files.c uses of macOS, for Linux. The headers beside this one lead here.
#pragma once
#include <errno.h>
#include <fcntl.h>
#include <linux/openat2.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <strings.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <sys/xattr.h>
#include <unistd.h>

#define st_mtimespec st_mtim
#define st_ctimespec st_ctim

// ---- A path without links

#define O_NOFOLLOW_ANY O_NOFOLLOW
static inline int open_without_links(const char *path, int how) {
    struct open_how whole = {.flags = (uint64_t)how, .resolve = RESOLVE_NO_SYMLINKS};
    return (int)syscall(SYS_openat2, AT_FDCWD, path, &whole, sizeof whole);
}
#define open(path, how) open_without_links(path, how)

// ---- Names that change places

#define RENAME_EXCL RENAME_NOREPLACE
#define RENAME_SWAP RENAME_EXCHANGE
#define renameatx_np renameat2

// ---- Letters of another case, which are another file here

#define ATTR_BIT_MAP_COUNT 0
#define ATTR_CMN_NAME 0
#define FSOPT_NOFOLLOW 0
struct attrlist { int bitmapcount, commonattr; };
typedef struct { int32_t attr_dataoffset; uint32_t attr_length; } attrreference_t;
static inline int getattrlistat(int dir, const char *name, struct attrlist *want, void *got, size_t room, int how) {
    (void)dir; (void)name; (void)want; (void)got; (void)room; (void)how;
    return -1;
}

// ---- The tags of a file. Those of the system, such as rights by name, may not be ours to give, and stay behind.

#define COPYFILE_XATTR 1
#define COPYFILE_ACL 2
static inline int fcopyfile(int from, int to, void *state, int what) {
    char names[4096], value[4096];
    (void)state;
    (void)what;
    ssize_t all = flistxattr(from, names, sizeof names);
    for (char *name = names; all > 0 && name < names + all; name += strlen(name) + 1) {
        ssize_t n = fgetxattr(from, name, value, sizeof value);
        if (n >= 0) (void)fsetxattr(to, name, value, (size_t)n, 0);
    }
    return 0;
}

// ---- SHA-1, which git names its files with

#define CC_SHA1_DIGEST_LENGTH 20
typedef uint32_t CC_LONG;
typedef struct { uint32_t h[5]; uint64_t len; uint8_t block[64]; } CC_SHA1_CTX;

static inline uint32_t sha1_roll(uint32_t v, int by) { return v << by | v >> (32 - by); }
static inline void sha1_block(CC_SHA1_CTX *c, const uint8_t *at) {
    uint32_t w[80], a = c->h[0], b = c->h[1], d = c->h[2], e = c->h[3], f = c->h[4];
    for (int i = 0; i < 16; i++) w[i] = (uint32_t)at[4 * i] << 24 | (uint32_t)at[4 * i + 1] << 16 | (uint32_t)at[4 * i + 2] << 8 | at[4 * i + 3];
    for (int i = 16; i < 80; i++) w[i] = sha1_roll(w[i - 3] ^ w[i - 8] ^ w[i - 14] ^ w[i - 16], 1);
    for (int i = 0; i < 80; i++) {
        uint32_t mix = i < 20 ? ((b & d) | (~b & e)) + 0x5A827999u : i < 40 ? (b ^ d ^ e) + 0x6ED9EBA1u
            : i < 60 ? ((b & d) | (b & e) | (d & e)) + 0x8F1BBCDCu : (b ^ d ^ e) + 0xCA62C1D6u;
        uint32_t next = sha1_roll(a, 5) + mix + f + w[i];
        f = e;
        e = d;
        d = sha1_roll(b, 30);
        b = a;
        a = next;
    }
    c->h[0] += a;
    c->h[1] += b;
    c->h[2] += d;
    c->h[3] += e;
    c->h[4] += f;
}
static inline void CC_SHA1_Init(CC_SHA1_CTX *c) {
    *c = (CC_SHA1_CTX){.h = {0x67452301u, 0xEFCDAB89u, 0x98BADCFEu, 0x10325476u, 0xC3D2E1F0u}};
}
static inline void CC_SHA1_Update(CC_SHA1_CTX *c, const void *data, CC_LONG len) {
    const uint8_t *at = data;
    while (len > 0) {
        uint32_t used = (uint32_t)(c->len % 64), n = 64 - used < len ? 64 - used : len;
        if (n == 64) {
            sha1_block(c, at);
        } else {
            memcpy(c->block + used, at, n);
            if (used + n == 64) sha1_block(c, c->block);
        }
        c->len += n;
        at += n;
        len -= n;
    }
}
static inline void CC_SHA1_Final(uint8_t *out, CC_SHA1_CTX *c) {
    uint64_t bits = c->len * 8;
    uint8_t end = 0x80, zero = 0, size[8];
    CC_SHA1_Update(c, &end, 1);
    while (c->len % 64 != 56) CC_SHA1_Update(c, &zero, 1);
    for (int i = 0; i < 8; i++) size[i] = (uint8_t)(bits >> (56 - 8 * i));
    CC_SHA1_Update(c, size, 8);
    for (int i = 0; i < 20; i++) out[i] = (uint8_t)(c->h[i / 4] >> (24 - 8 * (i % 4)));
}
