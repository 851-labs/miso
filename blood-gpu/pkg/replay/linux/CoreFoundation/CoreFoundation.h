// What socket.c uses of macOS, for Linux.
#pragma once
#include <signal.h>
#include <stdbool.h>
#include <stdint.h>
#include <sys/socket.h>

// A client that dies must not end the app. No socket can be told so here, thus the signal does nothing, and the option
// is one that means nothing for a local socket.
#define SO_NOSIGPIPE SO_KEEPALIVE
static inline void hear_nothing(int signal) { (void)signal; }

// Nothing waits for the main thread here outside the app's own loop. This runs before each look at the clients.
#define kCFRunLoopDefaultMode 0
static inline int CFRunLoopRunInMode(int mode, double seconds, bool once) {
    (void)mode; (void)seconds; (void)once;
    static bool ready;
    struct sigaction now = { .sa_handler = hear_nothing, .sa_flags = SA_RESTART }, was;
    if (!ready && sigaction(SIGPIPE, NULL, &was) == 0 && was.sa_handler == SIG_DFL) sigaction(SIGPIPE, &now, NULL);
    ready = true;
    return 0;
}
