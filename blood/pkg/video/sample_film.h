#pragma once
#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>

/// Paths that start with this are the made-up film, for galleries and tests.
#define SAMPLE_PREFIX "sample:"

/// Draws the film at `seconds`, `w` by `h`, with the origin at the bottom left.
void draw_sample_film(CGContextRef c, double seconds, size_t w, size_t h);
/// Its file, which is written when it is first needed. nil if that fails.
NSURL *sample_film_url(void);
