// What socket.c uses of macOS, for Linux.
#pragma once
#include <signal.h>
#include <stdbool.h>
#include <stdint.h>
#include <sys/socket.h>

// Nothing waits for the main thread here outside the app's own loop.
#define kCFRunLoopDefaultMode 0
static inline int CFRunLoopRunInMode(int mode, double seconds, bool once) { (void)mode; (void)seconds; (void)once; return 0; }

// A client that dies must not end the app. No socket can be told so here, thus the signal does nothing, and the option
// is one that means nothing for a local socket.
#define SO_NOSIGPIPE SO_KEEPALIVE
static void hear_nothing(int signal) { (void)signal; }
__attribute__((constructor)) static void outlive_clients(void) {
    struct sigaction now = { .sa_handler = hear_nothing, .sa_flags = SA_RESTART }, was;
    if (sigaction(SIGPIPE, NULL, &was) == 0 && was.sa_handler == SIG_DFL) sigaction(SIGPIPE, &now, NULL);
}
