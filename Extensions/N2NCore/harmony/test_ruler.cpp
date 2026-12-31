#undef NDEBUG
#include <vector>
#include <cassert>
#include <cstdarg>
#include "ruler.cpp"
using namespace n2n_ruler;
struct Bitmap:LICE_IBitmap{
  int w,h,scale;bool flip;std::vector<unsigned> buf;
  Bitmap(int x,int y,int s=1,bool f=false):w(x),h(y),scale(s),flip(f),buf((w+7)*h,0){}
  unsigned*getBits()override{return buf.data();}
  int getRowSpan()override{return w+7;}
  int getWidth()override{return w/scale;}
  int getHeight()override{return h/scale;}
  bool isFlipped()override{return flip;}
  bool resize(int,int)override{return false;}
  INT_PTR Extended(int x,void*)override{return x==LICE_EXT_GET_SCALING?256*scale:0;}
  unsigned at(int x,int y){return buf[(flip?h-1-y:y)*(w+7)+x];}
};
struct State:ProjectStateContext{
  char data[100][512];int n=0,m=0;
  void AddLine(const char*fmt,...)override{va_list a;va_start(a,fmt);assert(m<100);vsnprintf(data[m++],512,fmt,a);va_end(a);}
  int GetLine(char*b,int len)override{snprintf(b,len,"%s",n<m?data[n++]:">");return 0;}
  INT64 GetOutputSize()override{return 0;}
  int GetTempFlag()override{return 0;}
  void SetTempFlag(int)override{}
};
#include "mock.inc"
#include "project_test.inc"
#include "direct_test.inc"
int main(){
  testCommands();testPanel();testProject();testOverlaps();testDirect();
  Ruler r;
  assert(r.Extended(PCM_SOURCE_EXT_INLINEEDITOR,nullptr,nullptr,nullptr)==1);
  for(int s:{1,2}){
    Bitmap full(800*s,100*s,s),part(377*s,61*s,s,true);
    REAPER_inline_positioninfo p{};
    p.width=800;p.height=100;p.pixels_per_second=100;
    assert(r.Extended(PCM_SOURCE_EXT_INLINEEDITOR,(void*)WM_PAINT,&full,&p));
    p.draw_start_time=1.25;p.draw_start_y=12;
    render(&part,&p,r.t);
    for(int y=0;y<part.h;y++)for(int x=0;x<part.w;x++)assert(part.at(x,y)==full.at(x+125*s,y+12*s));
    for(int i=0;i<4;i++)assert(full.at(i*200*s,22)==0xff06090d);
    // Require visible ink in every cell, including the final D7.
    for(int i=0;i<4;i++)for(int lane=0;lane<2;lane++){
      int ink=0;
      for(int x=(i*200+4)*s;x<(i*200+150)*s;x++)
        for(int y=(lane*50+4)*s;y<(lane*50+47)*s;y++){
          auto c=full.at(x,y);
          const unsigned expected[]={0xfff96868,0xff49ab3c,0xffaa78fb,0xff5fa2f9}; if(c==expected[i]) ++ink;
        }
      assert(ink>50*s*s);
    }
    if(s==2){
      FILE*f=fopen("preview.bgra","wb");
      for(int y=0;y<full.h;y++)fwrite(&full.buf[y*full.getRowSpan()],4,full.w,f);
      fclose(f);
    }
    p.height=24;p.draw_start_y=0;p.draw_start_time=0;
    Bitmap small(800*s,24*s,s);render(&small,&p,r.t);
    assert(lastRows==2);
    assert(small.at(180*s,17*s)!=small.at(180*s,5*s));
    assert(small.at(180*s,23*s)==guideColor(defaults.rgb[0]));
    p.width=80;p.pixels_per_second=10;
    Bitmap tight(60*s,19*s,s);p.width=60;p.height=19;p.pixels_per_second=7.5;render(&tight,&p,r.t);assert(lastRows==2);
    for(int row=0;row<2;row++){int ink=0;for(int x=31*s;x<44*s;x++)for(int y=(row*7+1)*s;y<(row+1)*7*s;y++)ink+=(tight.at(x,y)&255)>90;assert(ink>0);}
    p.width=80;p.height=24;p.pixels_per_second=10;
    Bitmap narrow(80*s,24*s,s);render(&narrow,&p,r.t);
    for(int i=0;i<4;i++)for(int lane=0;lane<2;lane++){
      int ink=0;
      for(int y=(lane*10+1)*s;y<(lane+1)*10*s;y++)for(int x=(i*20+1)*s;x<(i+1)*20*s;x++)
        ink+=narrow.at(x,y)!=narrow.at((i*20+19)*s,y);
      assert(ink>=4);
    }
    p.height=17;Bitmap tiny(80*s,18*s,s);render(&tiny,&p,r.t);assert(lastRows==1);
  }
  // Approximate measured drawable rectangle in the M1 screenshot.
  REAPER_inline_positioninfo view{};
  view.width=664;view.height=309;view.pixels_per_second=83;
  Bitmap shot(1328,618,2);

  render(&shot,&view,r.t);
  for(int y=0;y<618;y++)for(int x=0;x<1328;x++)assert(shot.at(x,y)!=0);
  for(int i=0;i<4;i++){
    assert(shot.at(332*i,25)==0xff06090d);
    assert(shot.at(332*i+250,297)!=shot.at(332*i+250,311));
    assert(shot.at(332*i+250,311)!=shot.at(332*i+250,617));
  }
  for(int y=0;y<618;y++)for(int x=1328;x<1335;x++)assert(shot.at(x,y)==0);
  // A real LICE sub-bitmap exposes logical bounds and a physical stride.
  Bitmap parent(1400,700,2);
  LICE_SubBitmap sub(&parent,10,20,664,309);
  render(&sub,&view,r.t);
  for(int y=0;y<700;y++)for(int x=0;x<1400;x++){
    unsigned expected=x>=20&&x<1348&&y>=40&&y<658?shot.at(x-20,y-40):0;
    assert(parent.at(x,y)==expected);
  }
  for(display=1;display<32;display++){
    if(!(display&7))continue;
    Bitmap m(1328,618,2);render(&m,&view,r.t);
    assert(lastRows==(((display&1)&&(display&6))?2:1));
    assert((m.at(280,617)!=m.at(280,600))==bool(display&16));
  }
  r.t[2]=3.25;State c;r.SaveState(&c);Ruler r2;
  assert(!r2.LoadState("",&c)&&r2.t[2]==3.25);
  auto copy=r2.Duplicate();assert(copy->GetLength()==8);delete copy;
  Event ex[4]={};
  const char* chords[]={"b6mb6","57","4m7/#1","#4dim7"};
  const char* names[]={"Abmb6","G7","Fm7/C#","F#dim7"};
  for(int i=0;i<4;i++){
    ex[i].a=i*2;ex[i].b=i*2+2;
    strcpy(ex[i].label[0],chords[i]);strcpy(ex[i].label[2],names[i]);
  }
  display=21;
  REAPER_inline_positioninfo win{};win.width=600;win.height=86;win.pixels_per_second=75;
  FILE* output=fopen("faces.bgra","wb");assert(output);
  for(harmonyFont=0;harmonyFont<4;harmonyFont++){
    Label l;l.set(chords[0]);
    assert(l.n==5&&l.g[0]==&faces[harmonyFont][95]&&l.size[2]==1&&l.size[3]<1&&l.rise[4]>0);
    Label slash;slash.set(names[2]);assert(slash.rise[2]>0&&slash.rise[3]==0&&slash.rise[5]==0);
    Bitmap b(1200,172,2);render(&b,&win,nullptr,ex,4);
    for(int y=0;y<b.h;y++)fwrite(&b.buf[y*b.getRowSpan()],4,b.w,output);
  }
  fclose(output);harmonyFont=0;
  Ruler extra;
  assert(decode(nullptr,"N2N1\n0\t960\t1\tC\tA\tG\tF#\tBb\n",extra));
  State prefs;extra.SaveState(&prefs);Ruler savedPrefs;
  assert(!savedPrefs.LoadState("",&prefs)&&!strcmp(savedPrefs.events[0].label[5],"Bb"));
  TimeMap2_QNToTime=[](ReaProject*,double q){return q*.5;};
  output=fopen("rhythm.bgra","wb");assert(output);
  for(auto path:{"rhythm.txt","nested.txt"}){
    FILE* f=fopen(path,"rb");assert(f);char payload[4096]={};
    assert(fread(payload,1,sizeof(payload)-1,f)>0);fclose(f);
    Ruler chart;assert(decode(nullptr,payload,chart));
    State state;chart.SaveState(&state);Ruler loaded;assert(!loaded.LoadState("",&state));
    assert(loaded.events[1].rh.g[0]==13);
    win.width=800;win.height=150;win.pixels_per_second=400;
    Bitmap b(1600,300,2);rhythmMode=1;
    render(&b,&win,nullptr,loaded.events,loaded.count);
    assert(b.at(12,2)==b.at(12,100)&&b.at(12,2)!=b.at(420,2));
    for(int y=0;y<b.h;y++)fwrite(&b.buf[y*b.getRowSpan()],4,b.w,output);
    Bitmap partial(720,116,2,true);win.draw_start_time=.675;win.draw_start_y=4;
    render(&partial,&win,nullptr,loaded.events,loaded.count);
    for(int y=0;y<116;y++)for(int x=0;x<720;x++)for(int k=0;k<24;k+=8)assert(abs(int(partial.at(x,y)>>k&255)-int(b.at(x+540,y+8)>>k&255))<=1);
    win.draw_start_time=win.draw_start_y=0;
    for(int mode:{0,1,2}){
      rhythmMode=mode;loaded.events[0].rh.flags=0;
      render(&b,&win,nullptr,loaded.events,1);
      assert((b.at(12,141)!=0xff343940)==(mode==2));
    }
  }
  fclose(output);
  char v3[8192]={};FILE* f=fopen("meter.txt","rb");assert(f&&fread(v3,1,sizeof(v3)-1,f));fclose(f);
  TimeMap2_QNToTime=[](ReaProject*,double q){return q<=14?q*.5:7+(q-14)*2/3;};
  Ruler chart;assert(decode(nullptr,v3,chart));
  State state;chart.SaveState(&state);Ruler savedMeter;assert(!savedMeter.LoadState("",&state));
  assert(savedMeter.events[3].rh.num==2&&savedMeter.events[3].rh.meterQN==8);
  assert(savedMeter.events[8].rh.num==6&&savedMeter.events[8].rh.den==8);
  win.width=1200;win.height=115;win.pixels_per_second=1200.0/(7+32.0/3);
  Bitmap image(2400,230,2);rhythmMode=1;
  render(&image,&win,nullptr,savedMeter.events,savedMeter.count);
  output=fopen("meter.bgra","wb");
  for(int y=0;y<image.h;y++)fwrite(&image.buf[y*image.getRowSpan()],4,image.w,output);
  fclose(output);
  auto project=EnumProjects(-1,nullptr,0);
  char colors[111]="01";
  for(int i=0;i<12;i++)strcat(colors,"F96868");
  assert(applyColors(project,colors)==1&&palette.tint[0]==100);
  for(int i=0;i<12;i++)strcat(colors,i==1?"145":"133");
  assert(applyColors(project,colors)==1&&palette.tint[1]==145);
  assert(background(0,0,0xfff96868)==blend(0xff171c22,0xfff96868,32));
  assert(applyColors(nullptr,colors)<0&&applyColors(project,"bad")<0);
  colors[74]='9';assert(applyColors(project,colors)<0&&palette.tint[0]==133);
  colors[74]='1';colors[3]='Z';assert(applyColors(project,colors)<0);
  colors[3]='9';
  for(int style=0;style<3;style++){
    const int mode=style*5+4;
    colors[0]='0'+mode/10;colors[1]='0'+mode%10;
    assert(applyColors(project,colors)==1&&palette.style==style);
    Bitmap preview(800,100);win.height=100;win.width=800;win.pixels_per_second=100;
    win.draw_start_y=0;win.draw_start_time=0;display=21;render(&preview,&win,r.t);
    const unsigned fg[]={0xfff96868,0xff000000,0xffffffff};
    int pixels=0;
    for(int y=4;y<42;y++)for(int x=4;x<160;x++)pixels+=preview.at(x,y)==fg[style];
    assert(pixels>15);
  }
  selectProject(nullptr);
  assert(palette.style==0&&palette.rgb[1]==defaults.rgb[1]);
  puts("PASS");
}
