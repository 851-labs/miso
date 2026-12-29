// Starts the program at the other end of a stream, and sees it end, as start.c does it on a Mac.
#define _GNU_SOURCE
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

enum { ROOM = 1 << 20 };

static void do_nothing(int signal) { (void)signal; }

// Without this a write to a program that is gone would end this one. A handler and not SIG_IGN, which the programs that
// are started from here would inherit.
__attribute__((constructor)) static void outlive_streams(void) {
    struct sigaction now = {.sa_handler = do_nothing, .sa_flags = SA_RESTART}, was;
    if (sigaction(SIGPIPE, NULL, &was) == 0 && was.sa_handler == SIG_DFL) sigaction(SIGPIPE, &now, NULL);
}

static bool prepare(int fd) {
    int room = ROOM;
    // Less room only makes it slower.
    setsockopt(fd, SOL_SOCKET, SO_SNDBUF, &room, sizeof room);
    setsockopt(fd, SOL_SOCKET, SO_RCVBUF, &room, sizeof room);
    return fcntl(fd, F_SETFD, FD_CLOEXEC) == 0;
}

// `words` are the program and what it gets, with a 0 after each. Gives the process, and in `end` our end of a stream
// that is the other program's input and output. Its errors go where ours do. Otherwise it is a number of errno.h below 0.
int32_t remote_start(const uint8_t *words, uint64_t len, int32_t *end, uint64_t ends) {
    if (len == 0 || words[len - 1] != 0 || ends < 1) return -EINVAL;
    uint64_t count = 0;
    for (uint64_t i = 0; i < len; i++) count += words[i] == 0;
    char **argv = calloc(count + 1, sizeof *argv);
    if (!argv) return -ENOMEM;
    const char *at = (const char *)words;
    for (uint64_t i = 0; i < count; i++, at += strlen(at) + 1) argv[i] = (char *)at;

    int pair[2];
    if (socketpair(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0, pair) != 0) {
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
    // Nothing else of ours stays open there. With a session of its own it isn't ended together with us from a terminal,
    // and ends what it does in order.
    posix_spawn_file_actions_addclosefrom_np(&actions, STDERR_FILENO + 1);
    posix_spawnattr_setflags(&how, POSIX_SPAWN_SETSID);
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

// Waits so many milliseconds at most for the end of a program that was started here.
bool remote_ended(int32_t pid, uint64_t most) {
    for (uint64_t ms = 0;; ms += 5) {
        pid_t it = waitpid(pid, NULL, WNOHANG);
        if (it == pid || (it < 0 && errno != EINTR)) return true;
        if (ms >= most) return false;
        usleep(5000);
    }
}

// The stream that this program was started with, or -1. What the program prints goes to its errors from now on, so
// that nothing gets in between.
int32_t remote_taken(void) {
    int kind = 0;
    socklen_t len = sizeof kind;
    if (getsockopt(STDIN_FILENO, SOL_SOCKET, SO_TYPE, &kind, &len) != 0 || kind != SOCK_STREAM) return -1;
    int fd = fcntl(STDIN_FILENO, F_DUPFD_CLOEXEC, 3);
    if (fd < 0) return -1;
    int nothing = open("/dev/null", O_RDONLY | O_CLOEXEC);
    if (nothing < 0 || dup2(nothing, STDIN_FILENO) < 0 || dup2(STDERR_FILENO, STDOUT_FILENO) < 0 || !prepare(fd)) {
        close(fd);
        fd = -1;
    }
    if (nothing > STDERR_FILENO) close(nothing);
    return fd;
}
