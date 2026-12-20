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
