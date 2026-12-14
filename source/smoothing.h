#pragma once
#include <math.h>
#include <stdlib.h>

// The input stream is bursty. Only the output worker owns the filter and
// clock. Keep absolute destinations so coalescing reports never loses travel.
#define FRAME_SECONDS (1.0 / 120.0)
typedef struct {
    double shown,stage,target;
    double last,next;
} Glide;

static double clamp_value(double value,double limit){
    return value < -limit ? -limit : value > limit ? limit : value;
}

// Preserve a linear middle, then compress the last part of the drag so a
// fast hand can ease into the edge instead of hitting a hard stop.
static double travel_progress(int dx,int dead,int distance){
    int travel=abs(dx)-dead;
    if(travel<=0)return 0;
    double u=0.56*travel/(distance>dead ? distance-dead : 1);
    if(u>0.78)u=0.78+0.20*(u-0.78)/(0.20+u-0.78);
    return dx<0 ? -u : u;
}

static void glide_target(Glide *g,double x,double now){
    if(!g->next && g->shown!=x){
        g->last=now;
        g->next=now+FRAME_SECONDS;
    }
    g->target=x;
}

// Two time-based low-pass stages. Bound the first step after a long stall
// and skip missed ticks rather than posting a catch-up burst to WindowServer.
static double glide_tick(Glide *g,double now){
    double dt=now-g->last;
    if(dt<=0)return g->shown;
    if(dt>0.016)dt=0.016;
    double gain=1-exp(-dt/0.011);
    g->stage+=gain*(g->target-g->stage);
    double step=gain*(g->stage-g->shown);
    g->shown+=clamp_value(step,dt*14);
    g->last=now;
    g->next+=FRAME_SECONDS;
    if(g->next<=now+0.002)g->next=now+FRAME_SECONDS;
    if(fabs(g->target-g->shown)<0.0005 && fabs(g->target-g->stage)<0.0005){
        g->shown=g->stage=g->target;
        g->next=0;
    }
    return g->shown;
}
