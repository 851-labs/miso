// What Linux says about the programs of a terminal.
#define _GNU_SOURCE
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

// The program that has the terminal `fd` in `name`, and the folder that `shell` is in, each with a 0 at its end. Gives
// the process group of that program, or 0 when nobody knows.
int32_t shell_front(int32_t fd, int32_t shell, uint8_t *name, uint64_t name_cap, uint8_t *folder, uint64_t folder_cap) {
    if (!name || name_cap == 0 || !folder || folder_cap == 0) return 0;
    name[0] = folder[0] = 0;
    char path[64];
    snprintf(path, sizeof path, "/proc/%d/cwd", shell);
    ssize_t n = readlink(path, (char *)folder, folder_cap - 1);
    folder[n > 0 ? n : 0] = 0;
    pid_t front = tcgetpgrp(fd);
    if (front <= 0) return 0;
    // The first of a row of programs can be gone while the others go on.
    snprintf(path, sizeof path, "/proc/%d/comm", front);
    int file = open(path, O_RDONLY | O_CLOEXEC);
    if (file < 0) return front;
    n = read(file, name, name_cap - 1);
    close(file);
    if (n > 0 && name[n - 1] == '\n') n--;
    name[n > 0 ? n : 0] = 0;
    return front;
}
