// Starts the program at the other end of a connection, and sees it end.
#include <dispatch/dispatch.h>
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <spawn.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/wait.h>
#include <unistd.h>

extern char **environ;

// macOS gives a pair of sockets 8 KB, and each time they are full both sides have to take turns.
enum { ROOM = 1 << 20 };

static bool prepare(int fd) {
    int room = ROOM, on = 1;
    // Less room only makes it slower.
    setsockopt(fd, SOL_SOCKET, SO_SNDBUF, &room, sizeof room);
    setsockopt(fd, SOL_SOCKET, SO_RCVBUF, &room, sizeof room);
    // Without this a write to a program that is gone would end this one.
    return setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &on, sizeof on) == 0 && fcntl(fd, F_SETFD, FD_CLOEXEC) == 0;
}

// `words` are the program and what it gets, with a 0 after each. Gives the process, and in `end` our end of a socket
// that is the other program's input and output. Its errors go where ours do. Otherwise it is a number of errno.h below 0.
int32_t worker_ipc_start(const uint8_t *words, uint64_t len, int32_t *end, uint64_t ends) {
    if (len == 0 || words[len - 1] != 0 || ends < 1) return -EINVAL;
    uint64_t count = 0;
    for (uint64_t i = 0; i < len; i++) count += words[i] == 0;
    char **argv = calloc(count + 1, sizeof *argv);
    if (!argv) return -ENOMEM;
    const char *at = (const char *)words;
    for (uint64_t i = 0; i < count; i++, at += strlen(at) + 1) argv[i] = (char *)at;

    int pair[2];
    if (socketpair(AF_UNIX, SOCK_STREAM, 0, pair) != 0) {
        int why = errno;
        free(argv);
        return -why;
    }
    posix_spawn_file_actions_t actions;
    posix_spawnattr_t how;
    posix_spawn_file_actions_init(&actions);
    posix_spawnattr_init(&how);
    posix_spawn_file_actions_adddup2(&actions, pair[1], STDIN_FILENO);
    posix_spawn_file_actions_adddup2(&actions, pair[1], STDOUT_FILENO);
    posix_spawn_file_actions_addinherit_np(&actions, STDERR_FILENO);
    // Nothing else of ours stays open there. With a session of its own it isn't ended together with us from a terminal,
    // and ends what it does in order.
    posix_spawnattr_setflags(&how, POSIX_SPAWN_CLOEXEC_DEFAULT | POSIX_SPAWN_SETSID);
    pid_t pid = 0;
    int why = prepare(pair[0]) && prepare(pair[1]) ? 0 : errno;
    if (why == 0) why = posix_spawn(&pid, argv[0], &actions, &how, argv, environ);
    posix_spawn_file_actions_destroy(&actions);
    posix_spawnattr_destroy(&how);
    free(argv);
    close(pair[1]);
    if (why != 0) {
        close(pair[0]);
        return -why;
    }
    *end = pair[0];
    return pid;
}

static bool try_reap(pid_t pid) {
    pid_t it;
    do { it = waitpid(pid, NULL, WNOHANG); } while (it < 0 && errno == EINTR);
    return it != 0;
}

// Only children still running at the deadline enter this group.
static dispatch_group_t late_children(void) {
    static dispatch_once_t once;
    static dispatch_group_t group;
    dispatch_once(&once, ^{ group = dispatch_group_create(); });
    return group;
}

// A child may still be saving. Keep just its pid and one pending check, with no thread waiting for it.
static void reap_later(pid_t pid) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        if (try_reap(pid)) dispatch_group_leave(late_children());
        else reap_later(pid);
    });
}

void worker_ipc_reap(int32_t pid, uint64_t timeout_ms) {
    if (pid <= 0) return;
    for (uint64_t ms = 0;; ms += 5) {
        if (try_reap(pid)) return;
        if (ms >= timeout_ms) break;
        usleep(5000);
    }
    dispatch_group_enter(late_children());
    reap_later(pid);
}

// A live test waits for the actual reaper to finish, even on a busy machine.
bool worker_ipc_wait_for_reapers(uint64_t timeout_ms) {
    return dispatch_group_wait(late_children(), dispatch_time(DISPATCH_TIME_NOW, timeout_ms * NSEC_PER_MSEC)) == 0;
}

// Tests check for an unreaped child without taking its exit status from the reaper.
bool worker_ipc_is_child(int32_t pid) {
    siginfo_t info;
    int result;
    do { result = waitid(P_PID, pid, &info, WEXITED | WNOHANG | WNOWAIT); } while (result < 0 && errno == EINTR);
    return result == 0;
}

// The socket that this program was started with, or -1. What the program prints goes to its errors from now on, so
// that nothing gets in between.
int32_t worker_ipc_inherited_fd(void) {
    int kind = 0;
    socklen_t len = sizeof kind;
    if (getsockopt(STDIN_FILENO, SOL_SOCKET, SO_TYPE, &kind, &len) != 0 || kind != SOCK_STREAM) return -1;
    int fd = fcntl(STDIN_FILENO, F_DUPFD_CLOEXEC, 3);
    if (fd < 0) return -1;
    int nothing = open("/dev/null", O_RDONLY);
    if (nothing < 0 || dup2(nothing, STDIN_FILENO) < 0 || dup2(STDERR_FILENO, STDOUT_FILENO) < 0 || !prepare(fd)) {
        close(fd);
        fd = -1;
    }
    if (nothing > STDERR_FILENO) close(nothing);
    return fd;
}
