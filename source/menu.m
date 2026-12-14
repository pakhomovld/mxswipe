#import <Cocoa/Cocoa.h>
#import <ApplicationServices/ApplicationServices.h>
#import <ServiceManagement/ServiceManagement.h>
#include <pthread.h>
#include "mx.h"

static NSString *bindingKey(int i){return [NSString stringWithFormat:@"binding%d",i];}
static NSArray *names(void){return @[@"Off",@"Next Space",@"Mission Control",@"App Exposé",@"Previous Space"];}
static int commands[]={OFF,RIGHT,MISSION,EXPOSE,LEFT};
static int defaults[]={MISSION,RIGHT,LEFT,OFF,OFF};
static NSString *chargeText(int n){
    if(n>0)return [NSString stringWithFormat:@"%d%%",n];
    switch(n){
        case CRITICAL:return @"Critical";
        case LOW:return @"Low";
        case GOOD:return @"Good";
        case FULL:return @"Full";
        default:return @"Unavailable";
    }
}
@interface MXMenu : NSObject <NSApplicationDelegate, NSMenuDelegate>
@property(strong) NSStatusItem *item;
@property(strong) NSTimer *timer;
@property BOOL waiting, checking;
@end
@implementation MXMenu
- (void)notice:(NSString *)title body:(NSString *)body {
    NSAlert *a=[NSAlert new];a.messageText=title;a.informativeText=body;
    [NSApp activateIgnoringOtherApps:YES];[a runModal];
}
- (void)setup:(id)sender {
    BOOL access=CGPreflightPostEventAccess(), input=CGPreflightListenEventAccess();
    NSAlert *a=[NSAlert new];
    a.messageText=@"Set up MXSwipe";
    a.informativeText=[NSString stringWithFormat:
        @"Accessibility · %@\nSend shortcuts for Spaces and Mission Control.\n\nInput Monitoring · %@\nRead MX Vertical button and motion reports.\n\nEnable MXSwipe in System Settings. If asked to restart, quit and reopen this copy. You can return here from the mouse menu.\n\n%@",
        access?@"Allowed":@"Check access",input?@"Allowed":@"Check access",NSBundle.mainBundle.bundlePath];
    [a addButtonWithTitle:@"Accessibility"];
    [a addButtonWithTitle:@"Input Monitoring"];
    [a addButtonWithTitle:@"Done"];
    [NSApp activateIgnoringOtherApps:YES];
    NSInteger choice=[a runModal]-NSAlertFirstButtonReturn;
    if(choice==0 || choice==1){
        NSMenuItem *i=[NSMenuItem new];i.tag=choice;[self permission:i];
    }
}
- (void)login:(id)sender {
    if(@available(macOS 13.0,*)){
        SMAppService *service=SMAppService.mainAppService;
        if(service.status==SMAppServiceStatusRequiresApproval){
            [SMAppService openSystemSettingsLoginItems];return;
        }
        NSError *e=nil;
        BOOL ok=service.status==SMAppServiceStatusEnabled?[service unregisterAndReturnError:&e]:[service registerAndReturnError:&e];
        if(!ok)[self notice:@"Could not change login settings" body:e.localizedDescription?:@"Check Login Items in System Settings."];
        else if(service.status==SMAppServiceStatusRequiresApproval)[SMAppService openSystemSettingsLoginItems];
    }
}
- (void)autoUpdates:(NSMenuItem *)i {
    [NSUserDefaults.standardUserDefaults setBool:!i.state forKey:@"autoUpdates"];
    if(!i.state)[self checkUpdates:i];
}
- (void)checkUpdates:(id)sender {
    BOOL manual=sender!=nil;
    NSUserDefaults *d=NSUserDefaults.standardUserDefaults;
    NSTimeInterval now=NSDate.date.timeIntervalSince1970;
    if(self.checking || (!manual && (![d boolForKey:@"autoUpdates"] || now-[d doubleForKey:@"lastCheck"]<86400)))return;
    self.checking=YES;
    NSURL *url=[NSURL URLWithString:@"https://api.github.com/repos/pakhomovld/mxswipe/releases/latest"];
    NSMutableURLRequest *req=[NSMutableURLRequest requestWithURL:url];
    req.timeoutInterval=15;
    [req setValue:@"MXSwipe" forHTTPHeaderField:@"User-Agent"];
    NSURLSession *session=[NSURLSession sessionWithConfiguration:NSURLSessionConfiguration.ephemeralSessionConfiguration];
    [[session dataTaskWithRequest:req completionHandler:^(NSData *data,NSURLResponse *response,NSError *error){
        NSInteger code=[(NSHTTPURLResponse *)response statusCode];
        id json=data && code==200?[NSJSONSerialization JSONObjectWithData:data options:0 error:nil]:nil;
        NSString *tag=[json isKindOfClass:NSDictionary.class]?json[@"tag_name"]:nil;
        BOOL valid=[tag isKindOfClass:NSString.class] && tag.length<=32 && [tag rangeOfString:@"^v[0-9]+([.][0-9]+){1,2}$" options:NSRegularExpressionSearch].location==0;
        dispatch_async(dispatch_get_main_queue(),^{
            self.checking=NO;
            [d setDouble:now forKey:@"lastCheck"];
            if(!valid){
                if(manual)[self notice:@"MXSwipe Updates" body:code==404?@"No public release yet.":error.localizedDescription?:@"Could not read the latest GitHub release."];
                return;
            }
            NSString *current=[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
            if([[tag substringFromIndex:1] compare:current options:NSNumericSearch]!=NSOrderedDescending){
                if(manual)[self notice:@"MXSwipe is up to date" body:current];return;
            }
            if(!manual && [tag isEqualToString:[d stringForKey:@"lastNotice"]])return;
            [d setObject:tag forKey:@"lastNotice"];
            NSAlert *a=[NSAlert new];a.messageText=[@"MXSwipe " stringByAppendingString:tag];
            a.informativeText=@"A new version is available on GitHub. If installed through Homebrew, use brew upgrade --cask mxswipe.";
            [a addButtonWithTitle:@"View Release"];[a addButtonWithTitle:@"Later"];
            if([a runModal]==NSAlertFirstButtonReturn)
                [NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:@"https://github.com/pakhomovld/mxswipe/releases/latest"]];
        });
    }] resume];
    [session finishTasksAndInvalidate];
}
- (void)loadSettings {
    NSUserDefaults *d=NSUserDefaults.standardUserDefaults;
    mx.smooth=[d boolForKey:@"smoothSpaces"] && mx_dock_available();
    NSInteger dist=[d integerForKey:@"smoothDistance"];
    mx.smoothDistance=dist>=100 && dist<=1000 ? (int)dist : DEFAULT_DISTANCE;
    NSInteger t=[d integerForKey:@"threshold"];
    mx.sensitivity=t>=20 && t<=200?(int)t:55;
    for(int i=0;i<SLOTS;i++){
        NSNumber *n=[d objectForKey:bindingKey(i)];
        NSInteger v=[n isKindOfClass:NSNumber.class]?n.integerValue:defaults[i];
        mx.map[i]=(v>=-1 && v<=3)?(int)v:defaults[i];
    }
}
- (void)applicationDidFinishLaunching:(NSNotification *)note {
    for(NSRunningApplication *other in [NSRunningApplication runningApplicationsWithBundleIdentifier:NSBundle.mainBundle.bundleIdentifier]){
        if(other.processIdentifier!=NSProcessInfo.processInfo.processIdentifier && !other.terminated){
            [self notice:@"MXSwipe is already running" body:other.bundleURL.path?:@"Quit the other copy first."];
            mx.finished=true;[NSApp terminate:nil];return;
        }
    }
    [self loadSettings];
    self.item=[NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
    NSImage *image=[NSImage imageWithSystemSymbolName:@"computermouse" accessibilityDescription:@"MXSwipe"];
    if(image)self.item.button.image=image;
    else self.item.button.title=@"MX";
    self.item.button.imagePosition=NSImageLeft;
    NSMenu *menu=[[NSMenu alloc] initWithTitle:@"MXSwipe"];
    menu.delegate=self;
    self.item.menu=menu;
    [self menuNeedsUpdate:menu];
    [NSWorkspace.sharedWorkspace.notificationCenter addObserver:self selector:@selector(retry:) name:NSWorkspaceDidWakeNotification object:nil];
    pthread_t th;
    if(pthread_create(&th,NULL,engine,NULL)){mx.finished=true;[NSApp terminate:nil];return;}
    pthread_detach(th);
    self.timer=[NSTimer scheduledTimerWithTimeInterval:0.75 target:self selector:@selector(tick:) userInfo:nil repeats:YES];
    [self checkUpdates:nil];
    [NSTimer scheduledTimerWithTimeInterval:3600 repeats:YES block:^(NSTimer *timer){[self checkUpdates:nil];}];
    if(!CGPreflightPostEventAccess() || !CGPreflightListenEventAccess())
        dispatch_async(dispatch_get_main_queue(),^{[self setup:nil];});
}
- (void)tick:(NSTimer *)timer {
    if(mx.finished){
        if(self.waiting)[NSApp replyToApplicationShouldTerminate:YES];
        else [NSApp terminate:nil];
        return;
    }
    int level=mx.battery;
    BOOL show=[NSUserDefaults.standardUserDefaults boolForKey:@"showBattery"];
    self.item.button.title=[NSString stringWithFormat:@"%@%@",
        self.item.button.image?@"":@"MX",show && level>0 && mx.state==CONNECTED?
        [@" " stringByAppendingString:chargeText(level)]:@""];
    self.item.button.alphaValue=(mx.paused || mx.state!=CONNECTED)?0.65:1.0;
    self.item.button.toolTip=[NSString stringWithFormat:@"MXSwipe · %@",[self statusLine]];
}
- (NSString *)statusLine {
    switch((int)mx.state){
        case CONNECTED:return mx.paused?@"Gestures Paused":@"MX Vertical · Bluetooth";
        case ACCESS:return @"Allow Accessibility Access";
        case RETRY:return CGPreflightListenEventAccess()?@"Looking for MX Vertical…":@"Check Input Monitoring";
        default:return @"Connecting…";
    }
}
- (NSMenuItem *)add:(NSMenu *)menu title:(NSString *)title action:(SEL)action tag:(NSInteger)tag {
    NSMenuItem *i=[[NSMenuItem alloc] initWithTitle:title action:action keyEquivalent:@""];
    i.target=self;i.tag=tag;[menu addItem:i];return i;
}
- (NSMenu *)sub:(NSMenu *)menu title:(NSString *)title {
    NSMenuItem *item=[self add:menu title:title action:NULL tag:0];
    NSMenu *s=[[NSMenu alloc] initWithTitle:title];item.submenu=s;return s;
}
- (void)menuNeedsUpdate:(NSMenu *)m {
    [m removeAllItems];
    BOOL on=mx.state==CONNECTED;
    [self add:m title:[self statusLine] action:NULL tag:0];
    if(on){
        [self add:m title:[@"Battery · " stringByAppendingString:chargeText(mx.battery)] action:NULL tag:0];
        [self add:m title:@"Refresh Battery and DPI" action:@selector(refresh:) tag:0];
    }
    [m addItem:NSMenuItem.separatorItem];
    BOOL smooth=mx.smooth;
    NSMenu *style=[self sub:m title:smooth ? @"Swipe Mode · Smooth" : @"Swipe Mode · Classic"];
    [self add:style title:@"Classic" action:@selector(setSwipeMode:) tag:0].state=!smooth;
    BOOL available=mx_dock_available();
    [self add:style title:available ? @"Smooth (Beta)" : @"Smooth unavailable"
        action:available ? @selector(setSwipeMode:) : NULL tag:1].state=smooth;
    [style addItem:NSMenuItem.separatorItem];
    [self add:style title:@"Classic switches at the threshold" action:NULL tag:0];
    [self add:style title:@"Smooth follows your hand until release" action:NULL tag:0];
    if(smooth){
        int east=mx.map[EAST];
        if((east!=LEFT && east!=RIGHT) || mx.map[WEST]!=-east){
            [self add:m title:@"Assign opposite Spaces to Left and Right" action:NULL tag:0];
        }
        NSMenu *travel=[self sub:m title:[NSString stringWithFormat:@"Smooth Travel · %d",(int)mx.smoothDistance]];
        for(NSNumber *n in @[@150,@200,@250,@300,@350,@400,@500,@700,@1000]){
            NSString *title=n.intValue==DEFAULT_DISTANCE ? @"350 · Default" : n.stringValue;
            [self add:travel title:title action:@selector(setTravel:) tag:n.integerValue].state=mx.smoothDistance==n.intValue;
        }
        [self add:travel title:@"Higher values require more movement" action:NULL tag:0];
    }
    NSMenu *sense=[self sub:m title:[NSString stringWithFormat:smooth ? @"Shortcut Threshold · %d" : @"Swipe Threshold · %d",(int)mx.sensitivity]];
    for(NSNumber *n in @[@25,@35,@45,@55,@70,@90,@120,@160]){
        NSString *s=n.intValue==55?@"55 · Default":n.stringValue;
        [self add:sense title:s action:@selector(sensitivity:) tag:n.integerValue].state=mx.sensitivity==n.intValue;
    }
    [self add:sense title:smooth ? @"Applies to shortcut gestures only" : @"Lower values require less movement" action:NULL tag:0];
    NSMenu *gestures=[self sub:m title:@"Button Actions"];
    NSArray *titles=@[@"Click",@"←  Left",@"→  Right",@"↑  Up",@"↓  Down"];
    for(int i=0;i<SLOTS;i++){
        NSMenu *binding=[self sub:gestures title:titles[i]];
        for(int j=0;j<5;j++){
            [self add:binding title:names()[j] action:@selector(bindAction:) tag:10*i+j].state=mx.map[i]==commands[j];
        }
    }
    [gestures addItem:NSMenuItem.separatorItem];
    [self add:gestures title:@"Swap Left and Right" action:@selector(invert:) tag:0];
    [self add:gestures title:@"Restore Default Gestures" action:@selector(reset:) tag:0];
    int dpi=mx.dpi;
    if(on && dpi>0){
        NSMenu *sensor=[self sub:m title:[NSString stringWithFormat:@"Sensor · %d DPI",dpi]];
        for(NSNumber *n in @[@400,@600,@800,@1000,@1200,@1600,@2000,@2400,@3200,@4000]){
            [self add:sensor title:n.stringValue action:@selector(setResolution:) tag:n.integerValue].state=n.intValue==dpi;
        }
    }else [self add:m title:@"DPI · Unavailable" action:NULL tag:0];
    if(on && mx.dpiError)[self add:m title:@"Couldn’t Verify DPI Change" action:NULL tag:0];
    [self add:m title:@"Show Battery in Menu Bar" action:@selector(toggleLevel:) tag:0].state=[NSUserDefaults.standardUserDefaults boolForKey:@"showBattery"];
    [m addItem:NSMenuItem.separatorItem];
    [self add:m title:mx.paused?@"Resume Gestures":@"Pause Gestures" action:@selector(pauseGestures:) tag:0];
    [self add:m title:@"Reconnect" action:@selector(retry:) tag:0];
    if([NSProcessInfo.processInfo.arguments containsObject:@"service"]){
        [self add:m title:@"Login managed by LaunchAgent" action:NULL tag:0];
    }else if(@available(macOS 13.0,*)){
        SMAppServiceStatus status=SMAppService.mainAppService.status;
        [self add:m title:status==SMAppServiceStatusRequiresApproval?@"Approve Login Item…":@"Launch at Login" action:@selector(login:) tag:0].state=status==SMAppServiceStatusEnabled;
    }
    NSMenu *privacy=[self sub:m title:@"macOS Permissions"];
    [self add:privacy title:@"Setup Assistant…" action:@selector(setup:) tag:0];
    [self add:privacy title:@"Accessibility" action:@selector(permission:) tag:0];
    [self add:privacy title:@"Input Monitoring" action:@selector(permission:) tag:1];
    [m addItem:NSMenuItem.separatorItem];
    NSMenu *updates=[self sub:m title:[@"MXSwipe " stringByAppendingString:[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"]]];
    [self add:updates title:@"Check for Updates…" action:@selector(checkUpdates:) tag:0];
    [self add:updates title:@"Check GitHub Daily" action:@selector(autoUpdates:) tag:0].state=[NSUserDefaults.standardUserDefaults boolForKey:@"autoUpdates"];
    [self add:m title:@"Quit MXSwipe" action:@selector(quitApp:) tag:0].keyEquivalent=@"q";
}
- (void)permission:(NSMenuItem *)i {
    if(i.tag && !CGPreflightListenEventAccess())CGRequestListenEventAccess();
    if(!i.tag && !CGPreflightPostEventAccess())CGRequestPostEventAccess();
    NSString *pane=i.tag?@"ListenEvent":@"Accessibility";
    NSURL *u=[NSURL URLWithString:[@"x-apple.systempreferences:com.apple.preference.security?Privacy_" stringByAppendingString:pane]];
    [NSWorkspace.sharedWorkspace openURL:u];
}
- (void)toggleLevel:(NSMenuItem *)i {[NSUserDefaults.standardUserDefaults setBool:!i.state forKey:@"showBattery"];}
- (void)refresh:(id)sender {mx.refresh=true;}
- (void)retry:(id)sender {mx.reconnect=true;}
- (void)setTravel:(NSMenuItem *)item {
    mx.smoothDistance=(int)item.tag;
    [NSUserDefaults.standardUserDefaults setInteger:item.tag forKey:@"smoothDistance"];
}
- (void)setSwipeMode:(NSMenuItem *)item {
    if((bool)item.tag==mx.smooth)return;
    mx_set_smooth(item.tag!=0 && mx_dock_available());
    [NSUserDefaults.standardUserDefaults setBool:mx.smooth forKey:@"smoothSpaces"];
}
- (void)pauseGestures:(id)sender {mx_pause(!mx.paused);}
- (void)setResolution:(NSMenuItem *)i {mx.setDpi=(int)i.tag;}
- (void)sensitivity:(NSMenuItem *)i {
    mx.sensitivity=(int)i.tag;
    [NSUserDefaults.standardUserDefaults setInteger:i.tag forKey:@"threshold"];
}
- (void)saveSlot:(int)i value:(int)v {
    mx.map[i]=v;
    [NSUserDefaults.standardUserDefaults setInteger:v forKey:bindingKey(i)];
}
- (void)bindAction:(NSMenuItem *)i {[self saveSlot:(int)i.tag/10 value:commands[i.tag%10]];}
- (void)invert:(id)sender {
    int left=mx.map[WEST];
    [self saveSlot:WEST value:mx.map[EAST]];[self saveSlot:EAST value:left];
}
- (void)reset:(id)sender {for(int i=0;i<SLOTS;i++)[self saveSlot:i value:defaults[i]];}
- (void)quitApp:(id)sender {[NSApp terminate:nil];}
- (NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication *)sender {
    if(mx.finished)return NSTerminateNow;
    self.waiting=YES;mx.quit=true;
    return NSTerminateLater;
}
@end
int menu_main(void){
    @autoreleasepool{
        NSApplication *app=NSApplication.sharedApplication;
        [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
        __attribute__((objc_precise_lifetime)) MXMenu *delegate=[MXMenu new];
        app.delegate=delegate;
        [app run];
        (void)delegate;
    }
    return 0;
}
