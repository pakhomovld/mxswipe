// MXSwipe — MX Vertical Bluetooth, HID++ REPROG_CONTROLS_V4
#include <stdio.h>
#include <stdint.h>
#include <string.h>
#include <stdlib.h>
#include <stdbool.h>
#include <signal.h>
#include <time.h>
#include <pthread.h>
#include <unistd.h>
#define DPI 0xfd
#define VIRTUAL 0xd7
#include "mx.h"
#include "smoothing.h"
Config mx = {.sensitivity=55, .smoothDistance=DEFAULT_DISTANCE, .map={MISSION,RIGHT,LEFT,OFF,OFF}, .battery=NO_BATTERY};
static int mapped(int slot){
    return atomic_load(&mx.map[slot]);
}
static int charge(int format, int pct, int levels){
    if(pct>=1 && pct<=100)return pct;
    if(format==0x1004){
        switch(levels){case 1:return CRITICAL;case 2:return LOW;case 4:return GOOD;case 8:return FULL;}
    }
    return NO_BATTERY;
}
static bool valid_dpi(int value){return value>=400 && value<=4000 && value%50==0;}
static int threshold=55;
static atomic_uint generation;
static void frame(int phase,double position,double velocity,unsigned epoch);
static int slop(void){
    int value=threshold/4;
    if(value<18)value=18;
    if(value>=threshold)value=threshold-1;
    return value>20 ? 20 : value;
}
static bool other, recovery=true;
static struct {
    int cid,x,y,peak;
    bool fired,inferred,dragging;
    int orientation,distance,dead;
    unsigned epoch;
    double position,velocity,changed,anchor;
    double start,last;
} gesture;
static unsigned resets,orphans,taps,swipes,weak;
static int word(const uint8_t *p){return p[0]*256+p[1];}
static void clear_gesture(void){
    if(gesture.dragging)frame(MX_CANCEL,gesture.position,0,gesture.epoch);
    memset(&gesture,0,sizeof gesture);
}
// Sample velocity over a short window instead of deriving the release
// speed from the final Bluetooth packet (which may be tiny or delayed).
static void track(double now){
    double x=gesture.orientation*travel_progress(gesture.x,gesture.dead,gesture.distance);
    if(gesture.dragging && gesture.position==x)return;
    double dt=now-gesture.changed;
    if(dt>=0.008){
        double v=clamp_value((x-gesture.anchor)/dt,6);
        double weight=1-exp(-dt/0.033);
        gesture.velocity+=weight*(v-gesture.velocity);
        gesture.anchor=x;
        gesture.changed=now;
    }
    gesture.position=x;
    frame(gesture.dragging ? MX_CHANGE : MX_BEGIN,x,0,gesture.epoch);
    gesture.dragging=true;
}
static void release_drag(double now){
    double idle=now-gesture.changed;
    double speed=clamp_value(gesture.velocity,5);
    if(idle>0.025)speed*=exp(-(idle-0.025)/0.035);
    if(idle>=0.12)speed=0;
    double forward=gesture.position>0 ? speed : -speed;
    double progress=fabs(gesture.position);
    // A short, deliberate flick can complete. Settled drags use distance,
    // and a decisive reversal or a return to the origin always cancels.
    bool commit=(progress>=0.50 && forward> -1.2) ||
                (progress>=0.22 && forward>=2.0 && progress+0.09*forward>=0.50);
    if(forward<0)speed=0;
    printf("RELEASE dx=%d travel=%d speed=%.2f\n",gesture.x,gesture.distance,speed);
    frame(commit ? MX_END : MX_CANCEL,gesture.position,commit ? speed : 0,gesture.epoch);
    if(commit)swipes++;
    gesture.dragging=false;
    clear_gesture();
}
static void expire(double now){
    if(gesture.cid && now-gesture.last>(gesture.dragging ? 2.5 : 0.65)){
        printf("RESET idle dx=%d dy=%d fired=%d (no tap)\n",gesture.x,gesture.y,gesture.fired);
        ++resets;clear_gesture();
    }
}
// IOKit may include or strip the report ID. Reject all other frame sizes.
static int normalize(uint32_t id,const uint8_t *src,long n,uint8_t out[20]){
    int size=id==17?20:id==16?7:0;
    if(!size || !src)return 0;
    if(n==size-1){
        out[0]=(uint8_t)id;
        memcpy(out+1,src,(size_t)n);
    }else if(n==size && src[0]==id){
        memcpy(out,src,(size_t)n);
    }else return 0;
    return size;
}
static int motion(const uint8_t *p,int n,double now,bool active,unsigned epoch){
    if(!p || !((n==20 && p[0]==17) || (n==7 && p[0]==16)))return 0;
    expire(now);
    if(p[3]==0){
        int cid=0;
        bool extra=false;
        for(int i=4;i+1<n && i<12;i+=2){
            int k=word(p+i);
            if(k==DPI || (!active && k==VIRTUAL))cid=k;
            else if(k)extra=true;
        }
        bool previouslyOther=other;
        other=extra;
        if(cid){
            if(gesture.cid && !previouslyOther && !extra &&
               now-gesture.last>0.115){
                puts("RESYNC new DOWN without UP");clear_gesture();
            }
            if(!gesture.cid){
                gesture.cid=cid;gesture.start=gesture.last=now;
                int east=mapped(EAST);
                if(active && !extra && mx.smooth && (east==LEFT || east==RIGHT) && mapped(WEST)==-east){
                    gesture.orientation=east;
                    gesture.distance=mx.smoothDistance;
                    gesture.dead=gesture.distance>18 ? 18 : gesture.distance-1;
                    gesture.epoch=epoch;
                    gesture.changed=now;
                }
                printf("DOWN cid=%04x\n",cid);
            }
            return 0;
        }
        if(!gesture.cid)return 0;
        double age=now-gesture.start;
        if(gesture.dragging){
            if(extra || previouslyOther)clear_gesture();
            else release_drag(now);
            return 0;
        }
        int limit=gesture.orientation ? gesture.dead : slop();
        bool tap=!gesture.fired && !gesture.inferred && !extra && !previouslyOther &&
                 age<=0.38 && gesture.peak<=limit;
        printf("UP dx=%d dy=%d %.0fms%s\n",gesture.x,gesture.y,age*1000,
               tap?" TAP":gesture.fired?"":" CANCEL");
        if(tap)taps++;
        else if(!gesture.fired)weak++;
        clear_gesture();
        return tap?mapped(TAP):0;
    }
    if(p[3]!=0x10 || n<8)return 0;
    int dx=(int16_t)word(p+4),dy=(int16_t)word(p+6);
    if(!gesture.cid){
        if(!active || mx.smooth || other || !recovery || (!dx&&!dy))return 0;
        // RawXY is a diverted HID++ stream. Ordinary pointer reports never enter here.
        gesture.cid=DPI;gesture.inferred=true;gesture.start=now;
        orphans++;puts("RAW without DOWN (swipe only)");
    }
    gesture.last=now;
    if(gesture.fired)return 0;
    // Keep abs() and both direction tests in range even during long diagonal motion.
    const int64_t limit=1048576;
    int64_t x=(int64_t)gesture.x+dx, y=(int64_t)gesture.y+dy;
    if(x < -limit || x > limit || y < -limit || y > limit){
        if(gesture.dragging){
            frame(MX_CANCEL,gesture.position,0,gesture.epoch);
            gesture.dragging=false;
        }
        gesture.fired=true; // Ignore the rest of this press, including the tap.
        return 0;
    }
    gesture.x=(int)x;gesture.y=(int)y;
    int ax=abs(gesture.x),ay=abs(gesture.y);
    if(ax>gesture.peak)gesture.peak=ax;
    if(ay>gesture.peak)gesture.peak=ay;
    if(gesture.dragging || (gesture.orientation && ax>gesture.dead && ax*2>ay*3)){
        track(now);
        return 0;
    }
    if(!gesture.orientation && ax>=threshold && ax*2>ay*3){
        gesture.fired=true;swipes++;
        puts(gesture.x>0?"RIGHT":"LEFT");
        return mapped(gesture.x>0?EAST:WEST);
    }
    if(ay>=threshold && ay*2>ax*3){
        int key=mapped(gesture.y>0?SOUTH:NORTH);
        if(key){gesture.fired=true;swipes++;return key;}
    }
    return 0;
}
static int keycode(int action){return action==EXPOSE?125:action==MISSION?126:action==LEFT?123:action==RIGHT?124:-1;}
#ifndef TEST
static volatile sig_atomic_t stop;
#endif
static double seconds(void){
    struct timespec t; clock_gettime(CLOCK_MONOTONIC,&t);
    return t.tv_sec+t.tv_nsec/1e9;
}
static bool permitted(unsigned epoch){
    return !mx.paused && !mx.quit && !mx.reconnect && generation==epoch;
}
static bool send_key(int direction,unsigned epoch);
static pthread_mutex_t lock=PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t wake=PTHREAD_COND_INITIALIZER;
static struct action {
    int key,phase;
    double when,position,velocity;
    unsigned epoch;
} jobs[8];
static unsigned head,tail,posted,failed,skipped;
static bool closing,busy;
// The input thread owns gesture state. Invalidate work without touching that state
// from the menu thread or holding the queue lock during WindowServer calls.
static void invalidate_locked(void){
    generation++;
    skipped+=tail-head;
    head=tail;
    pthread_cond_signal(&wake);
}
void mx_set_smooth(bool enabled){
    pthread_mutex_lock(&lock);
    mx.smooth=enabled;
    invalidate_locked();
    pthread_mutex_unlock(&lock);
}
void mx_pause(bool pause){
    pthread_mutex_lock(&lock);
    mx.paused=pause;
    invalidate_locked();
    pthread_mutex_unlock(&lock);
}
static void enqueue(int key,double now,unsigned epoch){
    pthread_mutex_lock(&lock);
    if(closing || tail-head>=8 || !permitted(epoch) || keycode(key)<0)skipped++;
    else{
        jobs[tail++%8]=(struct action){.key=key,.when=now,.epoch=epoch};
        pthread_cond_signal(&wake);
    }
    pthread_mutex_unlock(&lock);
}
// A single output worker serializes keyboard and Dock calls. Replace only
// adjacent changes, preserving the begin and terminal frames in order.
static void frame(int phase,double position,double velocity,unsigned epoch){
    struct action event={.phase=phase,.when=seconds(),.epoch=epoch,
                         .position=position,.velocity=velocity};
    pthread_mutex_lock(&lock);
    if(!closing && permitted(epoch)){
        if(phase==MX_CHANGE && head!=tail && jobs[(tail-1)%8].phase==MX_CHANGE){
            jobs[(tail-1)%8]=event;
        }else if(tail-head<8){
            jobs[tail++%8]=event;
            pthread_cond_signal(&wake);
        }else{
            // A dropped terminal event must never strand the Dock.
            invalidate_locked();
        }
    }
    pthread_mutex_unlock(&lock);
}

typedef struct {
    bool live,fallback,ending;
    unsigned epoch;
    Glide glide;
    double speed,deadline;
} Output;

static void cancel_output(Output *out){
    if(out->live)mx_dock_post(MX_CANCEL,out->glide.shown,0);
    *out=(Output){0};
}
static bool finish_output(Output *out){
    bool ok=mx_dock_post(MX_END,out->glide.shown,out->speed);
    if(!ok)cancel_output(out);
    else *out=(Output){0};
    return ok;
}
static bool render(Output *out,double now){
    if(!out->live || !permitted(out->epoch)){
        cancel_output(out);
        return false;
    }
    Glide *g=&out->glide;
    double previous=g->shown;
    double x=glide_tick(g,now);
    if(previous!=x && !mx_dock_post(MX_CHANGE,x,0)){
        g->shown=previous;
        cancel_output(out);
        return false;
    }
    // Hand a fast flick to the Dock once it is clearly across the midpoint.
    // Finish at the displayed position, never jump to the final raw sample.
    bool fling=x*out->speed>0 && fabs(x)>=0.5 && fabs(out->speed)>1.0;
    if(out->ending && (fling || !g->next || fabs(g->target-x)<0.01 || now>=out->deadline)){
        if(x*g->target<=0){cancel_output(out);return false;}
        return finish_output(out);
    }
    return true;
}

static bool deliver(Output *out,struct action a){
    double now=seconds();
    if(!permitted(a.epoch) || now-a.when>0.45){
        cancel_output(out);
        return false;
    }
    if(!a.phase)return send_key(a.key,a.epoch);
    if(a.phase==MX_BEGIN){
        cancel_output(out);
        out->epoch=a.epoch;
        double first=clamp_value(a.position,0.002);
        out->glide.shown=out->glide.stage=first;
        out->live=mx_dock_post(MX_BEGIN,first,0);
        out->fallback=!out->live;
        if(out->live)glide_target(&out->glide,a.position,seconds());
        else puts("Dock unavailable, using shortcuts on release");
        return true;
    }
    if(out->epoch!=a.epoch)return false;
    if(out->fallback){
        if(a.phase==MX_CHANGE)return true;
        *out=(Output){0};
        return a.phase==MX_CANCEL || send_key(a.position>0 ? RIGHT : LEFT,a.epoch);
    }
    if(!out->live)return false;
    if(a.phase==MX_CANCEL){
        cancel_output(out);
        return true;
    }
    glide_target(&out->glide,a.position,now);
    if(a.phase==MX_END){
        out->speed=a.velocity;
        out->ending=true;
        out->deadline=now+0.067;
        if(!out->glide.next)return finish_output(out);
    }
    return true;
}

// Called with the queue lock held. A new sample, pause or shutdown wakes
// this wait. No timer runs while the mouse and desktop are stationary.
static void wait_frame(double delay){
    if(delay<=0)return;
    struct timespec timeout={0,(long)(delay*1e9)};
#ifdef __APPLE__
    pthread_cond_timedwait_relative_np(&wake,&lock,&timeout);
#else
    struct timespec stamp;
    clock_gettime(CLOCK_REALTIME,&stamp);
    stamp.tv_nsec+=timeout.tv_nsec;
    if(stamp.tv_nsec>=1000000000L){stamp.tv_sec++;stamp.tv_nsec-=1000000000L;}
    pthread_cond_timedwait(&wake,&lock,&stamp);
#endif
}
static void handle_motion(const uint8_t *p,int n,double now,bool active){
    static unsigned seen;
    static bool need_button;
    unsigned epoch=generation;
    if(seen!=epoch){
        clear_gesture();
        other=false;
        seen=epoch;
        need_button=true;
    }
    if(!permitted(epoch))return;
    // After a pause/reconnect, do not infer a swipe from leftover motion.
    if(need_button){
        if(p[3]!=0)return;
        need_button=false;
    }
    int dir=motion(p,n,now,active,epoch);
    if(dir && active)enqueue(dir,now,epoch);
}
// No IOKit calls on this thread. Never hold lock while posting to WindowServer.
static void *worker(void *unused){
    (void)unused;
    Output out={0};
    pthread_mutex_lock(&lock);
    for(;;){
        if((out.live || out.fallback) && (closing || out.epoch!=generation)){
            pthread_mutex_unlock(&lock);
            cancel_output(&out);
            pthread_mutex_lock(&lock);
            continue;
        }
        if(closing)break;
        if(out.live && out.glide.next){
            double now=seconds();
            if(now>=out.glide.next){
                pthread_mutex_unlock(&lock);
                bool ok=render(&out,now);
                pthread_mutex_lock(&lock);
                if(!ok)failed++;
                continue;
            }
            if(head==tail || out.ending){
                wait_frame(out.glide.next-now);
                continue;
            }
        }
        if(head==tail){pthread_cond_wait(&wake,&lock);continue;}
        struct action a=jobs[head++%8];
        if(!a.phase && (!permitted(a.epoch) || seconds()-a.when>0.45)){skipped++;continue;}
        busy=true;
        pthread_mutex_unlock(&lock);
        bool ok=deliver(&out,a);
        double ms=(seconds()-a.when)*1000;
        pthread_mutex_lock(&lock);
        if(ok)posted++;else failed++;
        busy=false;
        pthread_mutex_unlock(&lock);
        if(a.phase){
            if(!ok || a.phase!=MX_CHANGE)
                printf("DOCK %s %.3f%s\n",a.phase==MX_BEGIN?"begin":a.phase==MX_END?"end":
                       a.phase==MX_CANCEL?"cancel":"change",a.position,ok?"":" failed");
        }else printf("%s Ctrl+%s %.1fms\n",ok?"POSTED":"FAILED",
            a.key==EXPOSE?"Down":a.key==MISSION?"Up":a.key==LEFT?"Left":"Right",ms);
        pthread_mutex_lock(&lock);
    }
    pthread_mutex_unlock(&lock);
    return NULL;
}
static void close_worker(void){
    pthread_mutex_lock(&lock);closing=true;invalidate_locked();
    pthread_cond_signal(&wake);pthread_mutex_unlock(&lock);
}
#ifdef TEST
#include "tests.h"
#else
#include <IOKit/hid/IOHIDManager.h>
#include <IOKit/hid/IOHIDKeys.h>
#include <ApplicationServices/ApplicationServices.h>
static volatile sig_atomic_t rearm;
// Report transitions, not every retry of a sleeping or disconnected device.
static void report_state(const char *what, unsigned code){
    static const char *previous;
    static unsigned last;
    if(previous && !strcmp(previous,what) && last==code)return;
    previous=what;last=code;
    fprintf(stderr,"MXSwipe[%d] %s",(int)getpid(),what);
    if(code)fprintf(stderr," (0x%08x)",code);
    fputc('\n',stderr);
}
static const char *reason;
static unsigned reasonCode;
static void done(int sig){(void)sig;stop=1;}
static void again(int sig){(void)sig;rearm=1;}
static IOHIDDeviceRef mouse;
static uint8_t feature,addr,rx[4096],reply[20],expected[3];
static int status,replySize;
static bool active,ready,removed;
static double lastInput;
static unsigned buttons,xy;
static bool send_key(int direction,unsigned epoch){
    if(keycode(direction)<0)return false;
    CGKeyCode arrow=keycode(direction);
    CGKeyCode keys[]={59,arrow,arrow,59};
    CGEventFlags ctrl=kCGEventFlagMaskControl;
    CGEventFlags nav=ctrl|kCGEventFlagMaskSecondaryFn|kCGEventFlagMaskNumericPad;
    CGEventFlags flags[]={ctrl,nav,nav,0};
    CGEventSourceRef source=CGEventSourceCreate(kCGEventSourceStateHIDSystemState);
    if(!source){puts("CGEventSource error");return false;}
    CGEventRef events[4]={0};
    bool ok=true;
    for(int i=0;i<4;i++){
        events[i]=CGEventCreateKeyboardEvent(source,keys[i],i<2);
        if(!events[i]){puts("CGEvent error");ok=false;break;}
        CGEventSetFlags(events[i],flags[i]);
    }
    // Once a chord starts, finish both key releases even if the user pauses.
    if(!permitted(epoch))ok=false;
    if(ok)for(int i=0;i<4;i++)CGEventPost(kCGHIDEventTap,events[i]);
    for(int i=0;i<4;i++)if(events[i])CFRelease(events[i]);
    CFRelease(source);
    return ok;
}
static void unplug(void *c,IOReturn r,void *s){removed=true;}
static void input(void *c,IOReturn r,void *s,IOHIDReportType t,uint32_t id,
                  uint8_t *p,CFIndex n){
    if(r || removed || t!=kIOHIDReportTypeInput || c!=mouse)return;
    uint8_t tmp[20];
    n=normalize(id,p,n,tmp);
    if(!n)return;
    p=tmp;
    if(!status && !memcmp(p+1,expected,3)){
        memset(reply,0,sizeof reply); memcpy(reply,p,n);replySize=(int)n;status=1;return;
    }
    if(!status && p[1]==expected[0] && p[2]==255 &&
       p[3]==expected[1] && p[4]==expected[2]){
        printf("HID++ error %02x\n",p[5]);status=-1;return;
    }
    if(ready && p[1]==addr && p[2]==feature){
        double now=seconds();
        if(p[3]==0 || p[3]==16)lastInput=now;
        handle_motion(p,(int)n,now,active);
        if(p[3]==0) buttons++;
        if(p[3]==0x10) xy++;
    }
}
static bool request(int f,int fn,int a,int b,int flags){
    if(removed)return false;
    static unsigned token=8;
    token=token%15+1;
    uint8_t q[20]={17,addr,f,(fn<<4)|token,a,b,flags};
    memcpy(expected,q+1,3);status=0;
    IOReturn err=IOHIDDeviceSetReport(mouse,kIOHIDReportTypeOutput,17,q,sizeof q);
    if(err){printf("write error 0x%x\n",(unsigned)err);return false;}
    double until=seconds()+0.65;
    while(!status && !removed && seconds()<until)
        CFRunLoopRunInMode(kCFRunLoopDefaultMode,0.02,true);
    return status==1;
}
static bool connect_mouse(IOHIDDeviceRef device){
    CFStringRef name=IOHIDDeviceGetProperty(device,CFSTR(kIOHIDProductKey));
    CFStringRef transport=IOHIDDeviceGetProperty(device,CFSTR(kIOHIDTransportKey));
    if(!name || !transport || !CFStringHasPrefix(transport,CFSTR("Bluetooth")) ||
       CFStringFind(name,CFSTR("MX Vertical"),kCFCompareCaseInsensitive).location==kCFNotFound)
        return false;
    puts("MX Vertical Bluetooth");
    IOReturn err=IOHIDDeviceOpen(device,kIOHIDOptionsTypeNone);
    if(err){reason="DEVICE_OPEN_FAILED";reasonCode=(unsigned)err;return false;}
    reason="HIDPP_NO_RESPONSE";reasonCode=0;
    mouse=device;removed=false;
    IOHIDDeviceScheduleWithRunLoop(mouse,CFRunLoopGetCurrent(),kCFRunLoopDefaultMode);
    IOHIDDeviceRegisterInputReportCallback(mouse,rx,sizeof rx,input,mouse);
    IOHIDDeviceRegisterRemovalCallback(mouse,unplug,NULL);
    int ids[]={255,1,0};
    for(int i=0;i<3 && !stop && !removed;i++){
        addr=ids[i];
        if(request(0,0,0x1b,4,0) && reply[4]){
            feature=reply[4];printf("HID++ addr=%02x feature=%02x\n",addr,feature);
            return true;
        }
    }
    IOHIDDeviceUnscheduleFromRunLoop(mouse,CFRunLoopGetCurrent(),kCFRunLoopDefaultMode);
    IOHIDDeviceClose(mouse,0);mouse=NULL;return false;
}

static int index_for(int id){
    if(request(0,0,id>>8,id&255,0))return reply[4];
    return 0;
}
static int batteryIndex,batteryType,dpiIndex;
static void read_battery(void){
    if(!batteryIndex){
        batteryType=0x1000;
        batteryIndex=index_for(batteryType);
        if(!batteryIndex){
            batteryType=0x1004;
            batteryIndex=index_for(batteryType);
        }
    }
    if(batteryIndex && request(batteryIndex,batteryType==0x1004,0,0,0))
        mx.battery=charge(batteryType,reply[4],reply[5]);
    else mx.battery=NO_BATTERY;
}
static int read_dpi(void){
    if(!dpiIndex)dpiIndex=index_for(0x2201);
    if(!dpiIndex || !request(dpiIndex,2,0,0,0) || replySize<7 || reply[4]!=0)return 0;
    int current=word(reply+5);
    if(!current && replySize>=9)current=word(reply+7);
    return current>=400 && current<=4000 ? current : 0;
}
static void change_dpi(int value){
    if(!mx.dpi || !valid_dpi(value) || !dpiIndex){mx.dpiError=1;return;}
    bool sent=request(dpiIndex,3,0,value>>8,value&255);
    int actual=read_dpi();
    mx.dpi=actual;
    mx.dpiError=!sent || actual!=value;
}
static void session(bool gui){
    removed=ready=false;mouse=NULL;feature=0;
    batteryIndex=dpiIndex=0;other=false;lastInput=0;
    mx.dpi=0;mx.dpiError=0;mx.battery=NO_BATTERY;mx.setDpi=0;
    clear_gesture();
    IOHIDManagerRef manager=IOHIDManagerCreate(NULL,0);
    int vendor=0x046d;
    CFNumberRef num=CFNumberCreate(NULL,kCFNumberIntType,&vendor);
    const void *keys[]={CFSTR(kIOHIDVendorIDKey)},*values[]={num};
    CFDictionaryRef match=CFDictionaryCreate(NULL,keys,values,1,
        &kCFTypeDictionaryKeyCallBacks,&kCFTypeDictionaryValueCallBacks);
    IOHIDManagerSetDeviceMatching(manager,match);
    IOReturn opened=IOHIDManagerOpen(manager,0);
    reason=opened?"HID_MANAGER_OPEN_FAILED":"BLUETOOTH_MOUSE_NOT_FOUND";
    reasonCode=(unsigned)opened;
    CFRelease(num);CFRelease(match);
    CFSetRef devices=IOHIDManagerCopyDevices(manager);
    if(devices){
        CFIndex count=CFSetGetCount(devices);
        const void **list=calloc(count+1,sizeof(void*));
        CFSetGetValues(devices,list);
        for(int i=0;i<count;i++)if(connect_mouse((IOHIDDeviceRef)list[i]))break;
        free(list); CFRelease(devices);
    }

    int old=-1;
    if(!mouse){
        if(!CGPreflightListenEventAccess())report_state("CHECK_INPUT_MONITORING",reasonCode);
        else report_state(reason,reasonCode);
        goto cleanup;
    }
    if(active){
        if(!request(feature,2,0,DPI,0) || word(reply+4)!=DPI){
            report_state("HIDPP_BUTTON_READ_FAILED",0);goto cleanup;
        }
        old=reply[6]&0x11;
        if(!request(feature,3,0,DPI,0x33)){
            report_state("HIDPP_BUTTON_SETUP_FAILED",0);goto cleanup;
        }
    }
    ready=true;
    mx.state=CONNECTED;
    report_state("READY",0);
    double nextBattery=seconds()+0.6;
    bool initial=true;
    while(!stop && !mx.quit && !removed && !mx.reconnect){
        CFRunLoopRunInMode(kCFRunLoopDefaultMode,0.05,true);
        double now=seconds();
        expire(now);
        if(removed || stop || mx.quit || gesture.cid || now-lastInput<0.35)continue;
        if(rearm){
            rearm=0;
            if(!request(feature,3,0,DPI,0x33))break;
        }
        threshold=mx.sensitivity;
        if(!gui)continue;
        int value=atomic_exchange(&mx.setDpi,0);
        if(value)change_dpi(value);
        bool refresh=atomic_exchange(&mx.refresh,false);
        if(refresh || now>=nextBattery){
            read_battery();
            if(initial || refresh){mx.dpi=read_dpi();initial=false;}
            nextBattery=now+300;
        }
    }
cleanup:
    if(removed)report_state("MOUSE_DISCONNECTED",0);
    ready=false;
    pthread_mutex_lock(&lock);invalidate_locked();pthread_mutex_unlock(&lock);
    mx.state=WAIT;
    if(mouse){
        if(old>=0 && !removed){
            if(!request(feature,3,0,DPI,old|0x22) && !removed){
                if(request(feature,3,0,DPI,old|0x22))
                    fprintf(stderr,"MXSwipe: button restored on retry.\n");
                else if(!removed)
                    fprintf(stderr,"MXSwipe: restore failed; power-cycle mouse.\n");
            }
        }
        IOHIDDeviceUnscheduleFromRunLoop(mouse,CFRunLoopGetCurrent(),kCFRunLoopDefaultMode);
        IOHIDDeviceClose(mouse,0);
        mouse=NULL;
    }
    IOHIDManagerClose(manager,0);CFRelease(manager);
}
void *engine(void *unused){
    (void)unused;
    pthread_t keys;
    if(pthread_create(&keys,NULL,worker,NULL)){report_state("KEY_WORKER_FAILED",0);mx.finished=true;return NULL;}
    fprintf(stderr,"MXSwipe[%d] Accessibility=%s InputMonitoring=%s\n",(int)getpid(),
        CGPreflightPostEventAccess()?"yes":"no", CGPreflightListenEventAccess()?"yes":"no");
    active=true;
    recovery=getenv("MX_STRICT")==NULL;
    while(!stop && !mx.quit){
        mx.reconnect=false;
        threshold=mx.sensitivity;
        if(!CGPreflightPostEventAccess()){
            mx.state=ACCESS;
            report_state("ACCESSIBILITY_REQUIRED: allow the installed MXSwipe.app, then restart",0);
        }
        else session(true);
        if(mx.state==WAIT)mx.state=RETRY;
        for(int i=0;i<40 && !stop && !mx.quit && !mx.reconnect;i++)usleep(100000);
    }
    close_worker();pthread_join(keys,NULL);mx.finished=true;return NULL;
}
int main(int argc,char **argv){
    setbuf(stdout,NULL);
    signal(SIGUSR1,again);signal(SIGINT,done);signal(SIGTERM,done);signal(SIGHUP,done);
    if(argc==1 || !strcmp(argv[1],"service") || !strncmp(argv[1],"-psn",4)){
        freopen("/dev/null","w",stdout);
        report_state("STARTING menu",0);
        return menu_main();
    }
    bool smooth=!strcmp(argv[1],"smooth");
    if(smooth || !strcmp(argv[1],"run") || !strcmp(argv[1],"watch")){
        active=smooth || !strcmp(argv[1],"run");
        if(smooth){
            mx.smooth=mx_dock_available();
            puts(mx.smooth ? "Smooth Spaces beta enabled" : "DockSwipe unavailable on this Mac. Using shortcuts.");
        }
        if(argc>3)return 1;
        if(argc==3){
            char *end;
            long value=strtol(argv[2],&end,10);
            if(*end || value<10 || value>2000)return 1;
            if(smooth)mx.smoothDistance=(int)value;
            else threshold=(int)value;
        }
        if(mx.smooth)printf("Smooth travel %d · paced output up to 120 Hz\n",(int)mx.smoothDistance);
        mx.sensitivity=threshold;
        if(active){
            pthread_t th;
            if(!CGPreflightPostEventAccess() && !CGRequestPostEventAccess()){
                fprintf(stderr,"Allow Accessibility for your terminal, then reopen it and retry.\n");
                return 1;
            }
            if(pthread_create(&th,NULL,worker,NULL))return 1;
            session(false);
            close_worker();
            pthread_join(th,NULL);
        }else{
            session(false);
        }
        return stop?0:2;
    }
    puts("mxswipe run|watch [threshold] or mxswipe smooth [travel]");return 1;
}
#endif
