/*

MIT License

Copyright (c) 2024 kekeimiku
Copyright (c) 2024 ac0d3r

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

*/

#include "LuckySpeeder.h"
#include "fishhook.h"
#include <os/lock.h>
#include <sys/time.h>
#include <math.h>

#define USec_Scale (1000000LL)


static float gettimeofday_speed = 1.0;      // target speed set by user
static double gettimeofday_cur_speed = 1.0; // smoothed speed actually applied
static int64_t gettimeofday_real_last_us = 0;   // last real timestamp seen
static int64_t gettimeofday_virtual_us = 0;     // accumulated scaled timestamp
static int64_t gettimeofday_pause_until_us = 0; // real timestamp until which we run 1x
static os_unfair_lock gettimeofday_lock = OS_UNFAIR_LOCK_INIT;

static int (*original_gettimeofday)(struct timeval *, void *) = NULL;
static int gettimeofday_hook_installed = 0;

// The game derives gesture velocity from time deltas. Scaling those deltas
// makes swipes/scrolls feel dead at high multipliers, so while a drag is in
// progress we keep the delta unscaled and only carry the virtual clock
// forward by real time. While running, the clock never jumps backwards;
// only reset_gettimeofday() resynchronises it to real time (see below).
static int my_gettimeofday(struct timeval *tv, struct timezone *tz) {
  // gettimeofday(NULL, &tz) is a legal call: only the timezone is wanted.
  // Pass it straight through without touching the virtual clock.
  if (!tv) return original_gettimeofday(tv, tz);

  os_unfair_lock_lock(&gettimeofday_lock);
  int ret = original_gettimeofday(tv, tz);
  if (!ret) {
    int64_t now_us = (int64_t)tv->tv_sec * USec_Scale + tv->tv_usec;

    if (gettimeofday_real_last_us == 0) {
      gettimeofday_real_last_us = now_us;
      gettimeofday_virtual_us = now_us;
    } else {
      int64_t delta = now_us - gettimeofday_real_last_us;
      if (delta < 0) delta = 0;

      if (delta > 10 * USec_Scale) {
        // Long gap with no calls: the app was backgrounded or suspended.
        // Advance the virtual clock by the real elapsed time at 1x so it
        // keeps up with wall-clock time instead of falling minutes behind.
        // The multiplier then ramps back up smoothly from 1x.
        gettimeofday_virtual_us += delta;
        gettimeofday_cur_speed = 1.0;
        gettimeofday_real_last_us = now_us;
        tv->tv_sec = (time_t)(gettimeofday_virtual_us / USec_Scale);
        tv->tv_usec = (suseconds_t)(gettimeofday_virtual_us % USec_Scale);
        os_unfair_lock_unlock(&gettimeofday_lock);
        return ret;
      }

      double target = gettimeofday_speed;
      int inputGraceActive = gettimeofday_pause_until_us && now_us <= gettimeofday_pause_until_us;
      if (inputGraceActive) {
        target = 1.0;
        // Do not leave residual accelerated time while a finger is moving.
        // A gradual ramp-down would still distort UIKit/game swipe velocity.
        gettimeofday_cur_speed = 1.0;
      } else {
        // Restore the selected multiplier gradually after the gesture settles,
        // avoiding a sudden jump in animation and fling timing.
        double seconds = (double)delta / 1000000.0;
        double tau = (target < gettimeofday_cur_speed) ? 0.012 : 0.300;
        gettimeofday_cur_speed += (target - gettimeofday_cur_speed) * (1.0 - exp(-seconds / tau));
      }

      gettimeofday_virtual_us += (int64_t)((double)delta * gettimeofday_cur_speed);
      gettimeofday_real_last_us = now_us;
    }

    tv->tv_sec = (time_t)(gettimeofday_virtual_us / USec_Scale);
    tv->tv_usec = (suseconds_t)(gettimeofday_virtual_us % USec_Scale);
  }
  os_unfair_lock_unlock(&gettimeofday_lock);
  return ret;
}

int hook_gettimeofday(void) {
  if (gettimeofday_hook_installed) return 0;

  // fishhook can report success even when the symbol was not found or the
  // GOT page could not be made writable, and it may still have written
  // original_gettimeofday. Validate the result instead of trusting the
  // return code, otherwise the UI shows "running" while the multiplier
  // silently does nothing. On failure clear the state so a later start
  // can retry instead of being blocked by a stale original pointer.
  original_gettimeofday = NULL;
  struct rebinding rebindings = { "gettimeofday", my_gettimeofday, (void *)&original_gettimeofday };
  int result = rebind_symbols(&rebindings, 1);
  if (result != 0 || !original_gettimeofday ||
      original_gettimeofday == my_gettimeofday) {
    original_gettimeofday = NULL;
    gettimeofday_hook_installed = 0;
    return result != 0 ? result : -1;
  }
  gettimeofday_hook_installed = 1;
  return 0;
}

void set_gettimeofday(float value) {
  os_unfair_lock_lock(&gettimeofday_lock);
  gettimeofday_speed = value;
  os_unfair_lock_unlock(&gettimeofday_lock);
}

void reset_gettimeofday(void) {
  os_unfair_lock_lock(&gettimeofday_lock);
  gettimeofday_speed = 1.0;
  gettimeofday_cur_speed = 1.0;
  gettimeofday_pause_until_us = 0;
  // Resynchronise with real time: drop the accumulated offset instead of
  // keeping it forever. Zeroing the state makes the next call initialise
  // the virtual clock from the real clock, so after stopping, timestamps
  // jump back to real wall-clock time (they can move backwards relative to
  // the accelerated clock). That is intentional: a stopped speeder must
  // not leave the game's clock permanently ahead of real time.
  gettimeofday_real_last_us = 0;
  gettimeofday_virtual_us = 0;
  os_unfair_lock_unlock(&gettimeofday_lock);
}

// Offset of the virtual clock against real time, in seconds (positive:
// virtual clock is ahead). Measured at the last gettimeofday call, which
// is where the virtual clock was last advanced. Returns 0 before the
// clock has initialised.
double gettimeofday_offset_seconds(void) {
  os_unfair_lock_lock(&gettimeofday_lock);
  double offset = 0;
  if (gettimeofday_real_last_us != 0) {
    offset = (double)(gettimeofday_virtual_us - gettimeofday_real_last_us) /
             (double)USec_Scale;
  }
  os_unfair_lock_unlock(&gettimeofday_lock);
  return offset;
}

// Manually resynchronise the virtual clock to real time while keeping the
// selected multiplier running (unlike reset_gettimeofday, which also
// returns the speed to 1x). Zeroing the state makes the next call
// initialise from the real clock; the multiplier then ramps back up.
void resync_gettimeofday(void) {
  os_unfair_lock_lock(&gettimeofday_lock);
  gettimeofday_cur_speed = 1.0;
  gettimeofday_pause_until_us = 0;
  gettimeofday_real_last_us = 0;
  gettimeofday_virtual_us = 0;
  os_unfair_lock_unlock(&gettimeofday_lock);
}

void set_input_pause(void) {
  if (!original_gettimeofday) return; // hook not installed, nothing to do

  struct timeval tv;
  original_gettimeofday(&tv, NULL);
  int64_t now_us = (int64_t)tv.tv_sec * USec_Scale + tv.tv_usec;

  os_unfair_lock_lock(&gettimeofday_lock);
  gettimeofday_pause_until_us = now_us + 180 * 1000LL; // gesture grace window
  os_unfair_lock_unlock(&gettimeofday_lock);
}
