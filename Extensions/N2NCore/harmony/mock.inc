static int tracks,opened,pins,blocks,alerts;
static PCM_source* attached;
static void testCommands(){
  TrackFX_AddByName=[](MediaTrack*,const char* name,bool,int){assert(!strcmp(name,"JS: N2N Ruler Control"));return 0;};
  TrackFX_Show=[](MediaTrack*,int,int flag){assert(flag==3);};
  insertId=1201;statusId=1202;
  CountTracks=[](ReaProject*){return tracks;};
  InsertTrackAtIndex=[](int,bool){tracks++;};
  TimeMap_GetMeasureInfo=[](ReaProject*,int n,double*,double*,int*,int*,double*){return 1.5*n;};
  GetTrack=[](ReaProject*,int){return (MediaTrack*)1;};
  AddMediaItemToTrack=[](MediaTrack*){return (MediaItem*)2;};
  AddTakeToMediaItem=[](MediaItem*){return (MediaItem_Take*)3;};
  SetMediaItemTake_Source=[](MediaItem_Take*,PCM_source* s){attached=s;return true;};
  GetSetMediaTrackInfo_String=[](MediaTrack*,const char*,char*,bool){return true;};
  SetMediaTrackInfo_Value=[](MediaTrack*,const char* name,double v){if(!strcmp(name,"B_TCPPIN")&&v==1)pins++;return true;};
  SetMediaItemInfo_Value=[](MediaItem*,const char* k,double v){if(!strcmp(k,"D_LENGTH"))assert(v==6);return true;};
  SetMediaItemSelected=[](MediaItem*,bool b){assert(b);};
  TrackList_AdjustWindows=[](bool){};
  UpdateArrange=[](){};
  Main_OnCommand=[](int n,int){assert(n==40847);opened++;};
  ShowMessageBox=[](const char*,const char*,int){alerts++;return 1;};
  Undo_BeginBlock=[](){blocks++;};
  Undo_EndBlock=[](const char*,int){blocks--;};
  assert(!command(20,0));
  assert(command(insertId,0)&&tracks==1&&opened==1&&pins==1&&!blocks&&attached->GetLength()==6);
  assert(command(insertId,0)&&tracks==1&&opened==1&&alerts==1);
  assert(command(statusId,0)&&alerts==2);
  assert(command(statusId,0));
  delete attached;
}
static const char* controllerLabel="JS: N2N Ruler Control";
static int flags=19,requestId=0,n2nCalls=0,swingCalls=0;
static int noteState=0,setting=1,rev=2;
static void testPanel(){
  EnumProjects=[](int,char*,int){return (ReaProject*)1;};
  GetProjectStateChangeCount=[](ReaProject*){return rev;};
  ValidatePtr2=[](ReaProject*,void*,const char*){return true;};
  GetSetMediaTrackInfo_String=[](MediaTrack*,const char*,char* v,bool set){assert(!set);strcpy(v,"1");return true;};
  TrackFX_GetCount=[](MediaTrack*){return 2;};
  TrackFX_GetFXName=[](MediaTrack*,int fx,char* v,int){strcpy(v,fx?"JS: SwingProjectMIDI":controllerLabel);return true;};
  TrackFX_GetParamNormalized=[](MediaTrack*,int fx,int param){assert(!fx);return param==5?noteState/2.:param?requestId/2.:flags/31.;};
  TrackFX_SetParamNormalized=[](MediaTrack*,int fx,int param,double v){if(param==5){noteState=int(2*v);return true;}assert(!fx&&param==1&&v==0);requestId=0;return true;};
  TrackFX_Show=[](MediaTrack*,int fx,int mode){assert(fx==1&&mode==3);swingCalls++;};
  NamedCommandLookup=[](const char* n){assert(!strcmp(n,"_N2NCOREOpenGUI"));return 33;};
  Main_OnCommand=[](int n,int){assert(n==33);n2nCalls++;};
  poll();assert(display==19);
  controllerLabel="JS: N2N Ruler Display";++rev;flags=17;poll();assert(display==17);
  controllerLabel="N2N Ruler Control";++rev;flags=19;poll();assert(display==19);
  assert(matchesFx("N2NRulerDisplay",panelName)&&!matchesFx("Other",panelName));
  requestId=1;poll();poll();assert(swingCalls==1);
  requestId=2;poll();poll();assert(n2nCalls==1);
  flags=21;poll();assert(display==21);
  paramName=[](MediaTrack*,int,int i,char* v,int){assert(i==5);strcpy(v,"Rhythm lane");return true;};
  readProject=[](ReaProject*,const char*,const char* k,char* v,int){
    if(strcmp(k,"HarmonyRhythmV1"))return 0;
    sprintf(v,"%d",setting);return 1;
  };
  writeProject=[](ReaProject*,const char*,const char* k,const char* v){
    assert(!strcmp(k,"HarmonyRhythmV1"));setting=atoi(v);++rev;return 1;
  };
  ++rev;poll();assert(!noteState);
  subdivided=true;poll();assert(noteState==1);
  noteState=2;poll();poll();assert(!noteState&&!setting&&!rhythmMode);
  noteState=2;poll();poll();assert(noteState==1&&setting==2&&rhythmMode==2);
  setting=1;++rev;poll();assert(!noteState&&rhythmMode==1);
  readProject=nullptr;writeProject=nullptr;paramName=nullptr;
}
