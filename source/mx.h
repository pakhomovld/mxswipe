#pragma once
#include <stdatomic.h>
#include <stdbool.h>
enum { OFF=0, LEFT=-1, RIGHT=1, MISSION=2, EXPOSE=3 };
enum { DEFAULT_DISTANCE=350 };
enum { TAP, WEST, EAST, NORTH, SOUTH, SLOTS };
enum { WAIT, ACCESS, CONNECTED, RETRY, INPUT };
enum { NO_BATTERY=-1, CRITICAL=-2, LOW=-3, GOOD=-4, FULL=-5 };
typedef struct {
    atomic_int sensitivity, smoothDistance, map[SLOTS], state, battery, dpi, setDpi, dpiError;
    atomic_bool smooth, refresh, reconnect, quit, paused, finished;
} Config;
extern Config mx;
enum { MX_BEGIN=1, MX_CHANGE=2, MX_END=4, MX_CANCEL=8 };
bool mx_dock_available(void);
bool mx_dock_post(int phase,double progress,double velocity);
void mx_set_smooth(bool enabled);
void mx_pause(bool pause);
int menu_main(void);
void *engine(void *unused);
