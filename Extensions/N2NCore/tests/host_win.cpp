// Exercise the built DLL and Win32 menus in memory. No REAPER process or user profile.
#include <cstdarg>
#include <vector>
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <map>
#include <filesystem>
#include <fstream>
#include <string>
#include "reaper_plugin.h"
#define CHECK(x) do {if(!(x)){std::fprintf(stderr,"FAIL line %d: %s\n",__LINE__,#x);std::exit(1);}} while(false)

namespace {
using namespace std;
map<string,void*> hooks;
map<string,int> commands;
map<string,string> values;
namespace fs=std::filesystem;
string reply, script;
int selection=0, sessions=0, executed=0, msgCount=0;
int position(HMENU m,const string& name) {
    for(int i=0;i<GetMenuItemCount(m);++i) {
        char buf[256]{};
        GetMenuStringA(m,i,buf,sizeof(buf),MF_BYPOSITION);
        if(name==buf) return i;
    }
    return -1;
}
bool nativeTest=false,rendering=false;
double trimDb=0;
int writes=0,routeCase=0,rev=17;

double *mixPages[512]{},*ecoPages[512]{},**mixView=mixPages,**ecoView=ecoPages;
double mixBlock[65536]{},mixZero[65536]{},ecoData[128][65536]{};
double& mixSlot(int i){return mixPages[i>>16][i&65535];}
double& ecoSlot(int i){return ecoPages[i>>16][i&65535];}
bool limited=false;
double now=100, drumLoadTime=0;
bool switchTake=false; int discards=0,restarts=0;
int playing=0, slot=6, launches=0, drumRuns=0;
int nativeKits=0, undoStarts=0;
int focusedFX=-1, focusFlags=0, focusItem=-1, chainFX=-1, hiddenLauncher=0;
bool floatingFX=false,toplineTrack=false;
string drumPlugin,activeKit;
string drumMap="Drum8 - Original.txt";
const string drums="N2N_CORE_DRUM_V1/";
int tabs[2], track;
int reviewCount=0,routeDepth=0,addedRoutes=0;
GUID reviewIds[10]{};
string reviewRoles[]={"17_0","16_1","31_1","42_1","16_1","31_1","42_1","16_1","16_1","16_1"};
const string review="N2N_CORE_TRACK_REVIEW_V1/";
vector<MediaTrack*> destinations;
map<string,double> routeSettings;
MediaTrack* testTrack(int i){return reinterpret_cast<MediaTrack*>(&reviewIds[i]);}
int trackNumber(MediaTrack* t){return int(reinterpret_cast<GUID*>(t)-reviewIds);}
auto project(int i) {return reinterpret_cast<ReaProject*>(&tabs[i]);}
ReaProject* active=project(0);
ReaProject* saving=nullptr;
int dirtyCount=0;
struct Capture : ProjectStateContext {
    vector<string> lines;
    void AddLine(const char* fmt,...) override {
        char buf[1024];
        va_list args;va_start(args,fmt);
        int n=vsnprintf(buf,sizeof(buf),fmt,args);va_end(args);
        CHECK(n>0 && n<1024);lines.emplace_back(buf);
    }
    int GetLine(char*,int) override {return -1;}
    INT64 GetOutputSize() override {return 0;}
    int GetTempFlag() override {return 0;}
    void SetTempFlag(int) override {}
};
GUID ids[5]={{100},{101},{102},{103},{104}};
const char* names[]={"N2N Arp","N2N Drum Arranger","N2N Step","Unfamiliar"};
string resource,diagnostic;
const string v1="N2N_CORE_REGISTRY_V1/", v2="N2N_CORE_REGISTRY_V2/";
const string control="N2N_CORE_STAGE1/", heart="N2N_EDITOR_WINDOWS/numbers2notes:heartbeat";

int install(const char* key,void* val) {
    string k=key;
    if(limited && k=="projectconfig") return 0;
    if(k=="command_id") {
        int next=4000+static_cast<int>(commands.size());
        return commands[static_cast<char*>(val)]=next;
    }
    if(k[0]=='-') hooks.erase(k.substr(1));
    else hooks[k]=val;
    return 1;
}
void unexpected(){std::fprintf(stderr,"Unexpected host call\n");std::exit(2);}
void* resolve(const char* key) {
    string k=key;
    if(k=="N2N_HarmonyBuildV1"||k=="N2N_HarmonyBuildV3")
        return limited?reinterpret_cast<void*>(&unexpected):nullptr;
    if(limited && (k=="TrackFX_GetFormattedParamValue" || k=="TrackFX_GetParamName" || k=="GetCurrentProjectInLoadSave")) return nullptr;
#define HOST(name,fn) if(k==#name) return reinterpret_cast<void*>(+fn)
    if(k=="eel_gmem_attach" && !nativeTest) return nullptr;
    HOST(eel_gmem_attach,[](const char* name,bool){
        if(string(name)=="N2N_Mix_Analysis_v1") return &mixView;
        CHECK(string(name)=="N2N_Ecosystem_RSKennedy");return &ecoView;
    });
    HOST(GetTrackSendInfo_Value,[](MediaTrack*,int,int,const char*){return -1.;});
    if(k=="TrackFX_SetParam" && !nativeTest) return nullptr;
    HOST(TrackFX_SetParam,[](MediaTrack* t,int fx,int param,double value){
        CHECK(t==testTrack(1) && fx==0 && param==13);
        CHECK(value==1. || value==-9. || value==-15.);
        ++writes;trimDb=value==1.?0:value;return true;
    });
    HOST(AddExtensionsMainMenu,[](){return true;});
    HOST(time_precise,[](){return now;});
    HOST(GetResourcePath,[](){return resource.c_str();});
    HOST(GetCurrentProjectInLoadSave,[](){return saving;});
    HOST(MarkProjectDirty,[](ReaProject* p){CHECK(p==active);++dirtyCount;});
    HOST(EnumProjects,[](int i,char*,int){return i==0x40000000 && rendering ? active : i<0 ? active : i<2 ? project(i) : nullptr;});
    HOST(CountTracks,[](ReaProject* p){return p==project(0)?(nativeTest?4:1):reviewCount;});
    HOST(GetTrack,[](ReaProject* p,int i){return (p==project(1) || (nativeTest && i))?testTrack(i):reinterpret_cast<MediaTrack*>(&track);});
    HOST(GetTrackGUID,[](MediaTrack* t){return nativeTest && t==testTrack(1)?&ids[2]:reviewCount?reinterpret_cast<GUID*>(t):&ids[0];});
    HOST(GetTrackName,[](MediaTrack*,char* buf,int n){snprintf(buf,n,"%s",reviewCount?"N2N Arp Chord 1":"Test");return true;});
    HOST(GetProjectStateChangeCount,[](ReaProject*){return rev;});
    HOST(GetCursorPositionEx,[](ReaProject*){return 12.5;});
    HOST(SetEditCurPos2,[](ReaProject*,double q,bool,bool){CHECK(q==12.5);});
    HOST(Main_OnCommandEx,[](int id,int,ReaProject* p){
        CHECK(p==active);
        if(id==40668){ CHECK(playing&4); ++discards; playing=0; if(switchTake)active=project(1); }
        else { CHECK(id==1013 && !playing); ++restarts; playing=5; }
    });
    HOST(GetPlayStateEx,[](ReaProject*){return playing;});
    HOST(GetMediaTrackInfo_Value,[](MediaTrack* t,const char* key){
        if(string(key)=="I_NCHAN") return 2.;
        if(string(key)=="I_FOLDERDEPTH") return 0.;
        if(string(key)=="IP_TRACKNUMBER" && t==testTrack(1)) return 2.;
        return 1.;});
    HOST(GetSetMediaTrackInfo_String,[](MediaTrack* t,const char* k,char* s,bool write){
        CHECK(!write);*s=0;
        if(toplineTrack && string(k)=="P_EXT:N2N:TOPLINE") strcpy_s(s,8,"1");
        if(reviewCount && string(k)=="P_EXT:N2N:ID") strcpy_s(s,32,reviewRoles[trackNumber(t)].c_str());
        return true;
    });
    HOST(GetParentTrack,[](MediaTrack* t)->MediaTrack*{
        if(routeCase==3 && t==reinterpret_cast<MediaTrack*>(&track)) return testTrack(1);
        if(routeCase==4 && (t==testTrack(1) || t==reinterpret_cast<MediaTrack*>(&track))) return testTrack(2);
        return nullptr;});
    HOST(GetTrackNumSends,[](MediaTrack* t,int cat){
        if(nativeTest && cat==0) {
            if(routeCase==1 || routeCase==2) return int(t==testTrack(2) || t==(routeCase==1?testTrack(1):reinterpret_cast<MediaTrack*>(&track)));
            if(routeCase==5) return int(t==testTrack(2) || t==testTrack(3));
        }
        return t==testTrack(0)?int(destinations.size()):0;});
    HOST(GetSetTrackSendInfo,[](MediaTrack* t,int,int i,const char*,void*)->void*{
        if(nativeTest) {
            if(routeCase==5) return t==testTrack(2)?testTrack(3):testTrack(2);
            return t==testTrack(2)?(routeCase==1?reinterpret_cast<MediaTrack*>(&track):testTrack(1)):testTrack(2);
        }
        return destinations.at(i);});
    HOST(CreateTrackSend,[](MediaTrack* t,MediaTrack* dst){
        CHECK(t==testTrack(0) && routeDepth==1 && playing==0);
        ++addedRoutes;destinations.push_back(dst);return int(destinations.size()-1);
    });
    HOST(SetTrackSendInfo_Value,[](MediaTrack*,int,int,const char* key,double v){routeSettings[key]=v;return true;});
    HOST(Undo_BeginBlock2,[](ReaProject* p){CHECK(active==p);++routeDepth;++undoStarts;});
    HOST(Undo_EndBlock2,[](ReaProject* p,const char*,int){CHECK(active==p);--routeDepth;});
    HOST(SetProjExtState,[](ReaProject*,const char*,const char* key,const char* v){values[key]=v;return 1;});
    HOST(genGuid,[](GUID* g){static unsigned next=9000;g->Data1=++next;});
    HOST(guidToString,[](const GUID* g,char* s){
        if(g->Data1>9000)snprintf(s,64,"{%08lX-0000-4000-8000-000000000000}",g->Data1);
        else snprintf(s,64,"{%lu}",g->Data1);
    });
    HOST(TrackFX_GetEnabled,[](MediaTrack*,int){return true;});
    HOST(TrackFX_GetOffline,[](MediaTrack*,int){return false;});
    HOST(TrackFX_GetPreset,[](MediaTrack*,int i,char* s,int n){
        CHECK(i==3);snprintf(s,n,"%s",activeKit.c_str());return true;
    });
    HOST(TrackFX_SetPreset,[](MediaTrack*,int i,const char* kit){
        CHECK(i==3 && routeDepth==0);++nativeKits;
        if(string(kit)=="Missing") return false;
        activeKit=kit;now+=drumLoadTime;return true;
    });
    HOST(GetTouchedOrFocusedFX,[](int mode,int* tr,int* it,int* tk,int* fx,int* flags){
        CHECK(mode==1);*tr=0;*it=focusItem;*tk=-1;*fx=focusedFX;*flags=focusFlags;return focusedFX>=0;
    });
    HOST(TrackFX_GetFloatingWindow,[](MediaTrack*,int)->HWND{return floatingFX?reinterpret_cast<HWND>(1):nullptr;});
    HOST(TrackFX_GetChainVisible,[](MediaTrack*){return chainFX;});
    HOST(TrackFX_Show,[](MediaTrack*,int fx,int mode){
        CHECK(fx==3 && mode==(floatingFX?2:0));++hiddenLauncher;
    });
    HOST(TrackFX_GetInstrument,[](MediaTrack*){return -1;});
    HOST(TrackFX_GetCount,[](MediaTrack* t){return nativeTest && t==testTrack(1)?2:nativeTest && (t==testTrack(2)||t==testTrack(3))?0:reviewCount?0:4;});
    HOST(TrackFX_GetFXGUID,[](MediaTrack* t,int i){return nativeTest && t==testTrack(1)?&reviewIds[i]:&ids[i+1];});
    HOST(TrackFX_GetNumParams,[](MediaTrack* t,int){return nativeTest && t==testTrack(1)?16:12;});
    HOST(TrackFX_GetFormattedParamValue,[](MediaTrack*,int i,int p,char* buf,int n){
        CHECK(i==1 && p==9);
        snprintf(buf,n,"%s",drumMap.c_str());return true;
    });
    HOST(GetProjExtState,[](ReaProject*,const char*,const char* key,char* out,int size){
        snprintf(out,size,"%s",values[key].c_str());return *out?1:0;
    });
    HOST(TrackFX_GetParam,[](MediaTrack*,int i,int p,double*,double*){CHECK(p==4);return double(i==2?slot:i+1);});
    HOST(TrackFX_GetParamName,[](MediaTrack* t,int i,int p,char* s,int n){
        if(nativeTest && t==testTrack(1)){snprintf(s,n,"%s",p==13?"Boost Trim (dB)":"Drive (dB)");return true;}
        CHECK(p==4);snprintf(s,n,"%s",i==3?"N2N/1/keys/1.2/sections":"Instance ID");return true;
    });
    HOST(TrackFX_GetFXName,[](MediaTrack* t,int i,char* s,int n){if(nativeTest && t==testTrack(1)){snprintf(s,n,"%s",i==0?"JS: N2N Mix Meter":"JS: Other");return true;} if(i==3 && !drumPlugin.empty()) snprintf(s,n,"%s",drumPlugin.c_str());
        else snprintf(s,n,"JS: %s",names[i]);
        return true;});
    HOST(TrackFX_GetNamedConfigParm,[](MediaTrack* t,int i,const char*,char* s,int n){
        if(nativeTest && t==testTrack(1)){snprintf(s,n,"%s",i==0?"Effects/N2N Mix Meter.jsfx":"other.jsfx");return true;}
        snprintf(s,n,"AHS/Effects/%s.jsfx",names[i]);return true;
    });
    HOST(GetExtState,[](const char* s,const char* k){return values[string(s)+"/"+k].c_str();});
    HOST(SetExtState,[](const char* s,const char* k,const char* v,bool persist){
        CHECK(!persist);values[string(s)+"/"+k]=v;
    });
    HOST(DeleteExtState,[](const char* s,const char* k,bool persist){CHECK(!persist);values.erase(string(s)+"/"+k);});
    HOST(ShowConsoleMsg,[](const char* msg){diagnostic=msg;});
    if(limited && k=="PromptForAction") return nullptr;
    HOST(PromptForAction,[](int mode,int,int section){
        CHECK(section==0);
        if(mode) {sessions+=mode;CHECK(sessions==1 || sessions==0);return 0;}
        CHECK(sessions==1);return selection;
    });
    HOST(SectionFromUniqueID,[](int){return reinterpret_cast<KbdSectionInfo*>(&track);});
    HOST(kbd_getTextFromCmd,[](int cmd,KbdSectionInfo*){return cmd==123 || cmd==456?"Track: Sample":"";});
    HOST(ReverseNamedCommandLookup,[](int cmd)->const char*{return cmd==456?"TEST":nullptr;});
    HOST(NamedCommandLookup,[](const char* s){return string(s)=="_TEST"?456:0;});
    HOST(ShowMessageBox,[](const char*,const char*,int){++msgCount;return 0;});
    HOST(GetUserInputs,[](const char*,int,const char*,char* buf,int len){
        if(reply.empty()) return false;
        snprintf(buf,len,"%s",reply.c_str());reply.clear();return true;
    });
    HOST(AddRemoveReaScript,[](bool add,int,const char* path,bool){CHECK(add);script=path;return script.find("numbers2notes_drum_sync.lua")!=string::npos?5556:5555;});
    HOST(Main_OnCommand,[](int i,int){if(i==5555) ++launches;
        else if(i==5556) {
            ++drumRuns;now+=drumLoadTime;
            CHECK(values[drums+"map"]==drumMap && values[drums+"guid"]=="{102}");
            values[drums+"result"]=playing && drumMap.find("Drum8")!=0?"stop":"done";
        } else executed=i;});
    return reinterpret_cast<void*>(&unexpected);
}
bool api(const char* name) {
    auto fn=hooks.at(string("API_N2N_")+name);
    return reinterpret_cast<bool(*)()>(fn)();
}
}

int main(int argc,char** argv) {
    CHECK(argc==3 || argc==4);
    nativeTest=argc==4 && string(argv[3])=="--native";
    mixPages[0]=mixZero;mixPages[12]=mixBlock;
    for(int i=0;i<128;++i) ecoPages[i]=ecoData[i];
    limited=argc==4 && string(argv[3])=="--limited";
    const bool baseline=argc==4 && string(argv[3])=="--baseline";
    auto temp=fs::temp_directory_path()/("n2n-host-"+to_string(GetCurrentProcessId()));
    CHECK(fs::create_directory(temp));
    resource=temp.u8string();
    auto scripts=temp/"Scripts";
    auto legacy=scripts/"N2N Actions";
    auto user=scripts/"Numbers2Notes"/"N2N User Menu Addons";
    auto personal=user/"Top Level";
    auto package=scripts/"AHS_Music_Tech"/"Numbers2Notes"/"N2N Factory Menu Addons";
    auto factory=scripts/"AHS_Music_Tech"/"Scripts"/"N2N Factory Actions";
    fs::create_directories(scripts/"Notes2Numbers");
    fs::copy_file(fs::path(argv[2])/"Scripts"/"Notes2Numbers"/"Numbers2Notes.lua",
                  scripts/"Notes2Numbers"/"Numbers2Notes.lua");
    fs::create_directories(factory);
    fs::copy(fs::path(argv[2])/"Scripts"/"N2N Factory Actions",factory,fs::copy_options::recursive);
    ofstream(factory/"Factory test.lua")<<"-- test";
    fs::create_directories(legacy/"Personal");
    ofstream(legacy/"Personal"/"Local test.lua")<<"-- test";
    // Set only the simulated host thread's virtual keyboard state.
    BYTE keys[256]{};
    CHECK(SetKeyboardState(keys));
    auto lib=LoadLibraryA(argv[1]);CHECK(lib);
    auto entry=reinterpret_cast<int(*)(HINSTANCE,reaper_plugin_info_t*)>(
        GetProcAddress(lib,REAPER_PLUGIN_ENTRYPOINT_NAME));CHECK(entry);
    reaper_plugin_info_t host{};
    host.caller_version=REAPER_PLUGIN_VERSION;host.Register=install;host.GetFunc=resolve;
    CHECK(entry(lib,&host)==1);
    auto fixed=count_if(commands.begin(),commands.end(),[](const auto& p){
        return p.first.find("N2NCOREMenu")!=0;
    });
    CHECK(fixed==(baseline?15:limited?25:28));
    if(!baseline){
        for(const auto* key:{"pcmsrc","API_N2N_HarmonyBuildV1","API_N2N_HarmonyBuildV2",
                "API_N2N_HarmonyBuildV3","API_N2N_HarmonyColorsV1","API_N2N_HarmonyColorsV2"})
            CHECK(hooks.count(key)==(limited?0:1));
    }
    auto timer=reinterpret_cast<void(*)()>(hooks.at("timer"));
    auto menu=reinterpret_cast<void(*)(const char*,HMENU,int)>(hooks.at("hookcustommenu"));
    auto action=reinterpret_cast<bool(*)(int,int)>(hooks.at("hookcommand"));
    if(!baseline){
        for(auto k:{"GetVersion","GetCapabilities","QueryContextV1","ReadRenderPageV1"})
            CHECK(hooks.count(string("API_N2N_")+k) && hooks.count(string("APIvararg_N2N_")+k));
        CHECK(string(reinterpret_cast<const char*(*)()>(hooks.at("API_N2N_GetVersion"))())=="0.4.0-rc.3");
        auto capabilities=reinterpret_cast<const char*(*)()>(hooks.at("API_N2N_GetCapabilities"));
        CHECK((string(capabilities()).find("chart-history-v1")!=string::npos)==!limited);
        CHECK(!api("RetryTake") && !api("CancelTake") && !discards);
        playing=5;
        CHECK(action(commands.at("N2NCORERetryTake"),0));
        CHECK(discards==1 && restarts==1 && playing==5);
        CHECK(api("CancelTake") && playing==0 && discards==2);
        switchTake=true;playing=5;
        for(auto k:{"GetVersion","GetCapabilities","QueryContextV1","ReadRenderPageV1"})
            CHECK(hooks.count(string("API_N2N_")+k) && hooks.count(string("APIvararg_N2N_")+k));
        CHECK(string(reinterpret_cast<const char*(*)()>(hooks.at("API_N2N_GetVersion"))())=="0.4.0-rc.3");
        CHECK(!api("RetryTake") && discards==3 && restarts==1);
        active=project(0);switchTake=false;
        auto pulse=reinterpret_cast<MediaTrack*(*)(MediaTrack*,int)>(hooks.at("API_N2N_BoostPulseV1"));
        auto source=reinterpret_cast<MediaTrack*>(&track);
        if(nativeTest) {
            CHECK(api("NativeBoostV1"));
            auto boost=reinterpret_cast<bool(*)(MediaTrack*)>(hooks.at("API_N2N_BoostTrack"));
            auto current=reinterpret_cast<MediaTrack*(*)()>(hooks.at("API_N2N_GetBoostedTrack"));
            CHECK(boost(source) && current()==source && !launches);
            reviewIds[0].Data1=9801;reviewIds[1].Data1=9802;
            auto frame=[&](){now+=.04;timer();};
            auto strong=reinterpret_cast<bool(*)(bool)>(hooks.at("API_N2N_BoostStrong"));
            playing=1;frame();frame();CHECK(trimDb==-9 && writes==1 && !launches);
            CHECK(strong(true));frame();CHECK(trimDb==-15);
            for(int i=1;i<=5;i++) {
                routeCase=i;++rev;frame();
                CHECK(trimDb==(i<=3?0:-15));
            }
            routeCase=0;++rev;
            playing=0;frame();CHECK(current()==source && trimDb==0);
            playing=1;frame();CHECK(trimDb==-15);
            playing=5;frame();CHECK(!current() && !trimDb);
            playing=1;CHECK(boost(source));frame();CHECK(trimDb==-9);
            rendering=true;frame();CHECK(!current() && !trimDb);rendering=false;
            CHECK(boost(source));frame();CHECK(trimDb==-9);
            CHECK(api("ClearBoost") && !trimDb);
            focusedFX=0;focusItem=-1;focusFlags=0;
            int b=4300032,q=8330001;
            ecoSlot(8330000)=ecoSlot(q)=44;ecoSlot(q+1)=ecoSlot(b+1)=ecoSlot(8000001)=11;
            ecoSlot(q+2)=ecoSlot(b+3)=1;ecoSlot(q+3)=ecoSlot(b+6)=23;
            ecoSlot(q+4)=ecoSlot(b)=ecoSlot(b+5)=24;ecoSlot(q+6)=now;ecoSlot(q+7)=1;
            frame();CHECK(current()==source && trimDb==-9);
            focusedFX=-1;frame();CHECK(!current() && !trimDb && !launches);
            CHECK(ecoSlot(8334108)==now);
            focusedFX=0;ecoSlot(8330000)=ecoSlot(8334100)=45;
            ecoSlot(8334102)=ecoSlot(8334103)=ecoSlot(8334104)=1;
            ecoSlot(8334106)=now;ecoSlot(8334107)=2;
            frame();CHECK(current()==source && trimDb==-9 && !launches);
            ecoSlot(8334100)=0;frame();CHECK(!current() && !trimDb);
            puts("PASS native Boost with no scripts, depth, routing, stop, recording, render, sequencer and focus");
            entry(lib,nullptr);FreeLibrary(lib);fs::remove_all(temp);return 0;
        }
        CHECK(!pulse(source,11) && pulse(source,12)==source);
        CHECK(!pulse(nullptr,12) && !pulse(source,12));
        CHECK(pulse(source,13)==source);
        playing=5; CHECK(!pulse(source,13));playing=0;
        CHECK(!pulse(source,13) && pulse(source,14)==source);
        CHECK(api("ClearBoost") && !pulse(source,14));
    }
    auto popup=CreatePopupMenu();CHECK(popup);
    AppendMenuA(popup,MF_STRING|MF_GRAYED,1234,"Unrelated");
    menu("Main extensions",popup,0);
    auto root=GetSubMenu(popup,1);CHECK(root);
    CHECK(position(root,"N2N Core Version 0.4.0-rc.3")==position(root,"System Status / Diagnostics")+1);
    auto enabled=[&](const string& suffix) {
        auto state=GetMenuState(root,commands.at("N2NCORE"+suffix),MF_BYCOMMAND);
        CHECK(state!=UINT(-1));return !(state&(MF_GRAYED|MF_DISABLED));
    };
    menu("Main extensions",popup,1);
    CHECK(enabled("Start") && !enabled("Quit") && !enabled("CloseGUI"));
    now+=2;timer();CHECK(launches==1 && values[control+"command"]=="start");
    menu("Main extensions",popup,1);CHECK(!enabled("Start"));
    values[heart]=to_string(now);values[control+"protocol"]="1";values[control+"gui"]="0";
    menu("Main extensions",popup,1);CHECK(enabled("Restart") && !enabled("CloseGUI"));
    CHECK(api("OpenTracks") && values[control+"command"]=="tracks");
    if(!baseline && !limited) {
        const char* keys[]={"BackupPatterns","RestorePatterns","BackupSongPatterns","RestoreSongPatterns"};
        const char* modes[]={"backup","restore","backupchart","restorechart"};
        for(int j=0;j<4;j++) {
            CHECK(action(commands.at(string("N2NCORE")+keys[j]),0));
            CHECK(values[control+"command"]==string("patterns:")+modes[j]+":1/1");
        }
    }
    CHECK(api("OpenGUI") && launches==1);
    values[control+"gui"]="1";
    menu("Main extensions",popup,1);
    CHECK(enabled("CloseGUI") && enabled("Quit") && !enabled("Start"));
    CHECK(GetMenuState(popup,1234,MF_BYCOMMAND)&MF_GRAYED);
    CHECK(action(commands.at("N2NCOREStart"),0) && launches==1);
    CHECK(api("ToggleGUI") && values[control+"command"]=="close");
    CHECK(api("Quit") && values[control+"command"]=="quit");
    CHECK(values[v1+"snapshot"]=="V1\nT\t1\t{100}\nF\t1\t0\t{101}\tARP\t1\nF\t1\t1\t{102}\tDRUM\t2\nEND\n");
    puts("PASS: registration, startup, lifecycle, native Windows menu states, V1 bytes");
    if(limited) {
        CHECK(api("RegistryV2"));
        CHECK(values[v2+"capabilities"]=="inventory-v2");
        CHECK(!api("DraftContextV1") && !api("ReadDraftV1") && !api("WriteDraftV1"));
        CHECK(values[v2+"snapshot"].find("{101}")!=string::npos);
        CHECK(values[v2+"snapshot"].find("{103}")==string::npos);
        puts("PASS: missing optional APIs and load hook");
    } else if(hooks.count("API_N2N_RegistryV2")) {
        CHECK(api("RegistryV2"));
        CHECK(values[v2+"snapshot"].find("V2\t1\t1\t1\t17\n")==0);
        if(std::getenv("N2N_TEST_PRINT_REGISTRY"))
            std::printf("%s",values[v2+"snapshot"].c_str());
        CHECK(values[v2+"snapshot"].find("{103}\t6\tstep\t-\tslot\n")!=string::npos);
        CHECK(values[v2+"snapshot"].find("{104}\t4\tkeys\t1.2\tslot,sections\n")!=string::npos);
        now+=2;timer();CHECK(values[v2+"generation"]=="1");
        slot=1;now+=2;timer();CHECK(values[v2+"generation"]=="2");
        values[heart]=to_string(now);
        values["N2N_SLOT_WATCH/status"]="released 1, last ID 29, pending 0";
        CHECK(action(commands.at("N2NCOREStatus"),0));
        CHECK(diagnostic.find("Slot cleanup: released 1, last ID 29, pending 0")!=string::npos);
        CHECK(diagnostic.find("CONFLICT: ID 1")!=string::npos);
        playing=1;slot=7;now+=2;timer();CHECK(values[v2+"generation"]=="3");
        CHECK(api("RefreshRegistryNow") && values[v2+"generation"]=="4");
        active=project(1);timer();CHECK(values[v2+"snapshot"]=="V2\t2\t2\t5\t17\nEND\n");
        active=project(0);timer();CHECK(values[v2+"snapshot"].find("V2\t1\t3\t6\t")==0);
        auto* cfg=static_cast<project_config_extension_t*>(hooks.at("projectconfig"));
        cfg->BeginLoadProjectState(true,cfg);timer();CHECK(values[v2+"snapshot"].find("V2\t1\t3\t")==0);
        const string d="N2N_CORE_DRAFT_V1/", req=d+"request", replyKey=d+"response";
        const string data="D12A76873F370000000001000000310100000046000000000000000000000000";
        CHECK(api("ReadDraftV1"));
        CHECK(api("DraftContextV1") && values[d+"context"]=="1/3");
        auto base=values[replyKey];CHECK(base=="1/3/0|");
        values[req]=base+data;
        CHECK(api("WriteDraftV1") && dirtyCount==1 && !values.count(req));
        values[req]=base+data;
        CHECK(!api("WriteDraftV1"));
        CHECK(api("ReadDraftV1") && values[replyKey]=="1/3/1|"+data);
        values[req]=values[replyKey];
        CHECK(api("WriteDraftV1") && dirtyCount==1);
        const string stale=values[replyKey]+data;
        active=project(1);
        values[req]=stale;CHECK(!api("WriteDraftV1"));
        Capture out;
        saving=active;
        cfg->SaveExtensionConfig(&out,false,cfg);CHECK(out.lines.empty());
        saving=project(0);
        cfg->SaveExtensionConfig(&out,true,cfg);CHECK(out.lines.empty());
        cfg->SaveExtensionConfig(&out,false,cfg);
        CHECK(out.lines.size()==2 && out.lines.front()=="N2N_DRAFT "+data);
        const auto origin=out.lines.back();
        CHECK(origin.find("N2N_PROJECT 1 {")==0);
        Capture copy;
        cfg->SaveExtensionConfig(&copy,false,cfg);
        CHECK(copy.lines==out.lines && dirtyCount==1);
        active=project(0);
        cfg->BeginLoadProjectState(false,cfg);
        CHECK(cfg->ProcessExtensionLine(out.lines.front().c_str(),&out,false,cfg));
        CHECK(cfg->ProcessExtensionLine(origin.c_str(),&out,false,cfg));
        Capture reload;
        cfg->SaveExtensionConfig(&reload,false,cfg);CHECK(reload.lines==copy.lines);
        saving=nullptr;
        CHECK(api("ReadDraftV1") && values[replyKey].substr(values[replyKey].find('|')+1)==data);
        values[req]=stale;CHECK(!api("WriteDraftV1"));
        saving=active;
        cfg->BeginLoadProjectState(false,cfg);
        CHECK(cfg->ProcessExtensionLine("N2N_DRAFT broken",&out,false,cfg));
        saving=nullptr;
        CHECK(!api("ReadDraftV1"));
        saving=active;
        cfg->SaveExtensionConfig(&out,false,cfg);CHECK(out.lines.back()=="N2N_DRAFT broken");
        cfg->BeginLoadProjectState(false,cfg);
        CHECK(cfg->ProcessExtensionLine("N2N_PROJECT 9 unknown",&out,false,cfg));
        CHECK(cfg->ProcessExtensionLine(origin.c_str(),&out,false,cfg));
        Capture future;
        cfg->SaveExtensionConfig(&future,false,cfg);
        CHECK(future.lines.size()==2 && future.lines.front()=="N2N_PROJECT 9 unknown" && future.lines.back()==origin);
        cfg->BeginLoadProjectState(false,cfg);
        CHECK(cfg->ProcessExtensionLine(out.lines.front().c_str(),&out,false,cfg));
        Capture legacy;
        cfg->SaveExtensionConfig(&legacy,false,cfg);
        CHECK(legacy.lines.size()==2 && legacy.lines.back()!=origin && dirtyCount==1);
        puts("PASS: project origin, repeated save, reload, unknown records and legacy adoption");
        cfg->BeginLoadProjectState(false,cfg);saving=nullptr;timer();
        CHECK(api("ReadDraftV1") && values[replyKey].back()=='|');
        puts("PASS: draft Save, background project, conflict, reload, damage, legacy");
        CHECK(values[v2+"snapshot"].find("V2\t5\t7\t")==0);
        if(argc==4 && !baseline && !limited) {
            std::ifstream sample(argv[3]);string longData;
            CHECK(sample>>longData && longData.size()>768);
            const auto fresh=values[replyKey];
            values[req]=fresh+longData.substr(0,longData.size()-2);
            CHECK(!api("WriteDraftV1"));
            values[req]=fresh+longData;CHECK(api("WriteDraftV1"));
            Capture chunks;saving=active;
            cfg->SaveExtensionConfig(&chunks,false,cfg);
            CHECK(chunks.lines.size()>1);
            cfg->BeginLoadProjectState(false,cfg);
            for(const auto& line:chunks.lines)
                CHECK(cfg->ProcessExtensionLine(line.c_str(),&chunks,false,cfg));
            saving=nullptr;
            CHECK(api("ReadDraftV1"));
            CHECK(values[replyKey].substr(values[replyKey].find('|')+1)==longData);
            puts("PASS: long Lua fixture through DLL callbacks");
        }
        if(argc==3) {
            // 57 cells from the Hub: one span, three notes, one scale.
            const string cells="3FF0000000000000404E000000000000401400000000000040140000000000003FF00000000000004008000000000000"
                "3FF000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000"
                "000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000"
                "000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000"
                "000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000"
                "000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000"
                "000000000000000000000000000000000000000000000000000000000000000000000000000000004010000000000000"
                "4014000000000000405040000000000000000000000000003FF000000000000040564000000000004051400000000000"
                "00000000000000003FF00000000000004059000000000000405200000000000000000000000000003FF0000000000000"
                "4059000000000000000000000000000040A56A0000000000";
            const string key="N2N_CORE_PLAYBACK_V1/request";
            CHECK(api("DraftContextV1"));
            auto stamp=values[d+"context"];
            auto submit=[&](const string& payload,const char* method="CommitRenderV1"){
                values[key]=stamp+"|put|"+payload;
                return api(method);
            };
            int initial=dirtyCount;
            CHECK(submit(cells,"CapturePlaybackV1"));
            {
                using Call=void*(*)(void**,int);
                const auto context=reinterpret_cast<Call>(hooks.at("APIvararg_N2N_QueryContextV1"));
                const auto page=reinterpret_cast<Call>(hooks.at("APIvararg_N2N_ReadRenderPageV1"));
                const string ctx=static_cast<const char*>(context(nullptr,0));
                CHECK(ctx.rfind(stamp+"/",0)==0);
                void* args[]={nullptr};
                CHECK(string(static_cast<const char*>(page(args,1)))==cells);
                args[0]=reinterpret_cast<void*>(1);
                CHECK(string(static_cast<const char*>(page(args,1))).empty());
                CHECK(string(static_cast<const char*>(context(nullptr,0)))==ctx);
                CHECK(dirtyCount==initial);
            }
            Capture legacyOnly;saving=active;
            cfg->SaveExtensionConfig(&legacyOnly,false,cfg);saving=nullptr;
            CHECK(legacyOnly.lines.size()==1 && dirtyCount==initial);
            CHECK(submit(cells) && submit(cells) && dirtyCount==initial+1);
            CHECK(!submit(cells.substr(16)) && !values.count(key));
            saving=active;active=project(1);
            Capture saved,undo;
            cfg->SaveExtensionConfig(&undo,true,cfg);CHECK(undo.lines.empty());
            cfg->SaveExtensionConfig(&saved,false,cfg);
            CHECK(saved.lines.size()==4 && saved.lines[0]=="N2N_RENDER 1 57 2 F858F3BB");
            CHECK(saved.lines[1]=="N2N_RENDER_DATA 0 "+cells.substr(0,768));
            CHECK(saved.lines[2]=="N2N_RENDER_DATA 1 "+cells.substr(768));
            active=saving;
            auto reload=[&](const Capture& src){
                saving=active;cfg->BeginLoadProjectState(false,cfg);
                for(const auto& line:src.lines)
                    CHECK(cfg->ProcessExtensionLine(line.c_str(),nullptr,false,cfg));
                saving=nullptr;
                CHECK(!submit(cells)); // stale activation
                CHECK(api("DraftContextV1"));stamp=values[d+"context"];
            };
            const string signature="0123456789ABCDEF";
            auto restore=[&](const string& evidence) {
                values[key]=stamp+"|"+evidence;
                return api("RestoreRenderV1");
            };
            reload(saved);
            auto changed=cells;changed.replace(16,16,string(16,'0'));
            playing=0;
            CHECK(!restore("source|"+signature));
            auto wrong=changed;wrong.replace(32,16,string(16,'0'));
            CHECK(!restore("verify|"+wrong));
            CHECK(restore("verify|"+changed));
            CHECK(!restore("verify|"+changed) && dirtyCount==initial+1);
            CHECK(action(commands.at("N2NCOREStatus"),0));
            CHECK(diagnostic.find("Playback source: saved render (MIDI verified)")!=string::npos);
            CHECK(diagnostic.find("Playback cache: revision ")!=string::npos);
            CHECK(restore("current"));
            values[key]=stamp+"|stage";
            CHECK(api("PlaybackV1"));
            const auto staged=values["N2N_CORE_PLAYBACK_V1/response"];
            CHECK(staged.substr(staged.find('|')+1)==cells); // saved swing 60, not draft 0
            CHECK(submit(cells) && dirtyCount==initial+1);
            CHECK(submit(changed) && dirtyCount==initial+2);
            Capture next;saving=active;cfg->SaveExtensionConfig(&next,false,cfg);
            CHECK(next.lines.size()==4 && next.lines[0]!=saved.lines[0]);
            saved.lines[1].back()='Z';
            reload(saved);
            CHECK(submit(changed) && dirtyCount==initial+2);
            Capture preserved;saving=active;cfg->SaveExtensionConfig(&preserved,false,cfg);
            CHECK(preserved.lines==saved.lines);
            reload(preserved);
            CHECK(!restore("verify|"+changed));
            reload(next);
            CHECK(submit(cells+"|"+signature) && dirtyCount==initial+3);
            Capture signedRecord;saving=active;
            cfg->SaveExtensionConfig(&signedRecord,false,cfg);
            CHECK(signedRecord.lines.size()==5);
            CHECK(signedRecord.lines[3]=="N2N_RENDER_SOURCE 1 "+signature+" F858F3BB");
            const auto prior=stamp;
            reload(signedRecord);
            values[key]=prior+"|source|"+signature;
            CHECK(!api("RestoreRenderV1"));
            CHECK(!restore("source|AAAAAAAAAAAAAAAA") && !restore("verify|"+cells));
            playing=5;CHECK(!restore("source|"+signature));playing=0;
            CHECK(restore("source|"+signature) && dirtyCount==initial+3);
            CHECK(!restore("source|"+signature));
            CHECK(action(commands.at("N2NCOREStatus"),0));
            CHECK(diagnostic.find("Playback source: saved render\n")!=string::npos);
            Capture unchanged;saving=active;cfg->SaveExtensionConfig(&unchanged,false,cfg);
            CHECK(unchanged.lines==signedRecord.lines);
            signedRecord.lines[3].back()='0';
            reload(signedRecord);
            CHECK(!restore("source|"+signature));
            saving=active;
            puts("PASS: native restore, 2C compatibility, source mismatch, recording and stale activation");
            cfg->BeginLoadProjectState(false,cfg);saving=nullptr;
            puts("PASS: render commit, deduplication, background save, reload, corruption and stale session");
        }
        now+=4; // Expire the simulated heartbeat sent for Diagnostics.
        CHECK(!api("IsRunning"));
        puts("PASS: V2, Step, unfamiliar JSFX, duplicate/changed slots, playback, tab switch, undo, reload");
    } else CHECK(baseline);
    if(!baseline) {
        auto m=root;CHECK(position(m,"N2N Actions")==-1);
        auto click=[&](HMENU parent,const char* label) {
            int i=position(parent,label);CHECK(i>=0);
            CHECK(action(GetMenuItemID(parent,i),0));
        };
        auto redraw=[&](){menu("Main extensions",popup,1);};
        CHECK(position(m,"Customize Actions")==-1);
        int prior=position(root,"Open N2N Tracks");
        CHECK(prior>=0);
        ++prior;
        CHECK((GetMenuState(root,prior,MF_BYPOSITION)&MF_SEPARATOR)!=0);
        for(auto label:{"Back Up All Patterns","Restore Pattern Backup","Back Up All Patterns and Chart","Restore All Patterns and Chart"}) {
            CHECK(position(root,label)==prior+1);
            ++prior;
        }
        CHECK(position(root,"Samples")>prior);
        CHECK(position(root,"Factory test")>position(root,"Samples"));
        CHECK(position(root,"Factory test")<position(root,"Personal"));
        auto samples=GetSubMenu(root,position(root,"Samples"));CHECK(samples);
        auto sub=GetSubMenu(samples,position(samples,"Project"));CHECK(sub);
        CHECK(launches==1 && executed==0);
        click(sub,"Selected tracks");
        CHECK(launches==2 && fs::u8path(script)==factory/"Samples"/"Project"/"Selected tracks.lua");
        auto local=[&](){return GetSubMenu(m,position(m,"Personal"));};
        auto refresh=[&](){CHECK(action(commands.at("N2NCORERefreshActions"),0));redraw();};
        auto shift=[&](bool held){keys[VK_SHIFT]=held?0x80:0;CHECK(SetKeyboardState(keys));redraw();};
        auto separators=[&](){
            int count=0;
            bool previous=true;
            for(int i=0;i<GetMenuItemCount(m);++i) {
                bool divider=(GetMenuState(m,i,MF_BYPOSITION)&MF_SEPARATOR)!=0;
                CHECK(!(previous && divider));
                if(divider) ++count;
                previous=divider;
            }
            CHECK(!previous);
            return count;
        };
        CHECK(local() && position(local(),"Local test")>=0 && separators()==4);
        int legacyCmd=GetMenuItemID(local(),position(local(),"Local test"));
        CHECK(position(m,"Refresh Actions")==-1 && position(m,"+ Add Action...")==-1);
        shift(true);
        CHECK(position(m,"+ Add Folder...")>=0 && position(local(),"+ Add Action...")>=0);
        samples=GetSubMenu(m,position(m,"Samples"));
        sub=GetSubMenu(samples,position(samples,"Project"));
        CHECK(position(samples,"+ Add Action...")==-1 && position(sub,"+ Add Folder...")==-1);
        shift(false);
        CHECK(position(m,"+ Add Folder...")==-1 && position(local(),"+ Add Action...")==-1);
        CHECK(action(commands.at("N2NCORECustomizeActions"),0));redraw();
        CHECK(position(m,"+ Add Folder...")==-1);
        shift(true);
        reply="Practice";click(m,"+ Add Folder...");redraw();
        CHECK(fs::is_directory(personal/"Practice"));
        auto practice=GetSubMenu(m,position(m,"Practice"));CHECK(practice);
        CHECK(GetMenuItemCount(practice)==2);
        click(practice,"+ Add Action...");
        if(limited) CHECK(msgCount==1 && sessions==0);
        else {
            timer();CHECK(sessions==1);selection=-1;timer();CHECK(sessions==0);
            for(int cmd:{123,456}) {
                auto name=cmd==123?"Native":"Named";
                selection=cmd;reply=name;executed=0;
                click(practice,"+ Add Action...");timer();redraw();
                CHECK(!sessions && !executed);
                practice=GetSubMenu(m,position(m,"Practice"));CHECK(practice);
                string token;
                ifstream(personal/"Practice"/(string(name)+".n2naction"))>>token;
                CHECK(token==(cmd==123?"123":"_TEST"));
                click(practice,name);CHECK(executed==cmd);
            }
            reply="Native";click(practice,"+ Add Folder...");CHECK(msgCount==1);
            reply="../bad";click(practice,"+ Add Folder...");CHECK(msgCount==2);
            CHECK(!fs::exists(personal/"bad"));
            click(m,"+ Add Action...");CHECK(sessions==1);
        }
        shift(false);
        CHECK(position(m,"+ Add Folder...")==-1);
        if(limited) CHECK(position(m,"Practice")==-1);
        else {
            practice=GetSubMenu(m,position(m,"Practice"));CHECK(practice);
            CHECK(position(practice,"+ Add Action...")==-1);
            click(practice,"Named");CHECK(executed==456);
        }
        fs::create_directories(package/"Divisions"/"01 Tools"/"Nested");
        fs::create_directories(package/"Divisions"/"02 Empty"/"Empty");
        ofstream(package/"Divisions"/"Ignore.lua")<<"-- ignored";
        ofstream(package/"Divisions"/"01 Tools"/"Nested"/"Test.n2naction")<<"123";
        fs::create_directories(user/"Divisions"/"My group");
        ofstream(user/"Divisions"/"My group"/"Example.lua")<<"-- personal";
        ofstream(factory/"Mirror.lua")<<"-- personal updater";
        ofstream(personal/"Mirror.lua")<<"-- personal updater";
        ofstream(personal/"A&B.lua")<<"-- literal";
        ofstream(personal/"Local.lua")<<"-- sample";
        ofstream(personal/"Local.n2naction")<<"123";
        ofstream(personal/".hidden.lua")<<"-- ignored";
        CHECK(position(m,"Local")==-1);
        refresh();
        CHECK(position(m,"Mirror")>position(m,"Nested") && position(m,"Mirror (personal Lua)")==-1);
        CHECK(position(m,"A&&B")>=0);
        CHECK(position(m,"Local")>=0 && position(m,"Local (personal action)")>=0);
        CHECK(position(m,".hidden")==-1 && position(m,"Ignore")==-1 && position(m,"Empty")==-1);
        CHECK(position(m,"01 Tools")==-1 && position(m,"My group")==-1);
        CHECK(position(m,"Nested")>position(m,"Factory test") && position(m,"Nested")<position(m,"Personal"));
        CHECK(position(m,"Example")>position(m,"Personal") && separators()==6);
        CHECK(launches==2);
        CHECK(action(legacyCmd,0) && fs::u8path(script)==legacy/"Personal"/"Local test.lua");
        CHECK(launches==3);
        auto nested=GetSubMenu(m,position(m,"Nested"));
        click(nested,"Test");CHECK(executed==123);
        int stale=GetMenuItemID(m,position(m,"Local"));
        fs::remove(personal/"Local.lua");
        click(m,"Local");CHECK(launches==3);
        refresh();CHECK(!action(stale,0) && launches==3);
        shift(true);
        auto divisions=GetSubMenu(m,position(m,"Edit Divisions"));CHECK(divisions);
        auto group=GetSubMenu(divisions,position(divisions,"My group"));CHECK(group);
        reply="Inside";click(group,"+ Add Folder...");redraw();
        CHECK(fs::is_directory(user/"Divisions"/"My group"/"Inside"));
        CHECK(position(m,"Inside")>=0);
        shift(false);CHECK(position(m,"Inside")==-1);
        fs::rename(user,temp/"user-away");
        fs::rename(legacy,temp/"legacy-away");
        refresh();CHECK(separators()==4);
        fs::rename(package,temp/"package-away");
        fs::rename(factory,temp/"factory-away");
        refresh();CHECK(separators()==2 && position(m,"+ Add Action...")==-1);
        shift(true);CHECK(separators()==3 && position(m,"+ Add Folder...")>=0);
        reply="First";click(m,"+ Add Folder...");redraw();
        CHECK(fs::is_directory(personal/"First") && position(m,"First")>=0);
        shift(false);CHECK(position(m,"First")==-1 && separators()==2);
        ofstream(personal/"Only.lua")<<"-- user";
        ofstream(personal/"Missing.n2naction")<<"_NOT_AVAILABLE";
        ofstream(personal/fs::u8path(u8"Caf\u00e9.lua"))<<"-- unicode";
        refresh();CHECK(position(m,"Only")>=0 && separators()==3);
        CHECK(GetMenuState(popup,1234,MF_BYCOMMAND)&MF_GRAYED);
        int beforeMissing=msgCount;
        click(m,"Missing");CHECK(msgCount==beforeMissing+1);
        bool foundUnicode=false;
        for(int i=0;i<GetMenuItemCount(m);++i) {
            wchar_t buf[64]{};
            GetMenuStringW(m,i,buf,64,MF_BYPOSITION);
            if(wstring(buf)==L"Caf\u00e9") foundUnicode=true;
        }
        CHECK(foundUnicode);
        InsertMenuA(m,position(m,"Only"),MF_BYPOSITION|MF_STRING,1222,"Other extension");
        shift(true);CHECK(position(m,"Other extension")>=0);
        puts("PASS: menu discovery, nested scripts, folder creation, action selection and refresh");
    }
    if(!limited && !baseline) {
        ofstream(scripts/"Notes2Numbers"/"numbers2notes_drum_sync.lua")<<"-- test";
        active=project(0);playing=0;slot=6;now+=2;
        CHECK(api("RefreshRegistryNow"));timer();CHECK(drumRuns==0);
        playing=1;
        auto tick=[&](double elapsed,int runs){now+=elapsed;timer();CHECK(drumRuns==runs);};
        drumMap="Drum8 - Scroll 1.txt";tick(.51,0);
        drumMap="Drum8 - Scroll 2.txt";tick(.33,0);
        drumMap="Drum8 - Live.txt";tick(.29,0);tick(.38,0);
        drumLoadTime=2;tick(.13,1);drumLoadTime=0;
        drumMap="Drum8 - Skipped.txt";tick(.11,1);
        drumMap="Drum8 - Final.txt";tick(.27,1);tick(.55,1);tick(.45,1);
        tick(.13,2); // 1.51 seconds since the slow worker returned
        drumMap="Drum8 - Cancel.txt";tick(.12,2);
        drumMap="Drum8 - Final.txt";tick(.25,2);tick(1.3,2);
        drumMap="Drumtastic - Rock.txt";tick(.51,2);tick(.51,3);
        tick(.51,3);
        drumMap="Drum8 - Final.txt";
        tick(.51,3);playing=0;tick(.51,3);
        playing=1;drumMap="Drumtastic - Blues.txt";
        tick(.51,3);tick(.51,4);
        playing=2;tick(.51,4);
        playing=0;active=project(1);tick(.51,4);
        active=project(0);tick(.51,5);
        tick(.51,5);
        const int priorUndo=undoStarts, priorDirty=dirtyCount;
        drumPlugin="VST3i: MONSTER Drums v3 (AgusHardiman.TV) (32 out)";
        playing=1;
        drumMap="MONSTER Drums - [POP] 10 Teffy's Kit.txt";
        tick(1.1,5);drumLoadTime=2;tick(.51,5);drumLoadTime=0;
        CHECK(nativeKits==1 && activeKit=="[POP] 10 Teffy's Kit" && routeDepth==0);
        CHECK(values["map:{102}"]==drumMap);
        drumMap="MONSTER Drums - Scroll.txt";tick(.12,5);
        drumMap="MONSTER Drums - Final.txt";tick(.24,5);tick(.94,5);
        CHECK(nativeKits==1);tick(.21,5);CHECK(nativeKits==2 && activeKit=="Final");
        for(int i=0;i<100;++i) {
            drumMap="MONSTER Drums - Kit "+to_string(i)+".txt";
            tick(1.1,5);tick(.51,5);
            CHECK(nativeKits==3+i && activeKit=="Kit "+to_string(i) && routeDepth==0);
        }
        drumMap="MONSTER Drums - Missing.txt";tick(1.1,5);tick(.51,5);tick(2,5);
        CHECK(undoStarts==priorUndo && dirtyCount>=priorDirty+102);
        CHECK(nativeKits==103 && activeKit=="Kit 99" && !values[drums+"notices"].empty());
        playing=0;
        values["N2N_DrumMapAssociations/map:monster drums - custom"]="Other";
        drumMap="MONSTER Drums - Custom.txt";tick(.51,5);tick(.51,6);
        CHECK(nativeKits==103);
        drumPlugin.clear();
        puts("PASS: direct kit changes, cooldown, missing preset, custom association");
        values[heart]=to_string(now);values[control+"protocol"]="1";
        names[3]="N2N Topline Open";
        focusedFX=3;floatingFX=true;timer();CHECK(hiddenLauncher==0);
        toplineTrack=true;focusFlags=1;timer();CHECK(hiddenLauncher==0);
        focusFlags=0;focusItem=0;timer();CHECK(hiddenLauncher==0);
        focusItem=-1;focusedFX=1;timer();CHECK(hiddenLauncher==0);
        focusedFX=3;playing=1;timer();timer();
        CHECK(hiddenLauncher==1 && values[control+"topline_request"]=="{100}");
        values.erase(control+"topline_request");
        floatingFX=false;timer();CHECK(!values.count(control+"topline_request"));
        chainFX=3;timer();CHECK(hiddenLauncher==2 && values[control+"topline_request"]=="{100}");
        focusedFX=chainFX=-1;toplineTrack=false;playing=0;names[3]="Unfamiliar";timer();
        puts("PASS: Topline launcher, focus, track identity, chain, floating, repeat guard");
        puts("PASS: drum scheduler, live map, pause, cancellation, project isolation and stop");
    }
    if(!limited && !baseline) {
        for(int i=0;i<10;++i) reviewIds[i].Data1=500+i;
        active=project(1);reviewCount=4;
        destinations={testTrack(1)};
        auto tick=[&](){now+=1.1;CHECK(api("RefreshRegistryNow"));timer();};
        tick();
        auto& offer=values[review+"offer"];
        CHECK(offer.find("|layout")!=string::npos);
        values[review+"answer"]=offer+"|later";tick();
        CHECK(values[review+"offer"].empty());
        reviewCount=7;tick();
        CHECK(values[review+"offer"].find("|midi|")!=string::npos);
        values[review+"answer"]=values[review+"offer"]+"|connect";
        tick();tick();
        CHECK(addedRoutes==1 && destinations.back()==testTrack(4) && routeDepth==0);
        CHECK(routeSettings.at("I_SRCCHAN")==-1 && routeSettings.at("I_MIDIFLAGS")==0);
        destinations.pop_back();tick();CHECK(values[review+"offer"].empty());
        destinations.push_back(testTrack(7));reviewCount=8;tick();
        CHECK(values[review+"offer"].empty());
        reviewCount=9;tick();CHECK(values[review+"offer"].find("|midi|")!=string::npos);
        values[review+"answer"]=values[review+"offer"]+"|never";
        tick();reviewCount=10;tick();
        CHECK(values["DuplicateMidiV1"]=="skip" && addedRoutes==1 && values[review+"offer"].empty());
        puts("PASS legacy offer, duplicate-only MIDI, no drum/step routing, remembered skip");
    }
    DestroyMenu(popup);
    entry(lib,nullptr);
    CHECK(!hooks.count("pcmsrc") && !hooks.count("API_N2N_HarmonyBuildV3") && !hooks.count("API_N2N_HarmonyColorsV2"));
    CHECK(!hooks.count("projectconfig") && !hooks.count("timer") && !hooks.count("API_N2N_RegistryV2"));
    CHECK(!values.count(v1+"snapshot") && !values.count(v2+"snapshot"));
    CHECK(!sessions);
    FreeLibrary(lib);
    fs::remove_all(temp);
    puts("PASS: unload");
}
