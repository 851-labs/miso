// What macOS says about the programs of a terminal.
#include <libproc.h>
#include <stdint.h>
#include <string.h>
#include <unistd.h>

// The program that has the terminal `fd` in `name`, and the folder that `shell` is in, each with a 0 at its end. Gives
// the process group of that program, or 0 when nobody knows.
int32_t shell_foreground(int32_t fd, int32_t shell, uint8_t *name, uint64_t name_cap, uint8_t *folder, uint64_t folder_cap) {
    if (!name || name_cap == 0 || !folder || folder_cap == 0) return 0;
    name[0] = folder[0] = 0;
    struct proc_vnodepathinfo at;
    if (proc_pidinfo(shell, PROC_PIDVNODEPATHINFO, 0, &at, sizeof at) == (int)sizeof at) strlcpy((char *)folder, at.pvi_cdir.vip_path, folder_cap);
    pid_t front = tcgetpgrp(fd);
    if (front <= 0) return 0;
    // The first of a row of programs can be gone while the others go on.
    if (proc_name(front, name, (uint32_t)name_cap) <= 0) name[0] = 0;
    name[name_cap - 1] = 0;
    return front;
}
