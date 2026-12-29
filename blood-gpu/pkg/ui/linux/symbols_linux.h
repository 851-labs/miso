// The symbols that stand for SF Symbols on Linux, by their names. icons_linux.c draws them.
#pragma once
#include <stddef.h>

// `commands` has one or more layers. S strokes what follows, F fills it and strokes its edge, and K cuts its strokes
// out of the layers before. Then M and L take one point, C takes three and Z none. The points are in point sizes from
// the middle of the symbol, with y going down.
typedef struct { const char *name, *commands; const float *at; } UiLinuxSymbol;
// In the order of their names.
extern const UiLinuxSymbol ui_linux_symbols[];
extern const size_t ui_linux_symbol_count;
