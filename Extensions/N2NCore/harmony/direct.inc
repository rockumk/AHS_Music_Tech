// Single synchronous submission, inside the caller's render undo block.
// Line format: end ticks, Numbers, REL, ABS, PREF. Start ticks may
// differ from the previous end when there is a gap in the chart.
static bool decode(ReaProject* proj,const char* p,Ruler& dst){
  bool v3=p&&!strncmp(p,"N2N3\n",5);
  bool v2=v3||(p&&!strncmp(p,"N2N2\n",5));
  if(!v2&&(!p||strncmp(p,"N2N1\n",5)))return false;
  p+=5; int rows=0;
  for(auto q=p;*q;q++)if(*q=='\n'&&++rows>8192)return false;
  if(!rows)return false;
  dst.events=(Event*)calloc(rows,sizeof(Event));if(!dst.events)return false;
  while(*p){
    if(dst.count>=rows)return false;
    Event& e=dst.events[dst.count];
    char* next=nullptr;
    double a=strtod(p,&next);if(next==p||*next!='\t')return false;
    p=next+1;double b=strtod(p,&next);
    if(next==p||*next!='\t'||!(a>=0&&b>a&&b<1e10))return false;
    p=next+1;
    if(v2){
      auto tab=strpbrk(p,"\t\r\n");
      if(!tab||*tab!='\t'||tab-p>60||!parseRhythm(p,e.rh))return false;
      p=tab+1;
    }
    if(v3){
      auto tab=strpbrk(p,"\t\r\n");
      if(!tab||*tab!='\t'||tab-p>45||!parseMeter(p,e.rh))return false;
      if(e.rh.num)e.rh.meterTime=TimeMap2_QNToTime(proj,e.rh.meterQN);
      p=tab+1;
    }
    e.startQN=a/960.;e.endQN=b/960.;
    if(dst.count&&dst.events[dst.count-1].endQN>e.startQN+1e-7)return false;
    e.a=TimeMap2_QNToTime(proj,e.startQN);
    e.b=TimeMap2_QNToTime(proj,e.endQN);
    if(!(e.a>=0&&e.b>e.a&&e.b<86400)||(dst.count&&dst.events[dst.count-1].b>e.a+.000001))return false;
    for(int j=0;j<20;j++){
      auto end=strpbrk(p,"\n\r\t");
      if(!end||(*end!='\t'&&*end!='\n')||(*end=='\n'&&j<3)||(*end=='\t'&&j==19)||end-p>=48||(j==0&&end==p))return false;
      memcpy(e.label[j],p,end-p);p=end+1;if(*end=='\n')break;
    }
    dst.count++;
  }
  return dst.count==rows;
}
// Only called from the main-thread project timer. Map every boundary,
 // including inner changes which leave the overall duration unchanged.
static void followTempo(ReaProject* proj,MediaTrack* tr){
  if(!TimeMap2_QNToTime||!UpdateItemInProject||!GetMediaItemTake_Source||!GetMediaItemTakeInfo_Value||
     !GetActiveTake||!CountTakes||!CountTrackMediaItems||!tr||CountTrackMediaItems(tr)!=1)return;
  char tag[4096]={};
  if(!GetSetMediaTrackInfo_String(tr,"P_EXT:N2NDirectV1",tag,false)||strcmp(tag,"1"))return;
  auto item=GetTrackMediaItem(tr,0);
  auto take=item&&CountTakes(item)==1?GetActiveTake(item):nullptr;
  auto src=take?GetMediaItemTake_Source(take):nullptr;
  Ruler* chart=nullptr;
  if(!src||!src->GetType()||strcmp(src->GetType(),type)||
     src->Extended(0x4e325231,&chart,nullptr,nullptr)!=1||!chart||!chart->direct||
     !chart->count||!chart->events||!(chart->events[0].endQN>0))return;
  for(int i=0;i<chart->count;i++)
    if((chart->events[i].rh.flags&8)||(i&&chart->events[i].rh.num)){subdivided=true;break;}
  if(GetMediaItemInfo_Value(item,"C_LOCK")!=0||
     fabs(GetMediaItemInfo_Value(item,"D_POSITION"))>1e-6||
     fabs(GetMediaItemTakeInfo_Value(take,"D_STARTOFFS"))>1e-6||
     fabs(GetMediaItemTakeInfo_Value(take,"D_PLAYRATE")-1)>1e-6)return;
  const double length=GetMediaItemInfo_Value(item,"D_LENGTH");
  if(fabs(length-chart->GetLength())>1e-5)return; // preserve trims
  const int n=chart->count;
  struct Span {double a,b,mark;};
  auto next=(Span*)malloc(sizeof(Span)*n);if(!next)return;
  bool changed=false;
  for(int i=0;i<n;i++){
    const auto& e=chart->events[i];
    const double a=i&&e.startQN==chart->events[i-1].endQN?next[i-1].b:TimeMap2_QNToTime(proj,e.startQN);
    const double b=TimeMap2_QNToTime(proj,e.endQN);
    if(!(a>=0&&b>a&&b<86400)||(i&&next[i-1].b>a+1e-6)){free(next);return;}
    const double mark=e.rh.num?TimeMap2_QNToTime(proj,e.rh.meterQN):0;
    if(!(mark>=0&&mark<86400)){free(next);return;}
    next[i]={a,b,mark};
    if(fabs(mark-e.rh.meterTime)>1e-9)changed=true;
    if(fabs(a-e.a)>1e-9||fabs(b-e.b)>1e-9)changed=true;
  }
  if(!changed){free(next);return;}
  const double end=next[n-1].b;
  auto swapTimes=[&](){
    for(int i=0;i<n;i++){
      auto& e=chart->events[i];Span prior={e.a,e.b,e.rh.meterTime};e.rh.meterTime=next[i].mark;
      e.a=next[i].a;e.b=next[i].b;next[i]=prior;
    }
  };
  swapTimes();
  if(fabs(length-end)>1e-9&&!SetMediaItemInfo_Value(item,"D_LENGTH",end)){
    swapTimes();free(next);return;
  }
  free(next);
  UpdateItemInProject(item);UpdateArrange();
}
static int insertRuler(Ruler*,bool,bool);
static int publish(ReaProject* proj,const char* payload){
  if(!proj||proj!=EnumProjects(-1,nullptr,0))return -1;
  MediaTrack* track=nullptr;
  for(int i=0;i<CountTracks(proj);++i){
    auto tr=GetTrack(proj,i);char tag[4096]={};
    if(GetSetMediaTrackInfo_String(tr,"P_EXT:N2NRulerDemo",tag,false)&&!strcmp(tag,"1")){
      if(track)return -2;
      track=tr;
    }
  }
  auto fresh=new Ruler;
  if(!decode(proj,payload,*fresh)){delete fresh;return -3;}
  if(!track)return insertRuler(fresh,true,true);
  char tag[4096]={};
  if(!GetSetMediaTrackInfo_String(track,"P_EXT:N2NDirectV1",tag,false)||strcmp(tag,"1")){
    delete fresh;return -4;
  }
  auto item=CountTrackMediaItems(track)==1?GetTrackMediaItem(track,0):nullptr;
  auto take=item&&CountTakes(item)==1?GetActiveTake(item):nullptr;
  auto source=take?GetMediaItemTake_Source(take):nullptr;
  Ruler* old=nullptr;
  if(!source||!source->GetType()||strcmp(source->GetType(),type)||
     source->Extended(0x4e325231,&old,nullptr,nullptr)!=1||!old||!old->direct||
     GetMediaItemInfo_Value(item,"C_LOCK")!=0||
     fabs(GetMediaItemInfo_Value(item,"D_POSITION"))>.000001||
     fabs(GetMediaItemInfo_Value(item,"D_LENGTH")-old->GetLength())>.00001||
     fabs(GetMediaItemTakeInfo_Value(take,"D_STARTOFFS"))>.000001||
     fabs(GetMediaItemTakeInfo_Value(take,"D_PLAYRATE")-1)>.000001){
    delete fresh;return -5;
  }
  if(old->count==fresh->count&&!memcmp(old->events,fresh->events,old->count*sizeof(Event))){
    delete fresh;return 3;
  }
  auto prior=old->events;int priorCount=old->count;
  old->events=fresh->events;old->count=fresh->count;fresh->events=prior;
  if(!SetMediaItemInfo_Value(item,"D_LENGTH",old->GetLength())){
    fresh->events=old->events;old->events=prior;old->count=priorCount;delete fresh;return -6;
  }
  delete fresh;
  UpdateItemInProject(item);UpdateArrange();return 2;
}
static void* publishVar(void** args,int n){
  return (void*)(intptr_t)(n==2?publish((ReaProject*)args[0],(const char*)args[1]):-1);
}
static char definition[]="int\0ReaProject*,const char*\0project,events\0Build or update the Numbers2Notes Harmony ruler from a validated chart.";
static bool api(reaper_plugin_info_t* r,bool add){
  bool ok=true;
  auto reg=[&](const char* key,void* data){
    if(!r->Register(key,data))ok=false;
  };
  reg(add?"API_N2N_HarmonyColorsV1":"-API_N2N_HarmonyColorsV1",(void*)applyColors);
  reg(add?"APIdef_N2N_HarmonyColorsV1":"-APIdef_N2N_HarmonyColorsV1",colorDef);
  reg(add?"APIvararg_N2N_HarmonyColorsV1":"-APIvararg_N2N_HarmonyColorsV1",(void*)colorsVar);
  reg(add?"API_N2N_HarmonyColorsV2":"-API_N2N_HarmonyColorsV2",(void*)applyColors);
  reg(add?"APIdef_N2N_HarmonyColorsV2":"-APIdef_N2N_HarmonyColorsV2",colorDef);
  reg(add?"APIvararg_N2N_HarmonyColorsV2":"-APIvararg_N2N_HarmonyColorsV2",(void*)colorsVar);
  reg(add?"API_N2N_HarmonyBuildV1":"-API_N2N_HarmonyBuildV1",(void*)publish);
  reg(add?"APIdef_N2N_HarmonyBuildV1":"-APIdef_N2N_HarmonyBuildV1",definition);
  reg(add?"APIvararg_N2N_HarmonyBuildV1":"-APIvararg_N2N_HarmonyBuildV1",(void*)publishVar);
  reg(add?"API_N2N_HarmonyBuildV2":"-API_N2N_HarmonyBuildV2",(void*)publish);
  reg(add?"APIdef_N2N_HarmonyBuildV2":"-APIdef_N2N_HarmonyBuildV2",definition);
  reg(add?"APIvararg_N2N_HarmonyBuildV2":"-APIvararg_N2N_HarmonyBuildV2",(void*)publishVar);
  reg(add?"API_N2N_HarmonyBuildV3":"-API_N2N_HarmonyBuildV3",(void*)publish);
  reg(add?"APIdef_N2N_HarmonyBuildV3":"-APIdef_N2N_HarmonyBuildV3",definition);
  reg(add?"APIvararg_N2N_HarmonyBuildV3":"-APIvararg_N2N_HarmonyBuildV3",(void*)publishVar);
  return ok;
}
