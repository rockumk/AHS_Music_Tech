// Display settings come from numbers2notes_colors.lua or Harmony Colors.
// Preview changes never alter project data or create undo points.
struct Palette {
  unsigned rgb[12];
  int tint[12];
  int style; // colored text, black text, white text
};
static constexpr Palette defaults={
  {0xF96868,0xD33500,0xF88E4C,0xB45A00,0xC6A822,0x49AB3C,
   0x007E88,0x5FA2F9,0x6D65DA,0xAA78FB,0xBF0BD7,0xF963C6},
  {133,145,133,145,133,133,133,133,133,133,133,133},0
};
static Palette palette=defaults;
static ReaProject* paletteOwner=nullptr;
static void selectProject(ReaProject* p){
  if(p!=paletteOwner){
    paletteOwner=p;
    palette=defaults;
    UpdateArrange();
  }
}
static int digits(const char* s,int n,int base){
  int result=0;
  for(int i=0;i<n;i++){
    int c=s[i],v=c>='0'&&c<='9'?c-'0':c>='a'&&c<='f'?c-'a'+10:c>='A'&&c<='F'?c-'A'+10:99;
    if(v>=base)return -1;
    result=result*base+v;
  }
  return result;
}
static int applyColors(ReaProject* p,const char* s){
  if(!p||p!=EnumProjects(-1,nullptr,0)||!s)return -1;
  const size_t n=strlen(s);
  if(n!=74&&n!=110)return -2;
  const int mode=digits(s,2,10);
  if(mode<0||mode>=15)return -2;
  Palette next={};
  next.style=mode/5;
  for(int i=0;i<12;i++){
    const int color=digits(s+2+i*6,6,16);
    const int tint=n==110?digits(s+74+i*3,3,10):100;
    if(color<0||tint<0||tint>500)return -2;
    next.rgb[i]=color;
    next.tint[i]=tint;
  }
  paletteOwner=p;
  palette=next;
  UpdateArrange();
  return 1;
}
static void* colorsVar(void** args,int n){
  return (void*)(intptr_t)(args&&n==2?applyColors((ReaProject*)args[0],(const char*)args[1]):-1);
}
static char colorDef[]="int\0ReaProject*,const char*\0project,command\0Preview Harmony colors for the active project.";
static unsigned background(int root,int lane,unsigned color){
  if(root>=0&&palette.style)return color;
  int amount=(lane?10:24)*(root>=0?palette.tint[root]:100);
  return blend(lane?0xff101419:0xff171c22,color,(amount+50)/100);
}
