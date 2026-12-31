static char chunk[512]="<TRACK\n<FXCHAIN\n<JS \"N2N Ruler Control.jsfx\"\n>\nWAK 0 2\n>\n>\n";
static void testProject(){
  TrackFX_GetCount=[](MediaTrack*){return 1;};
  GetTrackStateChunk=[](MediaTrack*,char* buf,int,bool){strcpy(buf,chunk);return true;};
  SetTrackStateChunk=[](MediaTrack*,const char* buf,bool){strcpy(chunk,buf);return true;};
  assert(embed((MediaTrack*)1,0)&&strstr(chunk,"WAK 0 3"));
  controllerLabel="JS: N2N Ruler Display";
  strcpy(chunk,"<TRACK\n<FXCHAIN\n<JS N2NRulerDisplay.jsfx\n>\nWAK 0 2\n>\n>\n");
  assert(embed((MediaTrack*)1,0)&&strstr(chunk,"WAK 0 3"));
  assert(!embed((MediaTrack*)1,1));
  strcat(chunk,"WAK 0 0\n");assert(!embed((MediaTrack*)1,0));
  tracks=2;
  GetTrack=[](ReaProject*,int i){return (MediaTrack*)(intptr_t)(i+1);};
  GetSetMediaTrackInfo_String=[](MediaTrack* tr,const char* key,char* buf,bool write){
    assert(!write);if(strcmp(key,"P_EXT:N2N:ID"))return false;
    strcpy(buf,tr==(MediaTrack*)1?"1_1":"6_1");return true;
  };
  CountTrackMediaItems=[](MediaTrack*){return 4;};
  GetTrackMediaItem=[](MediaTrack* tr,int j){return (MediaItem*)((intptr_t)tr*4+j);};
  GetMediaItemInfo_Value=[](MediaItem* item,const char* key){return !strcmp(key,"D_LENGTH")?2.:2.*((intptr_t)item%4);};
  GetSetMediaItemInfo=[](MediaItem* item,const char*,void* v)->void*{
    assert(!v);const char* labels[]={"1","1","b7/2","5⁷","G","G","F/A","D⁷"};return (void*)labels[(intptr_t)item-4];
  };
  Ruler r;assert(!loadChart(r.events,r.count));assert(r.count==4&&r.GetLength()==8);
  assert(!strcmp(r.events[2].label[2],"F/A")&&!*r.events[2].label[1]);
  State state;r.SaveState(&state);Ruler saved;
  assert(!saved.LoadState("",&state)&&saved.count==4&&!memcmp(saved.events,r.events,4*sizeof(Event)));
  auto copy=saved.Duplicate();assert(copy->GetLength()==8);delete copy;
  assert(degree("♭7")==10&&degree("#4")==6);
  REAPER_inline_positioninfo p{};p.width=800;p.height=100;p.pixels_per_second=100;
  Bitmap b(1600,200,2);
  saved.Extended(PCM_SOURCE_EXT_INLINEEDITOR,(void*)WM_PAINT,&b,&p);
  assert(b.at(850,198)==guideColor(palette.rgb[2]));
  assert(b.at(400,20)==0xff06090d);
  FILE*f=fopen("chart.bgra","wb");
  for(int y=0;y<b.h;y++)fwrite(&b.buf[y*b.getRowSpan()],4,b.w,f);
  fclose(f);
}
static void testOverlaps(){
  static double starts[]={4,0,2,2,7,8,9};
  static double lengths[]={2,2.00011,3,1,0,2,1};
  static const char* names[]={"5","1","1","1","2","4","6m","D","G","G","G","A","C","Em"};
  CountTrackMediaItems=[](MediaTrack*){return 7;};
  GetTrackMediaItem=[](MediaTrack* tr,int i){return (MediaItem*)((intptr_t)tr*7+i);};
  GetMediaItemInfo_Value=[](MediaItem* it,const char* key){
    int i=(intptr_t)it%7;
    return !strcmp(key,"D_LENGTH")?lengths[i]:starts[i];
  };
  GetSetMediaItemInfo=[](MediaItem* it,const char*,void* v)->void*{
    assert(!v);return (void*)names[(intptr_t)it-7];
  };
  Ruler r;assert(!loadChart(r.events,r.count)&&r.count==6);
  auto e=r.events;
  assert(e[0].b==2&&e[1].a==2&&e[1].b==4&&e[2].a==4&&e[2].b==6);
  assert(e[3].a==7&&e[3].b==8&&e[4].b==9&&e[5].b==10);
  assert(!strcmp(e[2].label[2],"D")&&!strcmp(e[5].label[2],"Em"));
  assert(lengths[1]==2.00011&&lengths[2]==3);
  State state;r.SaveState(&state);Ruler saved;
  assert(!saved.LoadState("",&state)&&saved.count==6&&!memcmp(saved.events,e,6*sizeof(Event)));
  names[3]="7";Ruler conflict;
  auto error=loadChart(conflict.events,conflict.count);
  assert(error&&strstr(error,"3 (1)")&&strstr(error,"4 (7)")&&strstr(error,"2.000000000"));
  names[3]="1";starts[1]=-.25;Ruler pickup;
  assert(!loadChart(pickup.events,pickup.count)&&pickup.events[0].a==0&&!strcmp(pickup.events[0].label[2],"G"));
  lengths[6]=0;Ruler finalZero;
  error=loadChart(finalZero.events,finalZero.count);
  assert(error&&strstr(error,"7 (6m)"));
}
