static double itemLength,lockedItem;
static int updated;
static bool owned=true;
static void testDirect(){
  char text[2048]={};
  auto file=fopen("fixture.txt","rb");assert(file);
  auto length=fread(text,1,sizeof(text)-1,file);fclose(file);assert(length>0);
  tracks=0;attached=nullptr;
  auto proj=(ReaProject*)1;
  TimeMap2_QNToTime=[](ReaProject*,double qn){return qn<2?qn*.5:1+qn-2;};
  TrackFX_GetCount=[](MediaTrack*){return 0;};
  GetSetMediaTrackInfo_String=[](MediaTrack*,const char* key,char* value,bool set){
    if(!set)strcpy(value,owned||strcmp(key,"P_EXT:N2NDirectV1")?"1":"");
    return true;
  };
  SetMediaItemInfo_Value=[](MediaItem*,const char* k,double v){if(!strcmp(k,"D_LENGTH"))itemLength=v;return true;};
  CountSelectedMediaItems=[](ReaProject*){return 0;};SelectAllMediaItems=[](ReaProject*,bool){};
  SetMediaItemSelected=[](MediaItem*,bool){};
  Main_OnCommand=[](int n,int){assert(n==40847);};
  TrackFX_SetParamNormalized=[](MediaTrack*,int,int,double){return true;};
  assert(publish((ReaProject*)2,text)==-1);
  assert(publish(proj,"N2N1\ninvalid\n")==-3&&!tracks);
  void* args[]={proj,text};assert((intptr_t)publishVar(args,2)==5);
  assert(tracks==1&&itemLength==4&&!blocks);
  auto r=(Ruler*)attached;
  assert(r->direct&&r->count==5&&r->events[2].a==.75&&r->events[2].b==2);
  assert(!strcmp(r->events[2].label[2],"F#/A#"));
  State state;r->SaveState(&state);Ruler loaded;
  assert(!loaded.LoadState("",&state)&&loaded.direct&&loaded.count==5);
  CountTrackMediaItems=[](MediaTrack*){return 1;};
  CountTakes=[](MediaItem*){return 1;};
  GetActiveTake=[](MediaItem*){return (MediaItem_Take*)2;};
  GetMediaItemTake_Source=[](MediaItem_Take*){return attached;};
  GetMediaItemInfo_Value=[](MediaItem*,const char* k){return !strcmp(k,"D_LENGTH")?itemLength:!strcmp(k,"C_LOCK")?lockedItem:0.;};
  GetMediaItemTakeInfo_Value=[](MediaItem_Take*,const char* k){return !strcmp(k,"D_PLAYRATE")?1.:0.;};
  UpdateItemInProject=[](MediaItem*){++updated;};
  assert(publish(proj,text)==3&&!updated);
  owned=false;assert(publish(proj,text)==-4);owned=true;
  lockedItem=1;assert(publish(proj,text)==-5);lockedItem=0;
  itemLength=3;assert(publish(proj,text)==-5);itemLength=4;
  tracks=2;assert(publish(proj,text)==-2);tracks=1;
  TimeMap2_QNToTime=[](ReaProject*,double qn){return qn*.5;};
  assert(publish(proj,text)==2&&updated==1&&itemLength==2.5&&tracks==1);
  assert(loaded.events[2].startQN==1.5&&loaded.events[2].endQN==3);
  // The timer must run even when no display JSFX is present.
  static int stateID=50;
  GetProjectStateChangeCount=[](ReaProject*){return stateID;};
  auto refresh=[](){++stateID;poll();};
  TimeMap2_QNToTime=[](ReaProject*,double q){return q<=1?q*.5:.5+(q-1)*.75;};
  refresh();
  assert(itemLength==3.5&&updated==2&&r->events[2].a==.875&&r->events[2].b==2.);
  assert(publish(proj,text)==3);refresh();assert(updated==2);
  // Same total length, different interior. A single stretch ratio cannot work.
  TimeMap2_QNToTime=[](ReaProject*,double q){return q<=3?q*.5:1.5+(q-3);};
  refresh();assert(updated==3&&itemLength==3.5&&r->events[2].b==1.5);
  // Ramp inside the last event and across beat boundaries.
  TimeMap2_QNToTime=[](ReaProject*,double q){return .4*q+.04*q*q;};
  lockedItem=1;refresh();assert(updated==3);lockedItem=0;
  itemLength=3.1;refresh();assert(updated==3&&itemLength==3.1);
  itemLength=3.5;refresh();assert(updated==4&&itemLength==3.);
  for(int i=0;i<5;i++)assert(r->events[i].b==TimeMap2_QNToTime(proj,r->events[i].endQN));
  State saved;r->SaveState(&saved);Ruler reopened;
  assert(!reopened.LoadState("",&saved));
  attached=&reopened;
  TimeMap2_QNToTime=[](ReaProject*,double q){return .5*q;};
  refresh();assert(itemLength==2.5&&reopened.events[2].a==.75);
  // An old seconds-only item stays intact until the builder sends ticks.
  State legacy;
  legacy.AddLine("CHART 5 1");
  for(int i=1;i<=5;++i){
    char row[512];strcpy(row,saved.data[i]);
    char *hex=strchr(strchr(strchr(row,' ')+1,' ')+1,' ')+1;
    hex[384]=0;legacy.AddLine("%s",row);
  }
  Ruler prev;assert(!prev.LoadState("",&legacy));attached=&prev;
  itemLength=3.;refresh();assert(itemLength==3.&&prev.events[0].endQN==0);
  assert(publish(proj,text)==2&&prev.events[0].endQN==1&&itemLength==2.5);
  attached=r;itemLength=3.;refresh();assert(itemLength==2.5);
  puts("PASS beat anchors, mid-bar steps, equal-length edits, ramp, trim, lock, save/reopen and legacy upgrade");
  REAPER_inline_positioninfo view{};view.width=800;view.height=100;view.pixels_per_second=320;
  Bitmap b(1600,200,2);r->Extended(PCM_SOURCE_EXT_INLINEEDITOR,(void*)WM_PAINT,&b,&view);
  FILE*f=fopen("direct.bgra","wb");for(int y=0;y<b.h;y++)fwrite(&b.buf[y*b.getRowSpan()],4,b.w,f);fclose(f);
  auto mixed=fopen("rhythm.txt","rb");assert(mixed);
  char v2[4096]={};assert(fread(v2,1,sizeof v2-1,mixed)>0);fclose(mixed);
  assert(publish(proj,v2)==2&&r->count==9);
  TimeMap2_QNToTime=[](ReaProject*,double q){return .4*q+.04*q*q;};
  refresh();
  assert(r->events[1].rh.g[0]==13&&r->events[4].rh.n==4);
  for(int i=0;i<9;i++)assert(r->events[i].b==TimeMap2_QNToTime(proj,r->events[i].endQN));
  assert(itemLength==r->events[8].b);
  delete attached;
}
