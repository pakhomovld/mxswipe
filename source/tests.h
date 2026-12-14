#ifdef NDEBUG
#undef NDEBUG
#endif
#include <assert.h>
static int btn(double t,int cid){
    uint8_t p[20]={17,255,10,0,0,cid};
    return motion(p,20,t,true,generation);
}
static int moveXY(double t,int dx,int dy){
    uint8_t p[20]={17,255,10,16,(uint16_t)dx>>8,dx,(uint16_t)dy>>8,dy};
    return motion(p,20,t,true,generation);
}
static int sent[4],count;
static bool send_key(int key,unsigned epoch){
    assert(permitted(epoch));
    assert(count<4);
    sent[count++]=key;
    return true;
}
static int recorded[256],frames;
static bool unavailable;
bool mx_dock_post(int phase,double x,double speed){
    assert(x>=-1 && x<=1 && speed>=-5 && speed<=5 && frames<256);
    recorded[frames++]=phase;
    return !unavailable;
}
static void drain(Output *out){
    while(head!=tail)assert(deliver(out,jobs[head++%8]));
    // Advance the output clock without sleeping.
    int ticks=0;
    while(out->glide.next){
        assert(++ticks<32);
        assert(render(out,out->glide.next));
    }
}
static void test_glide(void){
    assert(travel_progress(18,18,350)==0);
    assert(fabs(travel_progress(-350,18,350)+0.56)<1e-9);
    assert(travel_progress(1000000,18,350)<0.98);
    Glide g={0};
    glide_target(&g,0.9,1);
    double tick=g.next;
    glide_target(&g,0.95,1.003);
    assert(g.next==tick);
    int n=0;
    while(g.next){
        double old=g.shown;
        double x=glide_tick(&g,g.next);
        assert(x>=old && x<=0.95 && x-old<0.12);
        assert(++n<32);
    }
    assert(n>7 && g.shown==0.95);
    glide_target(&g,-0.6,2);
    double x=glide_tick(&g,2.12);
    assert(g.next>2.12 && x>0.7 && x<0.95);
    while(g.next){
        double old=g.shown;
        assert(glide_tick(&g,g.next)<=old && g.shown>=-0.6);
    }
    assert(g.shown==-0.6);
    puts("Paced interpolation OK");
}
static void test_drag(void){
    Output out={0};
    mx_set_smooth(true);
    threshold=55;
    mx.smoothDistance=55;
    btn(20,DPI);moveXY(20.1,14,7);assert(btn(20.2,0)==MISSION && head==tail);
    btn(21,DPI);
    assert(!moveXY(21.02,-24,2));
    for(int i=0;i<80;i++)assert(!moveXY(21.03+i*0.002,-1,0));
    assert(tail-head==2 && jobs[head%8].phase==MX_BEGIN && jobs[(head+1)%8].position>0.85);
    assert(!btn(21.2,0));drain(&out);
    assert(frames>3 && recorded[0]==MX_BEGIN && recorded[1]==MX_CHANGE && recorded[frames-1]==MX_END && !count);
    btn(22,DPI);moveXY(22.1,80,3);moveXY(22.2,-75,0);assert(!btn(22.3,0));
    drain(&out);assert(recorded[frames-1]==MX_CANCEL);
    btn(23,DPI);moveXY(23.1,40,0);assert(!btn(23.2,0));drain(&out);
    assert(recorded[frames-1]==MX_CANCEL);
    btn(24,DPI);moveXY(24.1,90,0);drain(&out);
    assert(out.glide.target<0 && out.live);
    expire(25);assert(gesture.dragging);
    expire(27);drain(&out);assert(!out.live && recorded[frames-1]==MX_CANCEL);
    assert(!moveXY(27.1,-81,0) && head==tail);
    mx.map[EAST]=RIGHT;mx.map[WEST]=LEFT;
    btn(28,DPI);moveXY(28.1,60,0);drain(&out);assert(out.glide.target>0);
    moveXY(28.2,-120,0);drain(&out);assert(out.glide.target<0);
    btn(28.3,0);drain(&out);assert(recorded[frames-1]==MX_END);
    mx.map[EAST]=MISSION;
    btn(29,DPI);assert(moveXY(29.1,60,0)==MISSION);btn(29.2,0);assert(head==tail);
    mx.map[EAST]=LEFT;mx.map[WEST]=RIGHT;mx.map[NORTH]=EXPOSE;
    btn(30,DPI);assert(moveXY(30.1,2,-100)==EXPOSE);btn(30.2,0);mx.map[NORTH]=OFF;
    unavailable=true;
    btn(31,DPI);moveXY(31.1,-70,0);btn(31.2,0);drain(&out);
    assert(count==1 && sent[0]==RIGHT);
    btn(32,DPI);moveXY(32.1,30,0);btn(32.2,0);drain(&out);assert(count==1);
    unavailable=false;count=0;
    btn(33,DPI);moveXY(33.1,40,0);drain(&out);assert(out.live);
    moveXY(33.2,30,0);btn(33.3,0);
    struct action stale=jobs[head%8];
    mx_pause(true);assert(!deliver(&out,stale));assert(head==tail && !out.live);
    assert(recorded[frames-1]==MX_CANCEL && count==0);
    mx_pause(false);
    mx.smoothDistance=350;
    // Same travel, different release intent. Classic threshold remains 55.
    btn(34,DPI);moveXY(34.03,-190,0);btn(34.04,0);drain(&out);
    assert(recorded[frames-1]==MX_END);
    btn(35,DPI);moveXY(35.5,-190,0);btn(35.7,0);drain(&out);
    assert(recorded[frames-1]==MX_CANCEL);
    btn(36,DPI);moveXY(36.3,-470,0);moveXY(36.34,130,0);btn(36.35,0);drain(&out);
    assert(recorded[frames-1]==MX_CANCEL);
    btn(37,DPI);moveXY(37.2,-350,0);drain(&out);
    assert(fabs(out.glide.shown-0.56)<0.0001);
    btn(37.4,0);drain(&out);assert(recorded[frames-1]==MX_END);
    mx_set_smooth(false);
    btn(38,DPI);assert(moveXY(38.1,-55,0)==RIGHT);assert(!btn(38.2,0));
    skipped=0;
    puts("Smooth Spaces OK");
}
int main(void){
    threshold=70;
    assert(valid_dpi(400) && valid_dpi(4000) && !valid_dpi(123) && !valid_dpi(4050));
    assert(charge(0x1000,82,0)==82 && charge(0x1004,0,2)==LOW && charge(0x1000,255,0)==NO_BATTERY);
    mx.map[NORTH]=EXPOSE;btn(-2,DPI);assert(moveXY(-1.9,0,-85)==EXPOSE);btn(-1.8,0);mx.map[NORTH]=OFF;swipes=0;
    assert(keycode(MISSION)==126 && keycode(LEFT)==123 && keycode(RIGHT)==124);
    btn(0,DPI);moveXY(.04,7,-6);assert(btn(.1,0)==MISSION);
    assert(!btn(.11,0));
    btn(1,DPI);assert(moveXY(1.1,-80,17)==RIGHT);assert(!moveXY(1.15,90,0));assert(!btn(1.2,0));
    btn(2,DPI);assert(moveXY(2.05,90,0)==LEFT);expire(2.8);assert(!btn(2.9,0));
    btn(3,DPI);assert(!moveXY(3.1,60,0));moveXY(3.15,-60,0);assert(!btn(3.2,0));
    btn(4,DPI);assert(!btn(4.5,0));
    btn(5,DPI);assert(!moveXY(5.1,80,90));assert(!btn(5.2,0));
    btn(6,DPI);assert(moveXY(6.1,80,10)==LEFT);btn(6.11,DPI);
    assert(!moveXY(6.12,80,0));btn(6.4,DPI);assert(moveXY(6.5,-80,0)==RIGHT);
    assert(!btn(6.6,0));
    assert(moveXY(7,75,2)==LEFT);assert(!btn(7.1,0));
    moveXY(7.2,2,1);assert(!btn(7.3,0));
    btn(8,83);assert(!moveXY(8.1,120,0));btn(8.2,0);
    recovery=false;assert(!moveXY(9,100,0));
    uint8_t bad[4]={17,255,10,0};assert(!motion(bad,4,10,true,generation));
    assert(taps==1 && swipes==5 && resets==1);
    threshold=55;
    btn(11,DPI);moveXY(11.1,14,7);assert(btn(11.159,0)==MISSION);
    btn(12,DPI);assert(!moveXY(12.1,42,7));expire(13);
    btn(14,DPI);assert(moveXY(14.1,-57,4)==RIGHT);assert(!btn(14.2,0));
    uint8_t report[20]={17,255,10,0,0,DPI},out[20]={0};
    assert(normalize(17,report,20,out)==20 && !memcmp(report,out,20));
    assert(normalize(17,report+1,19,out)==20 && !memcmp(report,out,20));
    assert(normalize(16,report+1,6,out)==7 && out[0]==16);
    assert(normalize(16,out,7,report)==7);
    assert(!normalize(17,NULL,20,out) && !normalize(12,bad,4,out));
    assert(!normalize(17,report,20,out) && !normalize(16,report,8,out));
    assert(!normalize(17,report,-1,out) && !normalize(17,report,21,out));
    assert(!motion(out,0,15,true,generation) && !motion(NULL,7,15,true,generation));
    btn(16,DPI);
    for(int i=0;i<40;i++)assert(!moveXY(16.01+i*.001,32767,-32768));
    assert(gesture.fired && !btn(16.2,0));
    assert(keycode(OFF)<0 && keycode(42)<0);
    unsigned before=generation;
    enqueue(MISSION,seconds(),before);
    mx_pause(true);
    assert(head==tail && !permitted(before));
    enqueue(RIGHT,seconds(),generation);
    mx_pause(false);
    enqueue(LEFT,seconds(),before);
    assert(head==tail && !permitted(before));
    uint8_t press[20]={17,255,10,0,0,DPI};
    handle_motion(press,20,17,true);
    mx_pause(true);mx_pause(false);
    uint8_t leftover[20]={17,255,10,16,0,120};
    recovery=true;
    handle_motion(leftover,20,17.05,true);
    assert(head==tail);
    press[5]=0;
    handle_motion(press,20,17.1,true);
    assert(head==tail && skipped==3);
    skipped=0;
    test_glide();
    test_drag();
    pthread_t w;
    enqueue(MISSION,seconds()-1,generation);
    enqueue(LEFT,seconds(),generation);enqueue(RIGHT,seconds(),generation);enqueue(MISSION,seconds(),generation);
    assert(!pthread_create(&w,NULL,worker,NULL));
    for(int i=0;i<500;i++){
        pthread_mutex_lock(&lock);bool complete=posted==3;pthread_mutex_unlock(&lock);
        if(complete)break;
        usleep(1000);
    }
    close_worker();pthread_join(w,NULL);
    assert(posted==3 && skipped==1 && !failed && count==3);
    assert(sent[0]==LEFT && sent[1]==RIGHT && sent[2]==MISSION);
    puts("OK");
}
