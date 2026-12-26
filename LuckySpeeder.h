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

#ifndef LuckySpeeder_H
#define LuckySpeeder_H

#define HOOK_SUCCESS 0

int hook_gettimeofday(void);

void set_gettimeofday(float value);

void reset_gettimeofday(void);

// Virtual clock offset against real time in seconds (positive = ahead).
double gettimeofday_offset_seconds(void);

// Resynchronise the virtual clock to real time, keeping the multiplier.
void resync_gettimeofday(void);

// While a finger is dragging on screen, drop the time scaling to 1x for a
// short window so the game's touch velocity math stays correct.
void set_input_pause(void);

#endif // LuckySpeeder_H
