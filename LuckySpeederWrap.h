#ifndef LuckySpeederWrap_H
#define LuckySpeederWrap_H

#include "LuckySpeeder.h"

#ifdef __cplusplus
extern "C" {
#endif

int initHook(void);
void resetHook(void);
void updateSpeed(float value);

#ifdef __cplusplus
}
#endif

#endif
