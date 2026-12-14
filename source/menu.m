#import <Cocoa/Cocoa.h>
#import <ApplicationServices/ApplicationServices.h>
#include <pthread.h>
#include "mx.h"

static NSString *bindingKey(int i){return [NSString stringWithFormat:@"binding%d",i];}
static NSArray *names(void){return @[@"Выключено",@"Следующий стол",@"Mission Control",@"Окна приложения",@"Предыдущий стол"];}
static int commands[]={OFF,RIGHT,MISSION,EXPOSE,LEFT};
static int defaults[]={MISSION,RIGHT,LEFT,OFF,OFF};
static NSString *chargeText(int n){
    if(n>0)return [NSString stringWithFormat:@"%d%%",n];
    switch(n){
        case CRITICAL:return @"критический";
        case LOW:return @"низкий";
        case GOOD:return @"достаточный";
        case FULL:return @"полный";
        default:return @"нет данных";
    }
}
@interface MXMenu : NSObject <NSApplicationDelegate, NSMenuDelegate>
@property(strong) NSStatusItem *item;
@property(strong) NSTimer *timer;
@property BOOL waiting;
@end
@implementation MXMenu
- (void)loadSettings {
    NSUserDefaults *d=NSUserDefaults.standardUserDefaults;
    NSInteger t=[d integerForKey:@"threshold"];
    mx.sensitivity=t>=20 && t<=200?(int)t:55;
    for(int i=0;i<SLOTS;i++){
        NSNumber *n=[d objectForKey:bindingKey(i)];
        NSInteger v=n?n.integerValue:defaults[i];
        mx.map[i]=(v>=-1 && v<=3)?(int)v:defaults[i];
    }
}
- (void)applicationDidFinishLaunching:(NSNotification *)note {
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
    if(!CGPreflightPostEventAccess())CGRequestPostEventAccess();
    if(!CGPreflightListenEventAccess())CGRequestListenEventAccess();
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
        case CONNECTED:return mx.paused?@"Жесты приостановлены":@"MX Vertical · Bluetooth";
        case ACCESS:return @"Нужен универсальный доступ";
        case RETRY:return CGPreflightListenEventAccess()?@"Поиск MX Vertical…":@"Проверьте мониторинг ввода";
        default:return @"Подключение…";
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
        [self add:m title:[@"Заряд · " stringByAppendingString:chargeText(mx.battery)] action:NULL tag:0];
        [self add:m title:@"Обновить заряд и DPI" action:@selector(refresh:) tag:0];
    }
    [m addItem:NSMenuItem.separatorItem];
    NSMenu *sense=[self sub:m title:[NSString stringWithFormat:@"Порог свайпа · %d",(int)mx.sensitivity]];
    for(NSNumber *n in @[@25,@35,@45,@55,@70,@90,@120,@160]){
        NSString *s=n.intValue==55?@"55 · стандартный":n.stringValue;
        [self add:sense title:s action:@selector(sensitivity:) tag:n.integerValue].state=mx.sensitivity==n.intValue;
    }
    [self add:sense title:@"Меньше порог — короче движение" action:NULL tag:0];
    NSMenu *gestures=[self sub:m title:@"Назначения кнопки"];
    NSArray *titles=@[@"Нажатие",@"←  Влево",@"→  Вправо",@"↑  Вверх",@"↓  Вниз"];
    for(int i=0;i<SLOTS;i++){
        NSMenu *binding=[self sub:gestures title:titles[i]];
        for(int j=0;j<5;j++){
            [self add:binding title:names()[j] action:@selector(bindAction:) tag:10*i+j].state=mx.map[i]==commands[j];
        }
    }
    [gestures addItem:NSMenuItem.separatorItem];
    [self add:gestures title:@"Поменять местами ← и →" action:@selector(invert:) tag:0];
    [self add:gestures title:@"Вернуть стандартные жесты" action:@selector(reset:) tag:0];
    int dpi=mx.dpi;
    if(on && dpi>0){
        NSMenu *sensor=[self sub:m title:[NSString stringWithFormat:@"Сенсор · %d DPI",dpi]];
        for(NSNumber *n in @[@400,@600,@800,@1000,@1200,@1600,@2000,@2400,@3200,@4000]){
            [self add:sensor title:n.stringValue action:@selector(setResolution:) tag:n.integerValue].state=n.intValue==dpi;
        }
    }else [self add:m title:@"DPI · нет данных" action:NULL tag:0];
    if(on && mx.dpiError)[self add:m title:@"Изменение DPI не подтверждено" action:NULL tag:0];
    [self add:m title:@"Заряд в строке меню" action:@selector(toggleLevel:) tag:0].state=[NSUserDefaults.standardUserDefaults boolForKey:@"showBattery"];
    [m addItem:NSMenuItem.separatorItem];
    [self add:m title:mx.paused?@"Возобновить жесты":@"Приостановить жесты" action:@selector(pauseGestures:) tag:0];
    [self add:m title:@"Переподключиться" action:@selector(retry:) tag:0];
    NSMenu *privacy=[self sub:m title:@"Разрешения macOS"];
    [self add:privacy title:@"Универсальный доступ" action:@selector(permission:) tag:0];
    [self add:privacy title:@"Мониторинг ввода" action:@selector(permission:) tag:1];
    [m addItem:NSMenuItem.separatorItem];
    [self add:m title:@"Завершить MXSwipe 1.0" action:@selector(quitApp:) tag:0].keyEquivalent=@"q";
}
- (void)permission:(NSMenuItem *)i {
    NSString *pane=i.tag?@"ListenEvent":@"Accessibility";
    NSURL *u=[NSURL URLWithString:[@"x-apple.systempreferences:com.apple.preference.security?Privacy_" stringByAppendingString:pane]];
    [NSWorkspace.sharedWorkspace openURL:u];
}
- (void)toggleLevel:(NSMenuItem *)i {[NSUserDefaults.standardUserDefaults setBool:!i.state forKey:@"showBattery"];}
- (void)refresh:(id)sender {mx.refresh=true;}
- (void)retry:(id)sender {mx.reconnect=true;}
- (void)pauseGestures:(id)sender {mx.paused=!mx.paused;}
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
