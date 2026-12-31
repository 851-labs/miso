// Numbers that our calls and messages have in common with Blood, for the shell and for the programs in mac_tests.
#pragma once
#include <stdint.h>

// The numbers of `drop.blood`.
enum { UI_PARCEL_IMAGE = 0u, UI_PARCEL_TEXT = 1u, UI_PARCEL_FOLDER = 2u, UI_PARCEL_OTHER = 3u, UI_PARCEL_WORDS = 4u };
// The numbers of `drop.blood`.
enum { UI_PARCEL_LISTED = 0u, UI_PARCEL_READY = 1u, UI_PARCEL_TOO_LARGE = 2u, UI_PARCEL_UNREADABLE = 3u };
// The numbers of `drop.blood`.
// UI_PARCELS_ARRIVED is the low byte below the number of an arrival.
enum { UI_PARCELS_CLIPBOARD = 1u, UI_PARCELS_OVER = 2u, UI_PARCELS_LANDED = 3u, UI_PARCELS_ARRIVED = 4u };
// The numbers of `drop.blood`.
// UI_DROP_OWN is added when the drag began in the same window, and UI_DROP_COPY when it can only copy, as with Option.
enum { UI_DROP_OVER = 1u, UI_DROP_LEAVE = 2u, UI_DROP_LAND = 3u, UI_DROP_AWAIT = 4u, UI_DROP_ARRIVE = 5u, UI_DROP_OWN = 8u, UI_DROP_COPY = 16u };
// The numbers of `drop.blood`.
enum { UI_TAKES_NOT = 0u, UI_TAKES_COPY = 1u, UI_TAKES_MOVE = 2u };

// The numbers of `menu_host.blood`.
enum { UI_ANSWER_POPUP = 1u, UI_ANSWER_BAR = 2u, UI_ANSWER_DIALOG = 3u, UI_ANSWER_LATER = 4u };
enum { UI_ASK_BAR = 1u, UI_ASK_ALERT = 2u, UI_ASK_FILES = 3u, UI_ASK_SHEET = 4u, UI_ASK_PHOTOS = 5u, UI_ASK_FILL = 6u };
