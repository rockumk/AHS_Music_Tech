// One display per active project. FX params are stored by REAPER.
// Flags: bit 0 numbers, bits 1-2 off/REL/ABS/PREF, bit 3 swap, bit 4 bass.
static int rhythmMode=1;
static bool subdivided=false;
static bool (*paramName)(MediaTrack*,int,int,char*,int);
static int (*writeProject)(ReaProject*,const char*,const char*,const char*);
static void (*dirtyProject)(ReaProject*);
static int display=21,harmonyFont=0,prefIndex=0;
static int (*readProject)(ReaProject*,const char*,const char*,char*,int);
static const char panelName[]="N2N Ruler Control";
static bool matchesFx(const char* actual,const char* wanted){
  if(!strncmp(actual,"JS: ",4))actual+=4;
  if(!strcmp(actual,wanted))return true;
  return !strcmp(wanted,panelName) &&
         (!strcmp(actual,"N2N Ruler Display")||!strcmp(actual,"N2NRulerDisplay"));
}
static int findFx(MediaTrack* tr,const char* name){
  char buf[512];
  for(int i=0;i<TrackFX_GetCount(tr);++i){
    if(TrackFX_GetFXName(tr,i,buf,sizeof buf)&&
       matchesFx(buf,name))return i;
  }
  return -1;
}
static void launch(int request){
  if(request==2){
    int id=NamedCommandLookup("_N2NCOREOpenGUI");
    if(id)Main_OnCommand(id,0);
    else ShowMessageBox("Open N2N requires the Numbers2Notes Core extension.",title,0);
  }else if(request==1){
    for(int i=0;i<CountTracks(nullptr);i++){
      auto tr=GetTrack(nullptr,i);
      int fx=findFx(tr,"SwingProjectMIDI");
      if(fx>=0){TrackFX_Show(tr,fx,3);return;}
    }
    ShowMessageBox("This project has no SwingProjectMIDI instance. Add it to N2N Harmony to use SWING.",title,0);
  }
}
static void followTempo(ReaProject*,MediaTrack*);
static void poll(){
  static ReaProject* previous=nullptr;
  static int revision=-1,index=-1;
  static MediaTrack* track=nullptr;
  static bool busy=false,hasNote=false;
  if(busy)return;
  auto project=EnumProjects(-1,nullptr,0);
  if(!project)return;
  selectProject(project);
  int state=GetProjectStateChangeCount(project);
  bool changed=project!=previous;
  if(changed||revision!=state){
    if(readProject){
      char mode[16]={};readProject(project,"N2N","HarmonyRhythmV1",mode,sizeof mode);
      int value=mode[0]>='0'&&mode[0]<='2'?mode[0]-'0':1;
      if(value!=rhythmMode){rhythmMode=value;UpdateArrange();}
      char font[16]={};readProject(project,"N2N","HarmonyFontV1",font,sizeof font);
      int index=font[0]>='0'&&font[0]<='3'?font[0]-'0':0;
      if(harmonyFont!=index){harmonyFont=index;UpdateArrange();}
    }
    previous=project;revision=state;track=nullptr;index=-1;
    MediaTrack* candidate=nullptr;int found=0;
    for(int i=0;i<CountTracks(project);i++){
      auto tr=GetTrack(project,i);
      char tag[4096]={};
      if(GetSetMediaTrackInfo_String(tr,"P_EXT:N2NRulerDemo",tag,false)&&!strcmp(tag,"1")){
        candidate=tr;++found;
        index=findFx(tr,panelName);
        if(index>=0)track=tr;
      }
    }
    char label[64]={};
    hasNote=track&&paramName&&paramName(track,index,5,label,sizeof label)&&strstr(label,"Rhythm lane");
    subdivided=false;
    if(found==1){busy=true;followTempo(project,candidate);busy=false;}
    else track=nullptr;
  }
  int next=21,request=0,pref=0;
  if(track&&ValidatePtr2(project,track,"MediaTrack*")){
    char name[512]={};
    if(!TrackFX_GetFXName(track,index,name,sizeof name)||
       !matchesFx(name,panelName)){revision=-1;return;}
    if(hasNote&&writeProject&&readProject){
      // 0/1 mirrors project state. 2 requests one toggle.
      const int note=(int)(TrackFX_GetParamNormalized(track,index,5)*2+.5);
      bool active=rhythmMode==2||(rhythmMode==1&&subdivided);
      busy=true;
      if(note==2&&!changed&&writeProject(project,"N2N","HarmonyRhythmV1",active?"0":"2")>0){
        rhythmMode=active?0:2;active=!active;
        if(dirtyProject)dirtyProject(project);
        UpdateArrange();
      }
      if(note!=(int)active)TrackFX_SetParamNormalized(track,index,5,active?.5:0);
      busy=false;
    }
    next=(int)(TrackFX_GetParamNormalized(track,index,0)*31+.5)&31;
    if(!(next&7))next|=1;
    pref=(int)(TrackFX_GetParamNormalized(track,index,2)*16+.5);
    request=(int)(TrackFX_GetParamNormalized(track,index,1)*2+.5);
  }
  busy=true;
  if(display!=next||prefIndex!=pref){display=next;prefIndex=pref;UpdateArrange();}
  if(request&&TrackFX_SetParamNormalized(track,index,1,0)&&!changed)launch(request);
  busy=false;
}
