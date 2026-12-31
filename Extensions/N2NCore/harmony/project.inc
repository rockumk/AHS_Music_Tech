// Read existing chart items once. Keep their timings and labels private to the new source.
struct Rhythm {int n,flags,g[3],a,b;bool present; int num,den; double meterQN,meterTime;};
static bool parseMeter(const char* p,Rhythm& r){
  int len=0;
  if(sscanf(p,"%3d %3d %24lf%n",&r.num,&r.den,&r.meterQN,&len)!=3||
     (p[len]&&p[len]!='\t')||!(r.meterQN>=0&&r.meterQN<1.1e7))return false;
  return (!r.num&&!r.den&&!r.meterQN)||(r.num>=1&&r.num<=64&&r.den>=1&&r.den<=64);
}
static bool parseRhythm(const char* p,Rhythm& r){
  int len=0;
  if(sscanf(p,"%3d %2d %3d %3d %3d %9d %4d%n",&r.n,&r.flags,r.g,r.g+1,r.g+2,&r.a,&r.b,&len)!=7||
     (p[len]&&p[len]!='\t')||r.n< -1||r.n>5||r.flags<0||r.flags>31||r.a<0||r.b<0||r.b>1024)return false;
  for(int g:r.g)if(g&&(g<8||g>255))return false;
  return r.present=true;
}
struct Event {double a,b;char label[20][48];double startQN,endQN;Rhythm rh;};
static int degree(const char* s){
  int delta=0;while(*s==' ')++s;
  if(*s=='#'||*s=='b'){delta=*s=='#'?1:-1;++s;}
  else if(!strncmp(s,"♭",3)||!strncmp(s,"♯",3)){delta=!strncmp(s,"♭",3)?-1:1;s+=3;}
  const int steps[]={0,2,4,5,7,9,11};
  return *s>='1'&&*s<='7'?(steps[*s-'1']+delta+12)%12:-1;
}
struct Label {
  double width=0;
  int n=0;
  const Glyph* g[48];
  double size[48],rise[48];
  void set(const char* s){
    const auto alphabet=faces[harmonyFont];
    bool letters=(*s>='A'&&*s<='G');
    bool chord=letters||(*s>='1'&&*s<='7')||*s=='#'||*s=='b'||!strncmp(s,"♭",3)||!strncmp(s,"♯",3);
    bool root=false,bass=false,extension=false;
    while(*s&&n<48){
      unsigned ch=(unsigned char)*s++;
      int k=ch>=32&&ch<127?ch-32:31;
      if(ch>=128){
        const char* extra[]={"♭","♯","°","ø","Δ","⁷","−"};
        for(int i=0;i<7;i++)if(!strncmp(s-1,extra[i],strlen(extra[i])))k=95+i;
        while((*s&192)==128)s++;
      }
      if(chord){
        if(ch=='/')bass=true;
        if(ch=='b')k=95;
        if(ch=='#')k=96;
        if(root&&!bass&&!extension){
          if((ch>='0'&&ch<='9')||k==100||((k==95||k==96)&&!(letters&&n==1)))extension=true;
        }
        if((letters&&n==0)||(!letters&&ch>='1'&&ch<='7'))root=true;
      }
      if(k==100)k='7'-32;
      bool raised=extension&&!bass;
      size[n]=raised?.72:1;rise[n]=raised?14:0;
      g[n]=&alphabet[k];width+=g[n]->w*size[n];++n;
    }
  }
  int sample(double x,double y,double z)const{
    if(x<0||x>=width||y<0||y>=80)return 0;
    for(int i=0;i<n;i++){
      double w=g[i]->w*size[i];
      if(x<w){
        double sy=(y-60+rise[i])/size[i]+60;
        if(sy<0||sy>=80)return 0;
        return alphaAt(*g[i],x/size[i],sy,z*size[i]);
      }
      x-=w;
    }
    return 0;
  }
};
static const char* loadChart(Event*& out,int& count){
  MediaTrack* chart[4]={};
  const char* ids[]={"1_1","5_1","6_1","4_1"};
  for(int i=0;i<CountTracks(nullptr);i++){
    auto tr=GetTrack(nullptr,i);
    char tag[4096]={};
    if(GetSetMediaTrackInfo_String(tr,"P_EXT:N2NRulerDemo",tag,false)&&!strcmp(tag,"1"))
      return "This project already has a ruler. Remove the test ruler before importing again.";
    if(GetSetMediaTrackInfo_String(tr,"P_EXT:N2N:ID",tag,false)){
      for(int j=0;j<4;j++)if(!strcmp(tag,ids[j])){
        if(chart[j])return "Duplicate N2N text tracks. Cannot identify a unique chart.";
        chart[j]=tr;
      }
    }
  }
  if(!chart[0])return "Generate the N2N Numbers text track first.";
  int total=CountTrackMediaItems(chart[0]);
  if(total<1||total>8192)return "The Numbers chart needs between 1 and 8192 items.";
  // Normalize private copies only. Keep original item indices for diagnostics.
  struct Entry {double start,end; int item;char text[48];};
  struct Buffer {Entry* data=nullptr;~Buffer(){free(data);}} temp;
  static char error[512];
  const char* roles[]={"Numbers","Relative","Absolute","Preferred"};
  constexpr double epsilon=1e-7;
  out=(Event*)calloc(total,sizeof(Event));
  if(!out)return "Chart allocation failed.";
  for(int j=0;j<4;j++){
    if(!chart[j])continue;
    const int n=CountTrackMediaItems(chart[j]);
    if(n<=0)continue;
    if(n>8192)return "A chart track has more than 8192 items.";
    free(temp.data);temp.data=(Entry*)calloc(n,sizeof(Entry));
    Entry* rows=temp.data;
    if(!rows)return "Chart allocation failed.";
    int used=0;
    for(int i=0;i<n;i++){
      auto item=GetTrackMediaItem(chart[j],i);
      if(!item)continue;
      double a=GetMediaItemInfo_Value(item,"D_POSITION");
      double len=GetMediaItemInfo_Value(item,"D_LENGTH");
      auto note=(const char*)GetSetMediaItemInfo(item,"P_NOTES",nullptr);
      if(!note)continue;
      while(*note&&strchr(" \r\t\n",*note))++note;
      size_t size=strlen(note);
      while(size&&strchr(" \r\t\n",note[size-1]))--size;
      if(!size)continue;
      if(!isfinite(a)||(!j&&(!isfinite(len)||len<0||a+len>=86400))||size>=48){
        snprintf(error,sizeof error,"%s item %d (%.46s)\nStart %.9f s, duration %.9f s\n%s",roles[j],i+1,note,a,len,
          size>=48?"Label exceeds 47 bytes.":"Invalid timing or end beyond 24 hours.");
        return error;
      }
      Entry& row=rows[used++];row.item=i+1;row.start=a;row.end=a+len;
      memcpy(row.text,note,size);
    }
    qsort(rows,used,sizeof(Entry),[](const void* x,const void* y)->int{
      auto& l=*(const Entry*)x;auto& r=*(const Entry*)y;
      return l.start<r.start?-1:l.start>r.start?1:l.item-r.item;
    });
    int distinct=0;
    for(int i=0;i<used;i++){
      Entry& current=rows[i];
      if(distinct&&current.start-rows[distinct-1].start<=epsilon){
        Entry& prev=rows[distinct-1];
        if(strcmp(prev.text,current.text)){
          snprintf(error,sizeof error,"%s items %d (%s) and %d (%s) both start at %.9f s. Cannot choose between those labels. No track created.",
                   roles[j],prev.item,prev.text,current.item,current.text,prev.start);
          return error;
        }
        if(current.end>prev.end)prev.end=current.end;
      }else rows[distinct++]=current;
    }
    if(!j){
      for(int i=0;i<distinct;i++){
        const Entry& r=rows[i];
        double end=r.end;
        if(i+1<distinct&&(end<=r.start||end>rows[i+1].start))end=rows[i+1].start;
        if(!(end>r.start)){
          snprintf(error,sizeof error,"Numbers item %d (%s) at %.9f s has no duration or following chord to define its end.",r.item,r.text,r.start);
          return error;
        }
        if(end<=0)continue;
        Event& event=out[count++];
        event.a=r.start;event.b=end;
        strcpy(event.label[0],r.text);
      }
      if(!count)return "No Numbers labels extend past project time zero.";
    }else{
      int cursor=0;
      for(int i=0;i<count;i++){
        double target=out[i].a;
        while(cursor<distinct&&rows[cursor].start<target-.0001)++cursor;
        if(cursor>=distinct||rows[cursor].start>target+.0001)continue;
        while(cursor+1<distinct&&fabs(rows[cursor+1].start-target)<fabs(rows[cursor].start-target))++cursor;
        strcpy(out[i].label[j],rows[cursor++].text);
      }
    }
  }
  if(out[0].a<0)out[0].a=0;
  return nullptr;
}
// On a brand-new track with exactly one FX, preserve every other chunk field.
// WAK field 2 bit 0 is TCP embedding. Refuse unrecognized layouts.
static bool embed(MediaTrack* tr,int fx){
  if(fx!=0||!GetTrackStateChunk||TrackFX_GetCount(tr)!=1||findFx(tr,panelName)!=0)return false;
  char* data=(char*)calloc(262144,1);if(!data)return false;
  bool ok=false;
  if(GetTrackStateChunk(tr,data,262143,false)){
    char* p=strstr(data,"\nWAK ");
    if(p&&!strstr(p+1,"\nWAK ")&&strstr(data,"<FXCHAIN")&&strstr(data,"<JS ")){
      char* field=strchr(p+5,' ');
      char* end=strchr(p+1,'\n');
      if(end&&field&&field<end&&field[1]>='0'&&field[1]<='3'&&
         (field[2]==' '||field[2]=='\r'||field[2]=='\n')){
        field[1]|=1;
        const int pos=int(field+1-data);
        const char want=field[1];
        ok=SetTrackStateChunk(tr,data,false)&&GetTrackStateChunk(tr,data,262143,false)&&
           strlen(data)>(size_t)pos&&data[pos]==want;
      }
    }
  }
  free(data);return ok;
}
