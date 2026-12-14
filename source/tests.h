#include <assert.h>
static int btn(double t,int cid){
    uint8_t p[20]={17,255,10,0,0,cid};
    return motion(p,20,t,true);
}
static int moveXY(double t,int dx,int dy){
    uint8_t p[20]={17,255,10,16,(uint16_t)dx>>8,dx,(uint16_t)dy>>8,dy};
    return motion(p,20,t,true);
}
static int sent[4],count;
static bool send_key(int key,unsigned epoch){
    assert(permitted(epoch));
    assert(count<4);
    sent[count++]=key;
    return true;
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
    uint8_t bad[4]={17,255,10,0};assert(!motion(bad,4,10,true));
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
    assert(!motion(out,0,15,true) && !motion(NULL,7,15,true));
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
