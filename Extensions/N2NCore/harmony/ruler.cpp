#include <math.h>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cstdint>
#include "reaper_plugin.h"
#include "lice/lice.h"
namespace n2n_ruler {
#include "glyphs.inc"
#include "api.inc"
static const char type[]="N2NRULERDEMO";
static const char title[]="N2N Core - Harmony";

static int queries,creates,paints,draws,lastW,lastH,lastScale,lastViewW,lastViewH,lastOffset,lastRows;
static double lastPPS,lastStart;
static int lastPixelW,lastPixelH,lastStride;
static unsigned blend(unsigned bg,unsigned fg,int a){
  unsigned v=0xff000000;
  for(int k=0;k<24;k+=8) v|=((((bg>>k)&255)*(255-a)+((fg>>k)&255)*a+127)/255)<<k;
  return v;
}
#include "colors.inc"
#include "panel.inc"
static unsigned guideColor(unsigned rgb){
  unsigned v=0xff000000;
  for(int k=0;k<24;k+=8)v|=((((rgb>>k)&255)*255+187)/375)<<k;
  return v;
}
// Average subpixel samples for small type to retain thin detail.
static int alphaAt(Glyph g,double x,double y,double size){
  int n=size<.25?4:size<.7?2:1;
  int total=0;
  for(int j=0;j<n;j++)for(int i=0;i<n;i++){
    double a=x+((i+.5)/n-.5)/size,b=y+((j+.5)/n-.5)/size;
    if(a>=0&&b>=0&&a<g.w&&b<g.h)total+=g.a[int(b)*g.w+int(a)];
  }
  return total/(n*n);
}
#include "project.inc"
#include "rhythm.inc"
static void render(LICE_IBitmap* bmp, REAPER_inline_positioninfo* p,const double* t,const Event* events=nullptr,int count=0){
  if(!bmp||!p||!bmp->getBits()||!(p->pixels_per_second>0))return;
  // As in WDL LICE_FillRect, scale the clipping rectangle as well
  // as the geometry. The stride from getRowSpan() is already in pixels.
  lastW=bmp->getWidth();lastH=bmp->getHeight();
  lastScale=(int)bmp->Extended(LICE_EXT_GET_SCALING,nullptr);
  const int scale=lastScale>0?lastScale:256;
  const double sc=scale/256.;
  int row=lastStride=bmp->getRowSpan();
  if(lastW<=0||lastH<=0||row<=0||scale>1024)return;
  const long long pw=(1LL*lastW*scale)>>8,ph=(1LL*lastH*scale)>>8;
  if(pw<1||ph<1||pw>row||ph>2147483647)return;
  const int w=lastPixelW=(int)pw,h=lastPixelH=(int)ph;
  auto bits=bmp->getBits();
  if(bmp->isFlipped()){bits+=(h-1LL)*row;row=-row;}
  // Convert view points to backing pixels once, including scroll offsets.
  lastViewW=p->width;lastViewH=p->height;lastOffset=p->draw_start_y;
  lastPPS=p->pixels_per_second;lastStart=p->draw_start_time;
  const double height=p->height*sc,offset=p->draw_start_y*sc;
  if(height<1)return;
  const int letters=(display>>1)&3;
  const bool numbers=(display&1)||!letters;
  const bool swap=(display&8)&&numbers&&letters;
  const double mainHeight=height-((display&16)&&height>=15*sc?fmin(9*sc,fmax(5*sc,height*.18)):0);
  const int lanes=lastRows=(numbers&&letters&&mainHeight>=14*sc?2:1);
  int depth=0;
  bool show=false;
  if(events&&rhythmMode&&mainHeight>=(lanes==2?60:42)*sc){
    for(int i=0;i<count;i++){
      const auto& r=events[i].rh;
      if(!r.present)continue;
      if(rhythmMode==2||(r.flags&8)||(i&&r.num))show=true;
      for(int j=depth;j<3&&r.g[j];j++)depth=j+1;
    }
  }
  double rh=show?fmin(mainHeight*.4,(26+10*depth)*sc):0;
  double lh=(mainHeight-rh)/lanes;
  int letterSet=letters==1?8:letters==3?12:4;
  const int offsets[]={0,5,9,7}; // 1, 4, 6m, 5 dominant
  ++draws;
  for(int i=0;i<(events?count:4);i++){
    const Event* e=events?events+i:nullptr;
    int root=e?degree(e->label[0]):offsets[i];
    const char* slash=e?strchr(e->label[0],'/'):nullptr;
    int bass=slash?degree(slash+1):root;
    const unsigned color=root<0?0xffcccccc:0xff000000|palette.rgb[root];
    const unsigned ink=root<0||!palette.style?color:palette.style==1?0xff000000:0xffffffff;
    double left=((e?e->a:t[i])-p->draw_start_time)*p->pixels_per_second*sc;
    double right=((e?e->b:t[i+1])-p->draw_start_time)*p->pixels_per_second*sc;
    if(!(right>left && right>0 && left<w)) continue;
    Label text[2];
    const char* demoText[]={"1","4","6m","57","G","C","Em","D7","C","F","Am","G7","D","G","Bm","A7"};
    text[0].set(e?e->label[0]:demoText[i]);
    int slot=letters;
    if(e&&letters==3&&prefIndex>0&&prefIndex<=16&&*e->label[3+prefIndex])slot+=prefIndex;
    if(letters)text[1].set(e?(*e->label[slot]?e->label[slot]:"?"):demoText[letterSet+i]);
    int x0=(int)ceil(fmax(0,left)),x1=(int)ceil(fmin(w,right));
    for(int y=0;y<h;y++){
      double yy=y+offset;
      if(yy<0||yy>=height)continue;
      if(yy>=mainHeight){
        unsigned strip=guideColor(bass>=0?palette.rgb[bass]:color);
        for(int x=x0;x<x1;x++)bits[(long long)y*row+x]=
          x-left<sc||yy-mainHeight<sc?0xff06090d:strip;
        continue;
      }
      if(yy<rh){
        for(int x=x0;x<x1;x++)bits[(long long)y*row+x]=x-left<sc?0xff06090d:yy<sc?color:background(root,0,color);
        continue;
      }
      yy-=rh;
      int lane=yy>=lh?1:0;
      bool letter=letters&&(!numbers||(swap?lane==0:lane==1));
      double dy=yy-lane*lh;
      unsigned bg=background(root,lane,color);

      const auto& label=text[letter?1:0];
      if(label.width<=0)continue;
      double room=fmax(0.,fmin(lh*1.06,lh-1*sc));
      double size=fmin(fmin((right-left)*.88/label.width,room/80),56*sc/80);
      double start=rh?(left+right-label.width*size)*.5:left+fmin(10*sc,(right-left)*.06);
      double sy=size>0?(dy+.5-lh*.5)/size+40:-1;
      for(int x=x0;x<x1;x++){
        unsigned c=x-left<sc?0xff06090d:dy<sc&&(lane||!rh)?(lane?0xff343940:color):bg;
        if(size*80>=4.25*sc&&sy>=0&&sy<80){
          double sx=(x+.5-start)/size;
          if(sx>=0&&sx<label.width)c=blend(c,ink,label.sample(sx,sy,size));
        }
        bits[(long long)y*row+x]=c;
      }
    }
  }
  if(rh>offset&&offset+h>0)
    RhythmPaint{bits,row,w,h,offset,rh/(26+10*depth),sc*p->pixels_per_second,p->draw_start_time}.draw(events,count,depth);
}
struct Ruler final:PCM_source {
  static void* operator new(size_t n){void* p=malloc(n);if(!p)abort();return p;}
  static void operator delete(void* p){free(p);}
  double t[5]={0,2,4,6,8};
  Event* events=nullptr;
  bool direct=false;
  int count=0;
  ~Ruler()override{free(events);}
  PCM_source* Duplicate()override{
    auto r=new Ruler;
    r->direct=direct;
    memcpy(r->t,t,sizeof t);
    if(count){
      r->events=(Event*)malloc(sizeof(Event)*count);
      if(!r->events){delete r;return nullptr;}
      memcpy(r->events,events,sizeof(Event)*count);r->count=count;
    }
    return r;
  }
  bool IsAvailable()override{return true;}
  const char* GetType()override{return type;}
  bool SetFileName(const char*)override{return false;}
  int GetNumChannels()override{return 0;}
  double GetSampleRate()override{return 0;}
  double GetLength()override{return count?events[count-1].b:t[4];}
  int PropertiesWindow(HWND)override{return 0;}
  void GetSamples(PCM_source_transfer_t* b)override{b->samples_out=0;}
  void GetPeakInfo(PCM_source_peaktransfer_t* b)override{b->peaks_out=0;}
  void Peaks_Clear(bool)override{}
  int PeaksBuild_Begin()override{return 0;}
  int PeaksBuild_Run()override{return 0;}
  void PeaksBuild_Finish()override{}
  void SaveState(ProjectStateContext* c)override{
    if(count){
      const bool musical=direct&&events[0].endQN>0;
      c->AddLine("CHART %d %d %d",count,(int)direct,(int)musical);
      for(int i=0;i<count;i++){
        char hex[385];
        const char* d="0123456789ABCDEF";
        auto b=(const unsigned char*)events[i].label;
        for(int j=0;j<192;j++){hex[2*j]=d[b[j]>>4];hex[2*j+1]=d[b[j]&15];}
        hex[384]=0;
        if(musical)c->AddLine("ROW %.17g %.17g %s %.17g %.17g",events[i].a,events[i].b,hex,events[i].startQN,events[i].endQN);
        else c->AddLine("ROW %.17g %.17g %s",events[i].a,events[i].b,hex);
        const auto& r=events[i].rh;
        if(r.num)c->AddLine("MTR %d %d %.17g %.17g",r.num,r.den,r.meterQN,r.meterTime);
        if(r.present)c->AddLine("RHY %d %d %d %d %d %d %d",r.n,r.flags,r.g[0],r.g[1],r.g[2],r.a,r.b);
        for(int k=4;k<20&&events[i].label[k][0];k++){
          auto extra=(const unsigned char*)events[i].label[k];
          for(int j=0;j<48;j++){hex[2*j]=d[extra[j]>>4];hex[2*j+1]=d[extra[j]&15];}
          hex[96]=0;c->AddLine("PREF %d %s",k,hex);
        }
      }
      return;
    }
    c->AddLine("BARS %.17g %.17g %.17g %.17g",t[1],t[2],t[3],t[4]);
  }
  int LoadState(const char*,ProjectStateContext* c)override{
    direct=false;free(events);events=nullptr;count=0;
    char line[512]; bool valid=false;int expected=0,musical=0;
    while(!c->GetLine(line,sizeof line)){
      if(line[0]=='>')return (valid&&count==expected)?0:-1;
      if(!valid&&!events&&!strncmp(line,"CHART ",6)){
        if(sscanf(line,"CHART %d",&expected)!=1||expected<1||expected>8192)return -1;
        int managed=0;direct=sscanf(line,"CHART %*d %d %d",&managed,&musical)>=1&&managed==1;
        if(musical&&(!direct||musical!=1))return -1;
        events=(Event*)calloc(expected,sizeof(Event));if(!events)return -1;
        continue;
      }
      if(events){
        if(count>0&&!strncmp(line,"MTR ",4)){
          auto& r=events[count-1].rh;
          if(sscanf(line+4,"%3d %3d %lf %lf",&r.num,&r.den,&r.meterQN,&r.meterTime)!=4||
             r.num<1||r.num>64||r.den<1||r.den>64||!(r.meterQN>=0&&r.meterQN<1.1e7&&r.meterTime>=0&&r.meterTime<86400))return -1;
          continue;
        }
        if(count>0&&!strncmp(line,"RHY ",4)){
          if(!parseRhythm(line+4,events[count-1].rh))return -1;
          continue;
        }
        if(count>0&&!strncmp(line,"PREF ",5)){
          char hex[97];int k=0;
          if(sscanf(line,"PREF %d %96s",&k,hex)!=2||k<4||k>=20||strlen(hex)!=96)return -1;
          auto b=events[count-1].label[k];
          const char* d="0123456789ABCDEF";
          for(int j=0;j<47;j++){
            auto a=strchr(d,hex[2*j]),z=strchr(d,hex[2*j+1]);
            if(!a||!z)return -1;
            b[j]=char(((a-d)<<4)|(z-d));
          }
          b[47]=0;continue;
        }
        if(count>=expected)return -1;
        auto& e=events[count];char hex[385];
        if(sscanf(line,"ROW %lf %lf %384s %lf %lf",&e.a,&e.b,hex,&e.startQN,&e.endQN)!=(musical?5:3)||strlen(hex)!=384||
           (musical&&(!(e.startQN>=0&&e.endQN>e.startQN&&e.endQN<1.1e7)||(count&&events[count-1].endQN>e.startQN+1e-7)))||
           !(e.a>=0&&e.b>e.a&&e.b<86400)||(count&&events[count-1].b>e.a+.0001))return -1;
        const char* d="0123456789ABCDEF";
        auto b=(unsigned char*)e.label;
        for(int j=0;j<192;j++){
          auto a=strchr(d,hex[2*j]),z=strchr(d,hex[2*j+1]);
          if(!a||!z)return -1;
          b[j]=((a-d)<<4)|(z-d);
        }
        for(auto& label:e.label)label[47]=0;
        if(!e.label[0][0])return -1;
        ++count;valid=true;continue;
      }
      if(sscanf(line,"BARS %lf %lf %lf %lf",t+1,t+2,t+3,t+4)!=4)return -1;
      for(int i=1;i<=4;i++)if(!(t[i]>t[i-1]&&t[i]<86400))return -1;
      valid=true;
    }
    return -1;
  }
  int Extended(int call,void* a,void* b,void* c)override{
    if(call==0x4e325231&&a){*(Ruler**)a=this;return 1;}
    if(call!=PCM_SOURCE_EXT_INLINEEDITOR)return 0;
    switch((intptr_t)a){
      case 0:++queries;return 1;
      case WM_CREATE:++creates;return 1;
      case WM_DESTROY:return 1;
      case WM_PAINT:++paints;render((LICE_IBitmap*)b,(REAPER_inline_positioninfo*)c,t,events,count);return 1;
    }
    return 0;
  }
};
#include "direct.inc"
static pcmsrc_register_t sourceReg={
  [](const char* name,int priority)->PCM_source*{return name&&priority==0&&!strcmp(name,type)?new Ruler:nullptr;},
  [](const char*,int)->PCM_source*{return nullptr;},
  [](int,const char**)->const char*{return nullptr;}
};
static gaccel_register_t demo={{},"N2N: Insert harmonic ruler demo (empty project)"};
static gaccel_register_t status={{},"N2N: Harmonic ruler diagnostics"};
static gaccel_register_t snapshot={{},"N2N: Insert Harmony from project chord tracks (snapshot)"};
static int insertId,statusId,chartId;
static bool command(int id,int){
  if(id==statusId){
    char s[512];
    snprintf(s,sizeof s,"Paint requests %d   Draw calls %d\nBitmap %d x %d   Scale %d/256 (0 = default)\nPixel bounds %d x %d   Row stride %d\nInline view %d x %d   Y offset %d   Rows %d\n%.2f view units/sec   Start %.3f sec",paints,draws,lastW,lastH,lastScale,lastPixelW,lastPixelH,lastStride,lastViewW,lastViewH,lastOffset,lastRows,lastPPS,lastStart);
    ShowMessageBox(s,title,0);
    return true;
  }
  if(id!=insertId&&id!=chartId)return false;
  if(id!=chartId&&CountTracks(nullptr)){ShowMessageBox("Open a new project tab with no tracks for this experiment.",title,0);return true;}
  Ruler* src=new Ruler;
  if(id==chartId){
    const char* error=loadChart(src->events,src->count);
    if(error){delete src;ShowMessageBox(error,title,0);return true;}
  }else for(int i=1;i<=4;i++){
    src->t[i]=TimeMap_GetMeasureInfo(nullptr,i,nullptr,nullptr,nullptr,nullptr,nullptr);
    if(!(src->t[i]>src->t[i-1]&&src->t[i]<86400)){delete src;ShowMessageBox("Cannot map bars 1–4.",title,0);return true;}
  }
  insertRuler(src,id==chartId,false);
  return true;
}
static int insertRuler(Ruler* src,bool preserve,bool managed){
  const int before=CountTracks(nullptr);
  if(!managed)Undo_BeginBlock();
  InsertTrackAtIndex(0,false);
  auto tr=GetTrack(nullptr,0);
  if(!tr||CountTracks(nullptr)!=before+1){delete src;if(!managed)Undo_EndBlock("N2N track unavailable",-1);return -6;}
  char name[]="#♫ Harmony";
  GetSetMediaTrackInfo_String(tr,"P_NAME",name,true);
  char one[]="1";
  GetSetMediaTrackInfo_String(tr,"P_EXT:N2NRulerDemo",one,true);
  src->direct=managed;
  if(managed)GetSetMediaTrackInfo_String(tr,"P_EXT:N2NDirectV1",one,true);
  int controller=TrackFX_AddByName(tr,"JS: N2N Ruler Control",false,-1);
  if(controller<0)controller=TrackFX_AddByName(tr,"JS: N2N Ruler Display",false,-1);
  if(controller<0)controller=TrackFX_AddByName(tr,"JS: N2NRulerDisplay",false,-1);
  if(controller>=0&&src->events){
    unsigned found=0;
    for(int j=0;j<src->count;j++)for(int k=1;k<=3;k++)
      if(*src->events[j].label[k])found|=1<<k;
    const int mode=(found&4)?2:(found&2)?1:(found&8)?3:0;
    TrackFX_SetParamNormalized(tr,controller,0,(17+mode*2)/31.);
  }
  bool embedded=embed(tr,controller);
  if(embedded)TrackFX_Show(tr,controller,2);
  auto item=AddMediaItemToTrack(tr);
  auto take=item?AddTakeToMediaItem(item):nullptr;
  if(!take||!SetMediaItemTake_Source(take,src)){
    delete src;if(tr)DeleteTrack(tr);
    if(!managed)Undo_EndBlock("N2N demo failed",-1);
    if(!managed)ShowMessageBox("REAPER could not attach the ruler source.",title,0);return -6;
  }
  SetMediaTrackInfo_Value(tr,"B_MAINSEND",0);
  SetMediaTrackInfo_Value(tr,"B_SHOWINMIXER",0);
  bool pinned=SetMediaTrackInfo_Value(tr,"B_TCPPIN",1);
  SetMediaTrackInfo_Value(tr,"I_HEIGHTOVERRIDE",128);
  // The container is a 1x drawing surface. REAPER must not stretch the
  // take globally in addition to our per-boundary tempo-map conversion.
  if(managed)SetMediaItemInfo_Value(item,"C_BEATATTACHMODE",0);
  SetMediaItemInfo_Value(item,"B_LOOPSRC",0);
  SetMediaItemInfo_Value(item,"D_LENGTH",src->GetLength());
  int selected=preserve?CountSelectedMediaItems(nullptr):0;
  auto saved=(MediaItem**)calloc(selected,sizeof(MediaItem*));
  if(selected&&!saved){DeleteTrack(tr);if(!managed)Undo_EndBlock("N2N import failed",-1);return -6;}
  for(int j=0;j<selected;j++)saved[j]=GetSelectedMediaItem(nullptr,j);
  if(preserve)SelectAllMediaItems(nullptr,false);
  SetMediaItemSelected(item,true);
  TrackList_AdjustWindows(false);UpdateArrange();
  Main_OnCommand(40847,0);
  if(preserve)SetMediaItemSelected(item,false);
  for(int j=0;j<selected;j++)SetMediaItemSelected(saved[j],true);
  free(saved);
  if(!managed)Undo_EndBlock("Insert N2N Harmony",-1);
  UpdateArrange();
  if(managed)return controller<0?4:!embedded?5:1;
  if(controller<0)ShowMessageBox("Display controller missing. Install N2N Ruler Control.jsfx in Effects and rescan, then add N2N Ruler Control to this track.",title,0);
  else if(!embedded)TrackFX_Show(tr,controller,3);
  if(!pinned)ShowMessageBox("Track created. This REAPER build did not accept track pinning.",title,0);
  return 1;
}
static reaper_plugin_info_t* host;
int connect(reaper_plugin_info_t* r){
  if(!r){
    if(host){
      api(host,false);
      host->Register("-gaccel",&snapshot);
      host->Register("-timer",(void*)poll);
      host->Register("-hookcommand",(void*)command);
      host->Register("-gaccel",&status);host->Register("-gaccel",&demo);
      host->Register("-pcmsrc",&sourceReg);host=nullptr;paletteOwner=nullptr;palette=defaults;
    }
    return 0;
  }
  if(host || !r->Register || r->caller_version!=REAPER_PLUGIN_VERSION||!r->GetFunc)return 0;
  if(!bind(r)||!bindPanel(r)||!bindImport(r))return 0;
  if(r->GetFunc("N2N_HarmonyBuildV1") || r->GetFunc("N2N_HarmonyBuildV3") || !bindDirect(r)) return 0;
  paramName=(decltype(paramName))r->GetFunc("TrackFX_GetParamName");
  writeProject=(decltype(writeProject))r->GetFunc("SetProjExtState");
  dirtyProject=(decltype(dirtyProject))r->GetFunc("MarkProjectDirty");
  readProject=(decltype(readProject))r->GetFunc("GetProjExtState");
  auto reg=r->Register;
  insertId=reg("command_id",(void*)"N2N_RULER_TEST_INSERT");
  statusId=reg("command_id",(void*)"N2N_RULER_TEST_STATUS");
  chartId=reg("command_id",(void*)"N2N_RULER_PROJECT_CHORDS");
  snapshot.accel.cmd=chartId;
  demo.accel.cmd=insertId;status.accel.cmd=statusId;
  if(chartId<=0||insertId<=0||statusId<=0||!reg("pcmsrc",&sourceReg))return 0;
  if(reg("gaccel",&demo)){
    if(reg("gaccel",&status)){
      if(reg("hookcommand",(void*)command)){
        if(reg("gaccel",&snapshot)){
          if(reg("timer",(void*)poll)){
            if(api(r,true)){host=r;return 1;}
            api(r,false);
            reg("-timer",(void*)poll);
          }
          reg("-gaccel",&snapshot);
        }
        reg("-hookcommand",(void*)command);
      }
      reg("-gaccel",&status);
    }
    reg("-gaccel",&demo);
  }
  reg("-pcmsrc",&sourceReg);return 0;
}

} // namespace n2n_ruler
