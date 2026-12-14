// Horizontal DockSwipe transport adapted from Matt Stallone's MXSwipe (MIT).
// See THIRD_PARTY_NOTICES.txt. These layouts are private and version-specific.
#import <Cocoa/Cocoa.h>
#import <ApplicationServices/ApplicationServices.h>
#include <dlfcn.h>
#include <math.h>
#include <string.h>
#include "mx.h"

@protocol MXHIDFields
- (instancetype)initWithType:(uint32_t)type timestamp:(uint64_t)timestamp senderID:(uint64_t)sender;
- (void)setOptions:(uint32_t)options;
- (void)setIntegerValue:(NSInteger)value forField:(uint32_t)field;
- (void)setDoubleValue:(double)value forField:(uint32_t)field;
- (void)appendEvent:(id)event;
@end

typedef void (*AttachHID)(CGEventRef, CFTypeRef);
static AttachHID attach;
static Class hid;
static NSInteger layout;
bool mx_dock_available(void){
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSInteger major=NSProcessInfo.processInfo.operatingSystemVersion.majorVersion;
        if(major==26){layout=26;return;}
        if(major!=27)return;
        void *sky=dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight",RTLD_LOCAL|RTLD_LAZY);
        if(!sky)return;
        attach=(AttachHID)dlsym(sky,"SLEventSetIOHIDEvent");
        Class c=NSClassFromString(@"HIDEvent");
        if(!attach || !c)return;
        SEL required[]={@selector(initWithType:timestamp:senderID:),@selector(setOptions:),
            @selector(setIntegerValue:forField:),@selector(setDoubleValue:forField:),@selector(appendEvent:)};
        for(size_t i=0;i<sizeof required/sizeof required[0];i++)
            if(![c instancesRespondToSelector:required[i]])return;
        hid=c;layout=27;
    });
    return layout!=0;
}

static uint32_t floatBits(float value){
    uint32_t bits;
    memcpy(&bits,&value,sizeof bits);
    return bits;
}

static bool postPair(int phase,double x,double speed){
    CGEventRef dock=CGEventCreate(NULL), gesture=CGEventCreate(NULL);
    if(!dock || !gesture){
        if(dock)CFRelease(dock);
        if(gesture)CFRelease(gesture);
        return false;
    }
    uint32_t axis=1;
    float encoded;
    memcpy(&encoded,&axis,sizeof encoded);
    CGEventSetDoubleValueField(gesture,55,29);
    CGEventSetDoubleValueField(gesture,41,33231);
    const struct {CGEventField field;double value;} fields[]={
        {55,30},{110,23},{41,33231},{132,phase},{134,phase},{124,x},
        {119,encoded},{139,encoded},{123,1},{165,1}
    };
    for(size_t i=0;i<sizeof fields/sizeof fields[0];i++)
        CGEventSetDoubleValueField(dock,fields[i].field,fields[i].value);
    CGEventSetIntegerValueField(dock,135,floatBits((float)x));
    CGEventSetIntegerValueField(dock,136,1);
    if(phase==MX_END || phase==MX_CANCEL){
        CGEventSetDoubleValueField(dock,129,speed);
        CGEventSetDoubleValueField(dock,130,speed);
    }
    CGEventPost(kCGSessionEventTap,dock);
    CGEventPost(kCGSessionEventTap,gesture);
    CFRelease(dock);CFRelease(gesture);
    return true;
}

static bool postHID(int phase,double x,double speed){
    // The Dock applies natural scrolling to HID distance, but not to velocity.
    // All calls come from the output worker, including cancellations.
    static BOOL natural;
    if(phase==MX_BEGIN){
        id setting=[NSUserDefaults.standardUserDefaults objectForKey:@"com.apple.swipescrolldirection"];
        natural=setting ? [setting boolValue] : YES;
    }
    const uint32_t swipe=23U<<16,velocity=9U<<16;
    id<MXHIDFields> frame=[[hid alloc] initWithType:23 timestamp:0 senderID:0];
    if(!frame)return false;
    [frame setOptions:(uint32_t)phase<<24];
    [frame setIntegerValue:1 forField:swipe+1];
    [frame setIntegerValue:3 forField:swipe+5];
    [frame setDoubleValue:natural ? -x : x forField:swipe+2];
    if(phase==MX_END || phase==MX_CANCEL){
        id<MXHIDFields> v=[[hid alloc] initWithType:9 timestamp:0 senderID:0];
        if(!v)return false;
        [v setDoubleValue:speed forField:velocity];
        [v setDoubleValue:speed forField:velocity+1];
        [v setDoubleValue:0 forField:velocity+2];
        [frame appendEvent:v];
    }
    CGEventRef event=CGEventCreate(NULL);
    if(!event)return false;
    CGEventSetType(event,(CGEventType)30);
    attach(event,(__bridge CFTypeRef)frame);
    CGEventPost(kCGSessionEventTap,event);
    CFRelease(event);
    return true;
}

bool mx_dock_post(int phase,double x,double speed){
    @autoreleasepool {
        if(!mx_dock_available() || !isfinite(x) || !isfinite(speed))return false;
        if(phase==MX_BEGIN && !CGPreflightPostEventAccess())return false;
        return layout==26 ? postPair(phase,x,speed) : postHID(phase,x,speed);
    }
}
