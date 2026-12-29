// Wakes the app's loop, from any thread. The loop then looks for answers itself.

// Of `ui`. A program without a window has no such loop.
__attribute__((weak)) void blood_linux_wake_ui(void);

void bell_ring(void) {
    if (blood_linux_wake_ui) blood_linux_wake_ui();
}
