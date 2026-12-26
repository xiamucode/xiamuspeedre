#import "LuckySpeederWrap.h"

int initHook(void) {
    return hook_gettimeofday();
}

void resetHook(void) {
    reset_gettimeofday();
}

void updateSpeed(float value) {
    set_gettimeofday(value);
}

double clockOffsetSeconds(void) {
    return gettimeofday_offset_seconds();
}

void resyncClock(void) {
    resync_gettimeofday();
}
