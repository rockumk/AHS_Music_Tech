// N2N Core Stage 1 — Rock Kennedy / Numbers2Notes.
// Original implementation using Cockos's documented extension SDK.
// No direct native EEL/gmem access; the existing Lua hub owns those services.
#include <algorithm>
#include <array>
#include <cctype>
#include <cmath>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <map>
#include <sstream>
#include <string>
#include <utility>
#include <vector>

#define REAPERAPI_IMPLEMENT
#define REAPERAPI_MINIMAL
#define REAPERAPI_WANT_AddExtensionsMainMenu
#define REAPERAPI_WANT_AddRemoveReaScript
#define REAPERAPI_WANT_CountTracks
#define REAPERAPI_WANT_DeleteExtState
#define REAPERAPI_WANT_DoActionShortcutDialog
#define REAPERAPI_WANT_EnumProjects
#define REAPERAPI_WANT_GetExtState
#define REAPERAPI_WANT_GetMediaTrackInfo_Value
#define REAPERAPI_WANT_GetProjectStateChangeCount
#define REAPERAPI_WANT_GetResourcePath
#define REAPERAPI_WANT_GetSetMediaTrackInfo_String
#define REAPERAPI_WANT_GetTrack
#define REAPERAPI_WANT_GetTrackGUID
#define REAPERAPI_WANT_GetTrackName
#define REAPERAPI_WANT_guidToString
#define REAPERAPI_WANT_Main_OnCommand
#define REAPERAPI_WANT_SectionFromUniqueID
#define REAPERAPI_WANT_SetExtState
#define REAPERAPI_WANT_ShowConsoleMsg
#define REAPERAPI_WANT_ShowMessageBox
#define REAPERAPI_WANT_time_precise
#define REAPERAPI_WANT_TrackFX_GetCount
#define REAPERAPI_WANT_TrackFX_GetFXGUID
#define REAPERAPI_WANT_TrackFX_GetFXName
#define REAPERAPI_WANT_TrackFX_GetInstrument
#define REAPERAPI_WANT_TrackFX_GetNamedConfigParm
#define REAPERAPI_WANT_TrackFX_GetNumParams
#define REAPERAPI_WANT_TrackFX_GetParam
#define REAPERAPI_WANT_TrackFX_Show
#include "reaper_plugin.h"
#include "reaper_plugin_functions.h"
#ifdef _WIN32
#include <commctrl.h>
#endif

namespace {
namespace fs = std::filesystem;
constexpr const char* kVersion = "0.1.2";
constexpr const char* kControl = "N2N_CORE_STAGE1";
constexpr const char* kWindows = "N2N_EDITOR_WINDOWS";
constexpr const char* kTopline = "N2N_TOPLINE_HUB";
constexpr const char* kHeartbeat = "numbers2notes:heartbeat";
constexpr const char* kFocus = "numbers2notes:focus";
constexpr const char* kMenuName = "Main extensions";

int (*reg)(const char*, void*) = nullptr;
void* (*getApi)(const char*) = nullptr;
HWND mainHwnd{};
bool bootAttempted = false;
bool launchingMain = false;
bool restartPending = false;
bool hooksRegistered = false;
#ifdef _WIN32
bool menuSubclassInstalled = false;
constexpr UINT_PTR kMenuSubclassID = 0x4e324e43;
#endif
double bootAt = 0.0;
double firstLaunchAt = 0.0, firstHeartbeatAt = 0.0, lastLaunchMs = 0.0;
double registryTotalMs = 0.0, registryMaxMs = 0.0;
unsigned registryScans = 0;
double launchUntil = 0.0;
double restartDeadline = 0.0;
int mainScriptAction = 0;
std::string lastStatus = "Waiting for REAPER startup";
fs::path mainScriptPath;

std::string ext(const char* section,const char* key) {
    const char* value=GetExtState(section,key);
    return value ? value : "";
}
void set(const char* section,const char* key,const std::string& value) {
    SetExtState(section,key,value.c_str(),false);
}
void clear(const char* section,const char* key) {
    DeleteExtState(section,key,false);
}
bool fresh(const char* section,const char* key,double seconds=3.0) {
    const auto value=ext(section,key);
    char* end=nullptr;
    const double stamp=std::strtod(value.c_str(),&end);
    return !value.empty() && end && *end=='\0' && std::isfinite(stamp)
        && std::abs(time_precise()-stamp)<seconds;
}
bool running() { return fresh(kWindows,kHeartbeat); }
bool managedRunning() { return running() && ext(kControl,"protocol")=="1"; }
bool guiOpen() { return managedRunning() && ext(kControl,"gui")=="1"; }

bool isRegular(const fs::path& path) {
    std::error_code ec;
    return fs::is_regular_file(path,ec);
}
bool compatibleMain(const fs::path& path) {
    if(!isRegular(path)) return false;
    std::ifstream input(path,std::ios::binary);
    std::array<char,16384> buffer{};
    input.read(buffer.data(),static_cast<std::streamsize>(buffer.size()));
    const std::string text(buffer.data(),static_cast<std::size_t>(input.gcount()));
    return text.find("N2N_CORE_STAGE1")!=std::string::npos &&
        text.find("N2N_CORE_TRACKS_V1")!=std::string::npos;
}

// Prefer the standard ReaPack installation. Do not choose arbitrarily between
// multiple compatible copies found in other folders.
fs::path findMain() {
    if(compatibleMain(mainScriptPath)) return mainScriptPath;
    const auto scripts=fs::u8path(GetResourcePath())/"Scripts";
    const std::array<fs::path,2> preferred{
        scripts/"AHS_Music_Tech"/"Scripts"/"Notes2Numbers"/"Numbers2Notes.lua",
        scripts/"Notes2Numbers"/"Numbers2Notes.lua"
    };
    for(const auto& path:preferred) if(compatibleMain(path)) return path;
    std::error_code ec;
    fs::path found;
    fs::recursive_directory_iterator it(scripts,fs::directory_options::skip_permission_denied,ec),end;
    for(;!ec && it!=end;it.increment(ec)) {
        if(it.depth()>=7) it.disable_recursion_pending();
        if(it->path().filename()=="Numbers2Notes.lua" &&
           it->path().parent_path().filename()=="Notes2Numbers" &&
           compatibleMain(it->path())) {
            if(!found.empty()) {
                lastStatus="Multiple compatible Numbers2Notes scripts found; use the standard package path.";
                return {};
            }
            found=it->path();
        }
    }
    if(found.empty()) lastStatus="Stage 1 Numbers2Notes.lua not found; install the matched test script.";
    return found;
}
bool launchPath(const fs::path& path,int* commandOut=nullptr) {
    if(!isRegular(path)) return false;
    const auto utf8=path.u8string();
    const int id=AddRemoveReaScript(true,0,utf8.c_str(),true);
    if(id<=0) return false;
    if(commandOut) *commandOut=id;
    Main_OnCommand(id,0);
    return true;
}
bool launchMain(const char* mode) {
    if(running()) {
        if(!managedRunning()) {
            lastStatus="An older/unmanaged Numbers2Notes is running. Close it before using Stage 1.";
            return false;
        }
        if(mainScriptAction<=0) {
            mainScriptPath=findMain();
            if(!mainScriptPath.empty()) {
                const auto utf8=mainScriptPath.u8string();
                mainScriptAction=AddRemoveReaScript(true,0,utf8.c_str(),true);
            }
        }
        if(std::strcmp(mode,"start")!=0) set(kControl,"command",mode);
        return true;
    }
    if(time_precise()<launchUntil) {
        if(std::strcmp(mode,"start")!=0) set(kControl,"command",mode);
        return true;
    }
    if(!getApi("ImGui_GetBuiltinPath") || !EnumProjects(-1,nullptr,0)) {
        lastStatus="REAPER or ReaImGui is not ready.";
        return false;
    }
    mainScriptPath=findMain();
    if(mainScriptPath.empty()) return false;
    const auto utf8=mainScriptPath.u8string();
    mainScriptAction=AddRemoveReaScript(true,0,utf8.c_str(),true);
    if(mainScriptAction<=0) {
        lastStatus="Could not register the Numbers2Notes script action.";
        return false;
    }
    set(kControl,"command",mode);
    launchUntil=time_precise()+5.0;
    launchingMain=true;
    const double launchAt=time_precise();
    if(firstLaunchAt==0.0) firstLaunchAt=launchAt;
    Main_OnCommand(mainScriptAction,0);
    lastLaunchMs=(time_precise()-launchAt)*1000.0;
    launchingMain=false;
    lastStatus="Start request sent";
    return true;
}
bool apiStart() {
    bootAttempted=true;
    restartPending=false;
    return launchMain("start");
}
bool apiOpen() {
    bootAttempted=true;
    restartPending=false;
    return launchMain("open");
}
bool apiOpenTracks() {
    bootAttempted=true;
    restartPending=false;
    return launchMain("tracks");
}
bool apiClose() {
    if(running() && !managedRunning()) return false;
    if(managedRunning() || time_precise()<launchUntil) set(kControl,"command","close");
    return true;
}
bool apiQuit() {
    bootAttempted=true;
    restartPending=false;
    if(running() && !managedRunning()) return false;
    if(managedRunning() || time_precise()<launchUntil) set(kControl,"command","quit");
    else clear(kControl,"command");
    lastStatus="Shutdown requested";
    return true;
}

template<bool (*Fn)()> void* vararg0(void**,int count) {
    return reinterpret_cast<void*>(static_cast<INT_PTR>(count==0 && Fn()));
}
struct ApiEntry {
    const char* name;
    bool (*function)();
    void* (*vararg)(void**,int);
    const char* definition;
};
const ApiEntry apis[]={
    {"N2N_OpenGUI",apiOpen,vararg0<apiOpen>,"bool\0\0\0Request Numbers2Notes GUI open/focus; start the hub if necessary. Returns request accepted."},
    {"N2N_OpenTracks",apiOpenTracks,vararg0<apiOpenTracks>,"bool\0\0\0Open Numbers2Notes directly to the Tracks tab."},
    {"N2N_CloseGUI",apiClose,vararg0<apiClose>,"bool\0\0\0Request GUI close without stopping the hub."},
    {"N2N_Start",apiStart,vararg0<apiStart>,"bool\0\0\0Start Numbers2Notes without opening its GUI; no-op if running."},
    {"N2N_Quit",apiQuit,vararg0<apiQuit>,"bool\0\0\0Request complete Numbers2Notes shutdown; no automatic restart."},
    {"N2N_IsRunning",running,vararg0<running>,"bool\0\0\0Return whether a current Numbers2Notes heartbeat exists."},
    {"N2N_IsGUIOpen",guiOpen,vararg0<guiOpen>,"bool\0\0\0Return whether the managed Numbers2Notes GUI is open."}
};
void registerApis(bool add) {
    for(const auto& api:apis) {
        const std::string prefix=add?"":"-";
        reg((prefix+"API_"+api.name).c_str(),reinterpret_cast<void*>(api.function));
        reg((prefix+"APIdef_"+api.name).c_str(),const_cast<char*>(api.definition));
        reg((prefix+"APIvararg_"+api.name).c_str(),reinterpret_cast<void*>(api.vararg));
    }
}

std::string guid(const GUID* value) {
    if(!value) return {};
    char buf[64]{};
    guidToString(value,buf);
    return buf;
}
std::string trackExt(MediaTrack* track,const char* key) {
    char buf[8192]{};
    return GetSetMediaTrackInfo_String(track,key,buf,false)?std::string(buf):std::string{};
}
std::string lower(std::string value) {
    for(char& c:value) c=static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
    return value;
}
bool contains(const std::string& value,const char* needle) {
    return value.find(needle)!=std::string::npos;
}
enum class Kind { Other, Arp, Drum };
struct Fx {
    std::string name, id, ident;
    Kind kind=Kind::Other;
    int index=-1, arrangerID=0;
    bool instrument=false;
};
struct Track {
    int number=0;
    std::string name,id,recipe,role;
    bool topline=false,visible=false;
    std::vector<Fx> fx;
};
ReaProject* registryProject=nullptr;
int registryChange=-1;
double registryNext=0.0;
std::vector<Track> tracks;
std::map<int,int> arrangerCounts;

Kind kindOf(const std::string& ident) {
    if(contains(ident,"n2n drum arranger") || contains(ident,"n2n rhythm")) return Kind::Drum;
    if(contains(ident,"n2n arp")) return Kind::Arp;
    return Kind::Other;
}
// Some JSFX instruments do not advertise an instrument role to REAPER.
// Match only the known instruments selected by the existing N2N builder.
bool knownInstrument(const std::string& ident) {
    if(contains(ident,"js:") || contains(ident,".jsfx")) {
        for(const char* known:{"december synth","poly 24","wtfm synth","yutani mono bass synth",
             "scoring synth","sound blasted","major general midi","pad-synth"})
            if(contains(ident,known)) return true;
    }
    return false;
}
void refreshRegistry(bool force=false) {
    const double now=time_precise();
    auto* project=EnumProjects(-1,nullptr,0);
    if(!force && project==registryProject && now<registryNext) return;
    registryNext=now+0.4;
    if(!project) {
        tracks.clear(); arrangerCounts.clear(); registryProject=nullptr; registryChange=-1;
        return;
    }
    const int change=GetProjectStateChangeCount(project);
    if(!force && project==registryProject && change==registryChange) return;
    registryProject=project; registryChange=change;
    const double scanAt=time_precise();
    tracks.clear(); arrangerCounts.clear();
    for(int i=0;i<CountTracks(project);++i) {
        auto* tr=GetTrack(project,i);
        if(!tr) continue;
        Track entry;
        entry.number=i+1;
        entry.id=guid(GetTrackGUID(tr));
        char name[4096]{};
        if(GetTrackName(tr,name,sizeof(name))) entry.name=name;
        if(entry.name.empty()) entry.name="Track "+std::to_string(i+1);
        entry.recipe=trackExt(tr,"P_EXT:N2N:ID");
        entry.role=trackExt(tr,"P_EXT:N2N_MIX_ROLE");
        const auto nameLower=lower(entry.name);
        const bool internal=nameLower=="__n2n_topline_hidden" ||
            nameLower=="__n2n_melody_engine_hidden" || nameLower=="n2n audition";
        entry.topline=!internal && (trackExt(tr,"P_EXT:N2N:TOPLINE")=="1" ||
            entry.recipe.rfind("41_",0)==0 || contains(nameLower,"n2n topline"));
        entry.visible=!internal && (GetMediaTrackInfo_Value(tr,"B_SHOWINMIXER")>0 ||
            !entry.recipe.empty() || entry.topline);
        const int inst=TrackFX_GetInstrument(tr);
        int knownCount=0, knownIndex=-1;
        for(int f=0;f<TrackFX_GetCount(tr);++f) {
            Fx effect;
            effect.index=f;
            effect.id=guid(TrackFX_GetFXGUID(tr,f));
            char label[4096]{},identity[4096]{};
            TrackFX_GetFXName(tr,f,label,sizeof(label));
            TrackFX_GetNamedConfigParm(tr,f,"fx_ident",identity,sizeof(identity));
            effect.name=label[0]?label:"FX "+std::to_string(f+1);
            effect.ident=lower(effect.name+" "+identity);
            effect.kind=kindOf(effect.ident);
            effect.instrument=f==inst;
            if(effect.kind!=Kind::Other) {
                if(!internal) entry.visible=true;
                // Same parameter index and ID range as numbers2notes_gmem.lua.
                if(TrackFX_GetNumParams(tr,f)>4) {
                    const double value=TrackFX_GetParam(tr,f,4,nullptr,nullptr);
                    if(std::isfinite(value) && value>=0.5 && value<512.5) {
                        effect.arrangerID=static_cast<int>(std::floor(value+0.5));
                        ++arrangerCounts[effect.arrangerID];
                    }
                }
            } else if(inst<0 && knownInstrument(effect.ident)) {
                ++knownCount;knownIndex=f;
            }
            entry.fx.push_back(std::move(effect));
        }
        if(inst<0 && knownCount==1)
            for(auto& fx:entry.fx) fx.instrument=fx.index==knownIndex;
        tracks.push_back(std::move(entry));
    }
    const double elapsed=(time_precise()-scanAt)*1000.0;
    ++registryScans; registryTotalMs+=elapsed; registryMaxMs=(std::max)(registryMaxMs,elapsed);
}
MediaTrack* resolveTrack(ReaProject* project,const std::string& id) {
    if(!project || project!=EnumProjects(-1,nullptr,0) || id.empty()) return nullptr;
    for(int i=0;i<CountTracks(project);++i) {
        auto* track=GetTrack(project,i);
        if(track && guid(GetTrackGUID(track))==id) return track;
    }
    return nullptr;
}
int resolveFX(MediaTrack* track,const std::string& id) {
    if(!track || id.empty()) return -1;
    for(int i=0;i<TrackFX_GetCount(track);++i)
        if(guid(TrackFX_GetFXGUID(track,i))==id) return i;
    return -1;
}

void notifyFailure(const std::string& reason) {
    ShowMessageBox(reason.c_str(),"Numbers2Notes Core",0);
}
fs::path findSibling(const char* filename) {
    if(mainScriptPath.empty()) mainScriptPath=findMain();
    if(!mainScriptPath.empty()) {
        auto path=mainScriptPath.parent_path().parent_path()/filename;
        if(isRegular(path)) return path;
    }
    const auto scripts=fs::u8path(GetResourcePath())/"Scripts";
    std::error_code ec;
    fs::path found;
    fs::recursive_directory_iterator it(scripts,fs::directory_options::skip_permission_denied,ec),end;
    for(;!ec && it!=end;it.increment(ec)) {
        if(it.depth()>=7) it.disable_recursion_pending();
        if(it->path().filename()==filename && isRegular(it->path())) {
            if(!found.empty()) return {};
            found=it->path();
        }
    }
    return found;
}
void openMix() {
    if(fresh(kWindows,"n2nmix:heartbeat")) {
        set(kWindows,"n2nmix:focus","1");return;
    }
    if(!launchPath(findSibling("N2N Mix.lua"))) notifyFailure("Install N2N Mix.lua in the Numbers2Notes package.");
}
void openTopline() {
    if(fresh(kTopline,"heartbeat")) {
        set(kTopline,"focus","1");return;
    }
    if(!launchPath(findSibling("N2N Topline.lua"))) notifyFailure("Install N2N Topline.lua in the Numbers2Notes package.");
}
void openToplineTrack(ReaProject* project,const std::string& id) {
    if(!resolveTrack(project,id)) return;
    if(!apiStart()) {
        notifyFailure(lastStatus);return;
    }
    char filename[8192]{};
    if(EnumProjects(-1,filename,sizeof(filename))!=project) return;
    set(kControl,"topline_project",filename);
    set(kControl,"topline_stamp",std::to_string(time_precise()));
    set(kControl,"topline_request",id);
}
void diagnostics() {
    refreshRegistry(true);
    std::ostringstream report;
    report<<"Numbers2Notes Core "<<kVersion<<" — Stage 1 test\n";
    report<<"Hub: "<<(managedRunning()?(guiOpen()?"running, GUI open":"running, GUI closed"):
                   running()?"running, unmanaged":"stopped")<<"\n";
    report<<"Lifecycle: "<<lastStatus<<"\n";
    report<<"Matched script: "<<(mainScriptPath.empty()?"not located":mainScriptPath.u8string())<<"\n";
#ifdef _WIN32
    report<<"Native popup state hook: "<<(menuSubclassInstalled?"installed":"unavailable")<<"\n";
#endif
    report<<"Startup timing (relative to extension entry, not REAPER process start):\n";
    if(firstLaunchAt>0.0) report<<"  First hub launch requested: "<<(firstLaunchAt-bootAt)<<" s\n";
    if(firstHeartbeatAt>0.0) report<<"  First heartbeat observed: "<<(firstHeartbeatAt-bootAt)<<" s\n";
    report<<"  Last script launch call: "<<lastLaunchMs<<" ms\n";
    report<<"  Registry scans: "<<registryScans<<", total "<<registryTotalMs<<" ms, max "<<registryMaxMs<<" ms\n";
    report<<"Active project tracks: "<<tracks.size()<<"\n";
    report<<"Arp/drum instance IDs:\n";
    int duplicates=0;
    for(const auto& entry:tracks)
        for(const auto& fx:entry.fx) if(fx.kind!=Kind::Other)
            report<<"  "<<entry.number<<". "<<entry.name<<" | "<<fx.name<<" | "<<fx.arrangerID<<"\n";
    for(const auto& pair:arrangerCounts) if(pair.second>1) {
        ++duplicates;
        report<<"  CONFLICT: ID "<<pair.first<<" used "<<pair.second<<" times\n";
    }
    report<<"Duplicate IDs: "<<duplicates<<" (read-only detection; resolution is Stage 2)\n";
    report<<"gmem ownership: Numbers2Notes.lua (unchanged)\n";
    const std::string text=report.str();
    ShowConsoleMsg(text.c_str()); // User can select and copy the diagnostic report.
}

enum ActionIndex { Open, Mix, Topline, Close, Start, Quit, Restart, Status,
                   BindOpen, BindMix, BindTopline, OpenTracks, BindTracks, ActionCount };
struct Action { const char* key; const char* description; gaccel_register_t accel{}; int id=0; bool registered=false; };
Action actions[ActionCount]={
    {"N2NCOREOpenGUI","Numbers2Notes: Open Numbers2Notes"},
    {"N2NCOREOpenMix","Numbers2Notes: Open N2N Mix"},
    {"N2NCOREOpenTopline","Numbers2Notes: Open N2N Topline"},
    {"N2NCORECloseGUI","Numbers2Notes: Close Numbers2Notes GUI"},
    {"N2NCOREStart","Numbers2Notes: Start background services"},
    {"N2NCOREQuit","Numbers2Notes: Shut down Numbers2Notes"},
    {"N2NCORERestart","Numbers2Notes: Restart Numbers2Notes"},
    {"N2NCOREStatus","Numbers2Notes: Copyable system diagnostics"},
    {"N2NCOREBindOpen","Numbers2Notes: Assign shortcut to Open Numbers2Notes"},
    {"N2NCOREBindMix","Numbers2Notes: Assign shortcut to Open N2N Mix"},
    {"N2NCOREBindTopline","Numbers2Notes: Assign shortcut to Open N2N Topline"},
    {"N2NCORETrackList","Numbers2Notes: Open N2N Tracks"},
    {"N2NCOREBindTracks","Numbers2Notes: Assign shortcut to Open N2N Tracks"}
};
bool registerActions() {
    for(auto& action:actions) {
        action.id=reg("command_id",const_cast<char*>(action.key));
        if(action.id<=0 || action.id>65535) return false;
        action.accel.accel.cmd=static_cast<WORD>(action.id);
        action.accel.desc=action.description;
        if(!reg("gaccel",&action.accel)) return false;
        action.registered=true;
    }
    return true;
}
void unregisterActions() {
    for(auto& action:actions) if(action.registered) {
        reg("-gaccel",&action.accel);
        action.registered=false;
    }
}

#ifdef _WIN32
using NativeMenuInfo=MENUITEMINFOW;
using NativeString=std::wstring;
NativeString nativeLabel(const std::string& value) {
    if(value.empty()) return {};
    const int size=MultiByteToWideChar(CP_UTF8,0,value.data(),static_cast<int>(value.size()),nullptr,0);
    if(size<=0) return {};
    std::wstring text(size,L'\0');
    MultiByteToWideChar(CP_UTF8,0,value.data(),static_cast<int>(value.size()),text.data(),size);
    return text;
}
#else
using NativeMenuInfo=MENUITEMINFO;
using NativeString=std::string;
NativeString nativeLabel(const std::string& value) {return value;}
#endif
std::string literalLabel(const std::string& value) {
    std::string escaped;
    for(char c:value) {escaped+=c;if(c=='&') escaped+='&';}
    return escaped;
}
void append(HMENU menu,const std::string& label,int id=0,HMENU submenu=nullptr,bool separator=false) {
    if(!menu) return;
    NativeMenuInfo info{};
    info.cbSize=sizeof(info);
    info.fMask=MIIM_TYPE;
    info.fType=separator?MFT_SEPARATOR:MFT_STRING;
    auto text=nativeLabel(label);
    if(!separator) info.dwTypeData=text.data();
    if(id>0) {info.fMask|=MIIM_ID;info.wID=static_cast<UINT>(id);}
    if(submenu) {info.fMask|=MIIM_SUBMENU;info.hSubMenu=submenu;}
    if(!separator && id<=0 && !submenu) {info.fMask|=MIIM_STATE;info.fState=MFS_DISABLED;}
#ifdef _WIN32
    InsertMenuItemW(menu,static_cast<UINT>(GetMenuItemCount(menu)),TRUE,&info);
#else
    InsertMenuItem(menu,GetMenuItemCount(menu),TRUE,&info);
#endif
}
HMENU appendSub(HMENU menu,const std::string& label) {
    auto submenu=CreatePopupMenu();
    append(menu,label,0,submenu);
    return submenu;
}
void appendAction(HMENU menu,const char* label,ActionIndex which) {
    append(menu,label,actions[which].id);
}
bool actionAvailable(int which) {
    const bool busy=restartPending || (!running() && time_precise()<launchUntil);
    const bool managed=managedRunning();
    switch(which) {
    case Close: return !busy && managed && guiOpen();
    case Start: return !busy && !running();
    case Quit: case Restart: return !busy && managed;
    default: return true;
    }
}
void updateLifecycleMenu(HMENU menu,int depth=0) {
    if(!menu || depth>12) return;
    for(int i=0;i<GetMenuItemCount(menu);++i) {
        const auto id=GetMenuItemID(menu,i);
        for(int which:{Close,Start,Restart,Quit}) {
            if(id!=actions[which].id) continue;
            NativeMenuInfo info{};
            info.cbSize=sizeof(info);
            info.fMask=MIIM_STATE;
#ifdef _WIN32
            if(GetMenuItemInfoW(menu,i,TRUE,&info)) {
#else
            if(GetMenuItemInfo(menu,i,TRUE,&info)) {
#endif
                info.fState &= ~(MFS_DISABLED | MFS_GRAYED);
                if(!actionAvailable(which)) info.fState |= MFS_DISABLED;
#ifdef _WIN32
                SetMenuItemInfoW(menu,i,TRUE,&info);
#else
                SetMenuItemInfo(menu,i,TRUE,&info);
#endif
            }
            break;
        }
        if(auto sub=GetSubMenu(menu,i)) updateLifecycleMenu(sub,depth+1);
    }
}
#ifdef _WIN32
// Some REAPER menu paths do not send the flag=1 custom-menu callback for
// Extensions submenus. The native popup notification is a second chance
// to refresh only our own registered action IDs, never unrelated entries.
LRESULT CALLBACK menuSubclass(HWND hwnd,UINT msg,WPARAM wp,LPARAM lp,
                             UINT_PTR id,DWORD_PTR) {
    const auto result=DefSubclassProc(hwnd,msg,wp,lp);
    if(msg==WM_INITMENUPOPUP && !HIWORD(lp))
        updateLifecycleMenu(reinterpret_cast<HMENU>(wp));
    return result;
}
#endif
void menuHook(const char* name,HMENU menu,int flag) {
    if(flag==1) {
        // Match our own command IDs even when the host uses another menu name.
        updateLifecycleMenu(menu);
        return;
    }
    if(!name || std::strcmp(name,kMenuName)!=0) return;
    if(flag==0) {
        auto root=appendSub(menu,"Numbers2Notes");
        appendAction(root,"Open Numbers2Notes",Open);
        appendAction(root,"Open N2N Mix",Mix);
        appendAction(root,"Open N2N Topline",Topline);
        appendAction(root,"Open N2N Tracks",OpenTracks);
        append(root,"",0,nullptr,true);
        auto keys=appendSub(root,"Key Commands");
        appendAction(keys,"Open Numbers2Notes...",BindOpen);
        appendAction(keys,"Open N2N Mix...",BindMix);
        appendAction(keys,"Open N2N Topline...",BindTopline);
        appendAction(keys,"Open N2N Tracks...",BindTracks);
        append(root,"",0,nullptr,true);
        appendAction(root,"System Status / Diagnostics",Status);
        appendAction(root,"Close Numbers2Notes GUI",Close);
        appendAction(root,"Start Numbers2Notes (background)",Start);
        appendAction(root,"Restart Numbers2Notes",Restart);
        appendAction(root,"Shut Down Numbers2Notes",Quit);
    }
}
bool commandHook(int id,int) {
    if(mainScriptAction>0 && id==mainScriptAction && !launchingMain) {
        if(!apiOpen()) notifyFailure(lastStatus);
        return true;
    }
    for(int i=0;i<ActionCount;++i) if(actions[i].id==id) {
        if(!actionAvailable(i)) return true;
        switch(i) {
        case Open: if(!apiOpen()) notifyFailure(lastStatus);break;
        case Mix: openMix();break;
        case Topline: openTopline();break;
        case Close: if(!apiClose()) notifyFailure("The running script is not managed by N2N Core.");break;
        case Start: if(!apiStart()) notifyFailure(lastStatus);break;
        case Quit: if(!apiQuit()) notifyFailure("The running script is not managed by N2N Core.");break;
        case Restart:
            if(apiQuit()) {
                restartPending=true;
                restartDeadline=time_precise()+8.0;
            } else notifyFailure("Close the unmanaged Numbers2Notes script first.");
            break;
        case Status: diagnostics();break;
        case BindOpen: case BindMix: case BindTopline: case BindTracks: {
            const auto which=i==BindOpen?Open:i==BindMix?Mix:i==BindTopline?Topline:OpenTracks;
            if(auto* section=SectionFromUniqueID(0))
                DoActionShortcutDialog(mainHwnd,section,actions[which].id,-1);
            break;
        }
        case OpenTracks: if(!apiOpenTracks()) notifyFailure(lastStatus);break;
        default: break;
        }
        return true;
    }
    return false;
}
void timer() {
    refreshRegistry();
    const double now=time_precise();
    if(managedRunning()) {
        if(firstHeartbeatAt==0.0) firstHeartbeatAt=now;
        launchUntil=0.0;
        lastStatus="Managed hub responding";
    }
    if(restartPending) {
        // An empty heartbeat means the script's atexit handler completed.
        if(ext(kWindows,kHeartbeat).empty() && now>=launchUntil) {
            restartPending=false;
            if(!launchMain("start")) notifyFailure(lastStatus);
        } else if(now>restartDeadline) {
            restartPending=false;lastStatus="Restart timed out; no duplicate instance started.";
        }
        return;
    }
    if(!bootAttempted && now>=bootAt+1.0) {
        if(EnumProjects(-1,nullptr,0) && getApi("ImGui_GetBuiltinPath")) {
            bootAttempted=true;
            launchMain("start"); // Startup errors stay in diagnostics, not modal dialogs.
        } else if(now>=bootAt+30.0) {
            bootAttempted=true;lastStatus="Automatic startup skipped: ReaImGui/REAPER not ready.";
        }
    }
    if(!running() && launchUntil>0.0 && now>=launchUntil) {
        launchUntil=0.0;lastStatus="No heartbeat after start; check script/dependencies.";
        clear(kControl,"command");
    }
}
void unload() {
    if(!reg) return;
#ifdef _WIN32
    if(menuSubclassInstalled) {
        RemoveWindowSubclass(mainHwnd,menuSubclass,kMenuSubclassID);
        menuSubclassInstalled=false;
    }
#endif
    if(hooksRegistered) {
        reg("-timer",reinterpret_cast<void*>(timer));
        reg("-hookcustommenu",reinterpret_cast<void*>(menuHook));
        reg("-hookcommand",reinterpret_cast<void*>(commandHook));
        hooksRegistered=false;
    }
    registerApis(false);
    unregisterActions();
    tracks.clear();
    reg=nullptr;getApi=nullptr;
}
} // namespace

extern "C" REAPER_PLUGIN_DLL_EXPORT int REAPER_PLUGIN_ENTRYPOINT(
    REAPER_PLUGIN_HINSTANCE, reaper_plugin_info_t* info) {
    if(!info) {unload();return 0;}
    if(info->caller_version!=REAPER_PLUGIN_VERSION || !info->GetFunc || !info->Register) return 0;
    if(REAPERAPI_LoadAPI(info->GetFunc)!=0) return 0;
    reg=info->Register;
    getApi=info->GetFunc;
    mainHwnd=info->hwnd_main;
    bootAt=time_precise();
    if(!registerActions()) {unregisterActions();reg=nullptr;return 0;}
    registerApis(true);
    reg("hookcommand",reinterpret_cast<void*>(commandHook));
    reg("hookcustommenu",reinterpret_cast<void*>(menuHook));
    reg("timer",reinterpret_cast<void*>(timer));
    hooksRegistered=true;
    AddExtensionsMainMenu();
#ifdef _WIN32
    menuSubclassInstalled=SetWindowSubclass(mainHwnd,menuSubclass,kMenuSubclassID,0)!=FALSE;
#endif
    return 1;
}
