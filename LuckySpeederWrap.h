#ifndef LuckySpeederWrap_H
#define LuckySpeederWrap_H

#include "LuckySpeeder.h"

#ifdef __cplusplus
extern "C" {
#endif

int initHook(void);
void resetHook(void);
void updateSpeed(float value);
double clockOffsetSeconds(void);
void resyncClock(void);

#ifdef __cplusplus
}
#endif

#endif
