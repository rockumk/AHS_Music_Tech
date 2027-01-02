// N2N Core foundation â€” Rock Kennedy / Numbers2Notes.
// Original implementation using Cockos's documented extension SDK.
// Core services audition independently. Chart publication stays with the Lua hub.
#include <algorithm>
#include <array>
#include <cctype>
#include <cmath>
#include <cstdint>
#include <cstdlib>
#include <cstdio>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <map>
#include <set>
#include <sstream>
#include <string>
#include <utility>
#include <vector>

#define REAPERAPI_IMPLEMENT
#define REAPERAPI_MINIMAL
#define REAPERAPI_WANT_GetTrackNumSends
#define REAPERAPI_WANT_GetSetTrackSendInfo
#define REAPERAPI_WANT_GetParentTrack
#define REAPERAPI_WANT_GetProjExtState
#define REAPERAPI_WANT_SetProjExtState
#define REAPERAPI_WANT_Undo_BeginBlock2
#define REAPERAPI_WANT_Undo_EndBlock2
#define REAPERAPI_WANT_CreateTrackSend
#define REAPERAPI_WANT_RemoveTrackSend
#define REAPERAPI_WANT_SetTrackSendInfo_Value
#define REAPERAPI_WANT_AddExtensionsMainMenu
#define REAPERAPI_WANT_AddRemoveReaScript
#define REAPERAPI_WANT_CountTracks
#define REAPERAPI_WANT_DeleteExtState
#define REAPERAPI_WANT_DoActionShortcutDialog
#define REAPERAPI_WANT_EnumProjects
#define REAPERAPI_WANT_GetExtState
#define REAPERAPI_WANT_GetMediaTrackInfo_Value
#define REAPERAPI_WANT_GetProjectStateChangeCount
#define REAPERAPI_WANT_GetPlayStateEx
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
namespace n2n_ruler { int connect(reaper_plugin_info_t*); }
#include <string_view>
#include "project_data.hpp"
#include "bank_bridge.hpp"
#include "foundation.hpp"
#include "reaper_plugin_functions.h"
#ifdef _WIN32
#include <commctrl.h>
#endif

namespace {
namespace fs = std::filesystem;
const char* harmonyStatus="unavailable";
constexpr const char* kVersion = "0.4.0-rc.3";
constexpr const char* kV2 = "N2N_CORE_REGISTRY_V2";
unsigned menuDisplays=0, menuMatches=0, menuErrors=0;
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
bool apiToggle() {
    return guiOpen()?apiClose():apiOpen();
}
bool apiRefreshRegistry();
bool apiRegistryV2();
bool apiRefreshRegistryNow();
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
bool apiDraftContext();
bool apiCommitRender();
bool apiRestoreRender();
bool apiCapturePlayback();
bool apiPlaybackV1();
bool apiReadDraft();
bool apiWriteDraft();
std::string guid(const GUID*);
#include "audition.hpp"
const ApiEntry apis[]={
    {"N2N_NativeBoostV1",audition::native,vararg0<audition::native>,"bool\0\0\0Core services Boost without the Lua hub."},
    {"N2N_RetryTake",audition::retry,vararg0<audition::retry>,"bool\0\0\0Discard active take and restart native recording."},
    {"N2N_CancelTake",audition::cancel,vararg0<audition::cancel>,"bool\0\0\0Stop and discard active take."},
    {"N2N_ClearBoost",audition::release,vararg0<audition::release>,"bool\0\0\0End temporary source audition."},
    {"N2N_PlaybackV1",apiPlaybackV1,vararg0<apiPlaybackV1>,"bool\0\0\0Exchange a validated playback bank while managed transports are stopped."},
    {"N2N_RestoreRenderV1",apiRestoreRender,vararg0<apiRestoreRender>,"bool\0\0\0Restore a matching saved render into an empty stopped session."},
    {"N2N_CommitRenderV1",apiCommitRender,vararg0<apiCommitRender>,"bool\0\0\0Commit a completed render for the current project."},
    {"N2N_CapturePlaybackV1",apiCapturePlayback,vararg0<apiCapturePlayback>,"bool\0\0\0Cache a validated render for the selected project session."},
    {"N2N_DraftContextV1",apiDraftContext,vararg0<apiDraftContext>,"bool\0\0\0Read the selected session and activation without copying chart data."},
    {"N2N_ReadDraftV1",apiReadDraft,vararg0<apiReadDraft>,"bool\0\0\0Read active draft into transient N2N_CORE_DRAFT_V1 response."},
    {"N2N_WriteDraftV1",apiWriteDraft,vararg0<apiWriteDraft>,"bool\0\0\0Submit a version-checked N2N_CORE_DRAFT_V1 request."},
    {"N2N_RegistryV2",apiRegistryV2,vararg0<apiRegistryV2>,"bool\0\0\0Refresh and check active-project V2 inventory. Read N2N_CORE_REGISTRY_V2 snapshot from session ExtState."},
    {"N2N_OpenGUI",apiOpen,vararg0<apiOpen>,"bool\0\0\0Request Numbers2Notes GUI open/focus; start the hub if necessary. Returns request accepted."},
    {"N2N_ToggleGUI",apiToggle,vararg0<apiToggle>,"bool\0\0\0Show or hide Numbers2Notes without stopping background services."},
    {"N2N_RefreshRegistry",apiRefreshRegistry,vararg0<apiRefreshRegistry>,"bool\0\0\0Refresh active-project shared registry on its normal schedule. Snapshot is session-only ExtState."},
    {"N2N_RefreshRegistryNow",apiRefreshRegistryNow,vararg0<apiRefreshRegistryNow>,"bool\0\0\0Refresh active-project shared registry immediately for an explicit operation."},
    {"N2N_OpenTracks",apiOpenTracks,vararg0<apiOpenTracks>,"bool\0\0\0Open Numbers2Notes directly to the Tracks tab."},
    {"N2N_CloseGUI",apiClose,vararg0<apiClose>,"bool\0\0\0Request GUI close without stopping the hub."},
    {"N2N_Start",apiStart,vararg0<apiStart>,"bool\0\0\0Start Numbers2Notes without opening its GUI; no-op if running."},
    {"N2N_Quit",apiQuit,vararg0<apiQuit>,"bool\0\0\0Request complete Numbers2Notes shutdown; no automatic restart."},
    {"N2N_IsRunning",running,vararg0<running>,"bool\0\0\0Return whether a current Numbers2Notes heartbeat exists."},
    {"N2N_IsGUIOpen",guiOpen,vararg0<guiOpen>,"bool\0\0\0Return whether the managed Numbers2Notes GUI is open."}
};
namespace queries {void bindings(bool);}
void registerApis(bool add) {
    queries::bindings(add);
    audition::bindings(add);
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
    n2n::Component component;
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
// These host functions are optional. Never prevent startup on an older host.
using ProjectInLoad = ReaProject* (*)();
using ParamName = bool (*)(MediaTrack*,int,int,char*,int);
ProjectInLoad projectInLoad=nullptr;
ParamName paramName=nullptr;
bool loadHook=false;
n2n::Sessions<ReaProject*> sessions;
ReaProject* registryProject=nullptr;
double lastPublished=0, nextPrune=0;
bool registryDirty=true;
using DirtyFn=void (*)(ReaProject*);
DirtyFn dirtyDraft=nullptr;
using NewOrigin=void (*)(GUID*);
NewOrigin newOrigin=nullptr;
std::map<ReaProject*,n2n::ProjectData> drafts;
constexpr const char* draftSection="N2N_CORE_DRAFT_V1";

bool loadDraft(const char* line,ProjectStateContext*,bool undo,project_config_extension_t*) {
    if(undo || !projectInLoad || !line) return false;
    const std::string_view text(line);
    const std::string_view prefix(n2n::Draft::prefix);
    if(n2n::RenderRecord::matches(text)) {
        auto* p=projectInLoad();
        if(!p)return false;
        drafts[p].render.load(text);
        return true;
    }
    constexpr auto marker=n2n::ProjectData::marker;
    if(text.substr(0,marker.size())==marker) {
        auto* p=projectInLoad();
        if(!p)return false;
        // Preserve unknown versions and malformed/duplicate records verbatim.
        drafts[p].identity.emplace_back(text.substr(marker.size()));
        return true;
    }
    if(text.substr(0,prefix.size())!=prefix) return false;
    auto* p=projectInLoad();
    if(!p) return false;
    drafts[p].lines.emplace_back(text.substr(prefix.size()));
    return true;
}
void saveDraft(ProjectStateContext* ctx,bool undo,project_config_extension_t*) {
    if(undo || !ctx || !projectInLoad) return;
    const auto it=drafts.find(projectInLoad());
    if(it==drafts.end()) return;
    for(const auto& part:it->second.lines)
        ctx->AddLine("%s%s",n2n::Draft::prefix,part.c_str());
    for(const auto& line:it->second.render.saved())ctx->AddLine("%s",line.c_str());
    if(newOrigin)it->second.ensureOrigin([]{
        GUID id{};
        newOrigin(&id);
        return guid(&id);
    });
    for(const auto& part:it->second.identity)
        ctx->AddLine("%s%s",n2n::ProjectData::marker.data(),part.c_str());
}
bool apiDraftContext() {
    if(!loadHook || !projectInLoad || !dirtyDraft || projectInLoad()) return false;
    auto* p=EnumProjects(-1,nullptr,0);
    if(!p) return false;
    if(sessions.select(p)) registryDirty=true;
    const auto stamp=std::to_string(sessions.token)+"/"+std::to_string(sessions.activation);
    if(ext(draftSection,"context")!=stamp) set(draftSection,"context",stamp);
    return true;
}
constexpr const char* playbackSection="N2N_CORE_PLAYBACK_V1";
n2n::BankBridge playbackBanks;
#include "queries.hpp"
bool captureFrame(bool completed) {
    auto input=ext(playbackSection,"request");
    clear(playbackSection,"request");
    if(!apiDraftContext())return false;
    const auto prefix=std::to_string(sessions.token)+"/"+std::to_string(sessions.activation)+"|put|";
    std::string signature;
    if(completed && input.size()>=prefix.size()+17 && input[input.size()-17]=='|') {
        signature=input.substr(input.size()-16);
        if(!n2n::RenderRecord::validSource(signature))return false;
        input.resize(input.size()-17);
    }
    if(input.compare(0,prefix.size(),prefix))return false;
    if(playbackBanks.exchange(sessions.token,sessions.activation,input,false,completed)!="ok")return false;
    auto* p=EnumProjects(-1,nullptr,0);
    if(!p)return false;
    auto& data=drafts[p];
    data.verifiedRender=true;
    data.playbackSource=completed?"new render":"MIDI reconstruction";
    if(completed && data.render.replaceValidated(input.substr(prefix.size()),signature))dirtyDraft(p);
    return true;
}
bool apiCapturePlayback() {return captureFrame(false);}
bool apiCommitRender() {return captureFrame(true);}

// Restore seeds an empty cache only. No transport grants, dirty flags or bus writes.
bool apiRestoreRender() {
    auto input=ext(playbackSection,"request");
    clear(playbackSection,"request");
    if(!apiDraftContext())return false;
    auto* p=EnumProjects(-1,nullptr,0);
    const auto id=sessions.token;
    const auto stamp=std::to_string(id)+"/"+std::to_string(sessions.activation)+"|";
    if(!p || GetPlayStateEx(p)!=0 || input.compare(0,stamp.size(),stamp))return false;
    auto it=drafts.find(p);
    if(input==stamp+"current")return playbackBanks.revision(id)!=0;
    if(it==drafts.end() || playbackBanks.revision(id))return false;
    const bool verify=input.compare(stamp.size(),7,"verify|")==0;
    if(!verify && input.compare(stamp.size(),7,"source|"))return false;
    auto frame=it->second.render.restore(input.substr(stamp.size()+7),verify);
    if(frame.empty() || playbackBanks.exchange(id,sessions.activation,stamp+"put|"+frame,false,true)!="ok")
        return false;
    it->second.playbackSource=verify?"saved render (MIDI verified)":"saved render";
    return true;
}

// Only the selected, cache-backed tab may request a stopped bank exchange.
bool apiPlaybackV1(){
    auto input=ext(playbackSection,"request");
    clear(playbackSection,"request");clear(playbackSection,"response");
    if(!apiDraftContext())return false;
    auto id=sessions.token;
    const auto stamp=std::to_string(id)+"/"+std::to_string(sessions.activation);
    if(input=="status"){
        set(playbackSection,"response",stamp+"|"+std::to_string(playbackBanks.revision(id))+"|"+playbackBanks.ticket());
        return true;
    }
    if(input.compare(0,stamp.size()+1,stamp+"|") || input.find("|put|")!=std::string::npos)return false;
    for(int i=0;;++i){
        auto* p=EnumProjects(i,nullptr,0);
        if(!p)break;
        auto it=sessions.open.find(p);
        if(it!=sessions.open.end() && playbackBanks.revision(it->second) && GetPlayStateEx(p)!=0)return false;
    }
    const auto result=playbackBanks.exchange(id,sessions.activation,input,true);
    if(result.empty())return false;
    set(playbackSection,"response",result);return true;
}
bool playbackCommand(int cmd){
    if(cmd!=1007 && cmd!=40044 && cmd!=40073)return false;
    auto owner=playbackBanks.playbackOwner();
    if(!owner || !fresh(playbackSection,"pulse",1.5) || !projectInLoad || projectInLoad())return false;
    auto* target=EnumProjects(-1,nullptr,0);
    auto dest=sessions.open.find(target);
    if(dest==sessions.open.end() || dest->second==owner || GetPlayStateEx(target)!=0)return false;
    const auto armed=ext(playbackSection,"armed");
    if(!playbackBanks.matchesListener(dest->second,armed))return false;
    for(int i=0;;++i){
        auto* p=EnumProjects(i,nullptr,0);
        if(!p)break;
        auto it=sessions.open.find(p);
        if(it==sessions.open.end() || it->second!=owner)continue;
        const int state=GetPlayStateEx(p);
        if(state!=0 && state!=1)return false;
        set(playbackSection,"intent",armed+"|"+std::to_string(state)+"|"+std::to_string(time_precise()));
        return true;
    }
    return false;
}

bool draftExchange(bool edit) {
    const auto request=edit ? ext(draftSection,"request") : std::string{};
    clear(draftSection,"request");
    clear(draftSection,"response");
    if(!loadHook || !projectInLoad || !dirtyDraft) return false;
    auto* p=EnumProjects(-1,nullptr,0);
    if(!p || projectInLoad()) return false;
    if(sessions.select(p)) registryDirty=true;
    auto& d=drafts[p];
    const auto owner=std::to_string(sessions.token)+"/"+std::to_string(sessions.activation)+"/";
    const auto stamp=owner+std::to_string(d.revision)+"|";
    if(edit) {
        if(request.compare(0,stamp.size(),stamp)) return false;
        const auto before=d.revision;
        if(!d.replace(request.substr(stamp.size()))) return false;
        if(before!=d.revision) dirtyDraft(p);
        set(draftSection,"response",owner+std::to_string(d.revision)+"|");
    } else {
        const auto data=d.join();
        if(!d.lines.empty() && !n2n::Draft::valid(data)) return false;
        set(draftSection,"response",stamp+data);
    }
    return true;
}
bool apiReadDraft() { return draftExchange(false); }
bool apiWriteDraft() { return draftExchange(true); }

void beginProjectLoad(bool undo,project_config_extension_t*) {
    if(undo) { registryDirty=true;return; }
    // Host may reuse the same ReaProject pointer for a new file. Do not call
    // inventory APIs or write ExtState while the host is loading a project.
    auto* owner=projectInLoad ? projectInLoad() : nullptr;
    if(owner) drafts.erase(owner);
    auto prior=sessions.open.find(owner);
    if(!owner)playbackBanks.invalidate(0);
    else if(prior!=sessions.open.end())playbackBanks.invalidate(prior->second);
    sessions.invalidate(owner);
    registryDirty=true;
}
project_config_extension_t projectHook={
    loadDraft,
    saveDraft,
    beginProjectLoad,nullptr
};
int registryChange=-1;
double registryNext=0.0;
std::vector<Track> tracks;
std::map<int,int> arrangerCounts;
constexpr const char* kRegistrySection="N2N_CORE_REGISTRY_V1";
unsigned long long registryGeneration=0;
unsigned registryIdleSkips=0, registryTransportSkips=0, registryForcedScans=0;

void publishRegistry() {
    std::ostringstream snapshot;
    std::ostringstream modern;
    modern<<"V2\t"<<sessions.token<<"\t"<<sessions.activation<<"\t"<<(registryGeneration+1)
          <<"\t"<<registryChange<<"\n";
    snapshot<<"V1\n";
    for(const auto& t:tracks) {
        modern<<"T\t"<<t.number<<"\t"<<t.id<<"\n";
        for(const auto& f:t.fx) if(f.component) {
            modern<<"F\t"<<t.number<<"\t"<<f.index<<"\t"<<f.id<<"\t"<<f.arrangerID
                  <<"\t"<<f.component.key<<"\t"<<f.component.build<<"\t"<<f.component.capabilities<<"\n";
        }
        snapshot<<"T\t"<<t.number<<"\t"<<t.id<<"\n";
        for(const auto& f:t.fx) if(f.kind!=Kind::Other)
            snapshot<<"F\t"<<t.number<<"\t"<<f.index<<"\t"<<f.id<<"\t"
                    <<(f.kind==Kind::Arp?"ARP":"DRUM")<<"\t"<<f.arrangerID<<"\n";
    }
    snapshot<<"END\n";
    modern<<"END\n";
    set(kV2,"snapshot",modern.str());
    set(kV2,"generation",std::to_string(registryGeneration+1));
    lastPublished=time_precise();
    set(kRegistrySection,"snapshot",snapshot.str());
    set(kRegistrySection,"generation",std::to_string(++registryGeneration));
}
int arrangerID(MediaTrack* tr,int fx) {
    if(TrackFX_GetNumParams(tr,fx)<=4) return -1;
    const double value=TrackFX_GetParam(tr,fx,4,nullptr,nullptr);
    if(!std::isfinite(value) || value<-1000000 || value>1000000) return -1;
    return static_cast<int>(std::floor(value+0.5));
}
bool cachedArrangerIDsMatch(ReaProject* project) {
    for(const auto& t:tracks) {
        auto* tr=GetTrack(project,t.number-1);
        if(!tr || guid(GetTrackGUID(tr))!=t.id || TrackFX_GetCount(tr)!=static_cast<int>(t.fx.size())) return false;
        for(const auto& f:t.fx) if(f.component || f.kind!=Kind::Other) {
            if(guid(TrackFX_GetFXGUID(tr,f.index))!=f.id || arrangerID(tr,f.index)!=f.arrangerID) return false;
        }
    }
    return CountTracks(project)==static_cast<int>(tracks.size());
}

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
    if(now>=nextPrune) {
        nextPrune=now+1;
        sessions.prune([](int i){return EnumProjects(i,nullptr,0);});
        playbackBanks.prune([](std::uint64_t token){
            for(const auto& pair:sessions.open)if(pair.second==token)return true;
            return false;
        });
        if(!drafts.empty() && projectInLoad && !projectInLoad()) {
            std::set<ReaProject*> openProjects;
            for(int i=0;;++i) {
                auto* p=EnumProjects(i,nullptr,0);
                if(!p) break;
                openProjects.insert(p);
            }
            for(auto i=drafts.begin();i!=drafts.end();)
                if(!openProjects.count(i->first)) i=drafts.erase(i); else ++i;
        }
    }
    const bool switched=sessions.select(project);
    if(!switched && !registryDirty && !force && project==registryProject && now<registryNext) return;
    const bool invalidated=switched || registryDirty;
    registryDirty=false;
    registryNext=now+1.0;
    if(!project) {
        if(registryProject || invalidated) {
            tracks.clear(); arrangerCounts.clear(); registryProject=nullptr; registryChange=-1;
            publishRegistry();
        }
        return;
    }
    // Refresh immediately on a project switch, but avoid routine inventory scans
    // in the active project during playback/recording. Explicit operations may
    // request an immediate read-only scan to validate a target.
    if(!force && !invalidated && project==registryProject && (GetPlayStateEx(project)&5)!=0) {
        ++registryTransportSkips;return;
    }
    const int change=GetProjectStateChangeCount(project);
    if(!force && !invalidated && project==registryProject && change==registryChange && cachedArrangerIDsMatch(project)) {
        ++registryIdleSkips;return;
    }
    if(force) ++registryForcedScans;
    registryProject=project; registryChange=change;
    const double scanAt=time_precise();
    tracks.clear(); arrangerCounts.clear();
    const int trackCount=CountTracks(project);
    for(int i=0;i<trackCount;++i) {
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
        const int fxCount=TrackFX_GetCount(tr);
        for(int f=0;f<fxCount;++f) {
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
            // Read identity from the plug-in file before considering the display alias.
            char param[256]{};
            if(paramName && (contains(effect.ident,".jsfx") || lower(effect.name).rfind("js:",0)==0)
               && TrackFX_GetNumParams(tr,f)>4 && paramName(tr,f,4,param,sizeof(param)))
                effect.component=n2n::describe(identity,label,param);
            if(!effect.component && effect.kind!=Kind::Other)
                effect.component={effect.kind==Kind::Arp?"arp":"drum","-","slot"};
            if(effect.component || effect.kind!=Kind::Other) {
                if(!internal) entry.visible=true;
                // Same parameter index and ID range as numbers2notes_gmem.lua.
                effect.arrangerID=arrangerID(tr,f);
                ++arrangerCounts[effect.arrangerID];
            } else if(inst<0 && knownInstrument(effect.ident)) {
                ++knownCount;knownIndex=f;
            }
            entry.fx.push_back(std::move(effect));
        }
        if(inst<0 && knownCount==1)
            for(auto& fx:entry.fx) fx.instrument=fx.index==knownIndex;
        tracks.push_back(std::move(entry));
    }
    publishRegistry();
    const double elapsed=(time_precise()-scanAt)*1000.0;
    ++registryScans; registryTotalMs+=elapsed; registryMaxMs=(std::max)(registryMaxMs,elapsed);
}
bool apiRefreshRegistry() {
    refreshRegistry();
    return registryProject && registryProject==EnumProjects(-1,nullptr,0) && registryGeneration>0;
}
bool apiRegistryV2() {
    return apiRefreshRegistry() && sessions.token!=0 && !registryDirty;
}
bool apiRefreshRegistryNow() {
    refreshRegistry(true);
    return registryProject && registryProject==EnumProjects(-1,nullptr,0) && registryGeneration>0;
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
namespace topline_opener {
using Focus=bool (*)(int,int*,int*,int*,int*,int*);
using Floating=HWND (*)(MediaTrack*,int);
using Chain=int (*)(MediaTrack*);
Focus focused=nullptr;
Floating floating=nullptr;
Chain chain=nullptr;
bool opening=false;
std::string handled;

bool matches(MediaTrack* tr,int fx) {
    char text[1024]{};
    if(TrackFX_GetNamedConfigParm(tr,fx,"fx_ident",text,sizeof(text))) {
        auto file=lower(text);
        file.erase(0,file.find_last_of("/\\")+1);
        if(file=="n2n topline open.jsfx") return true;
    }
    if(!TrackFX_GetFXName(tr,fx,text,sizeof(text))) return false;
    const auto name=lower(text);
    return name=="js: n2n topline open" || name=="js: n2n topline open.jsfx";
}

void poll() {
    if(!focused || !floating || !chain || !registryProject ||
       registryProject!=EnumProjects(-1,nullptr,0) || (projectInLoad && projectInLoad())) return;
    int ti=-1,item=-1,take=-1,fx=-1,flags=0;
    if(!focused(1,&ti,&item,&take,&fx,&flags) || flags!=0 || ti<0 || item!=-1 ||
       fx<0 || fx>=0x1000000) {handled.clear();return;}
    auto* project=registryProject;
    auto* tr=GetTrack(project,ti);
    if(!tr || fx>=TrackFX_GetCount(tr)) {handled.clear();return;}
    // A synth editor can remain focused for hours. Check its identity
    // once, without repeatedly querying plug-in strings on the timer.
    const auto* fxID=TrackFX_GetFXGUID(tr,fx);
    if(!fxID) {handled.clear();return;}
    static GUID other{};
    static bool haveOther=false;
    if(haveOther && std::memcmp(&other,fxID,sizeof(other))==0) {handled.clear();return;}
    if(!matches(tr,fx)) {
        other=*fxID;haveOther=true;handled.clear();return;
    }
    const bool window=floating(tr,fx)!=nullptr;
    if(!window && chain(tr)!=fx) {handled.clear();return;}
    const auto id=guid(GetTrackGUID(tr));
    if(id.empty()) return;
    const auto token=std::to_string(sessions.activation)+":"+id+":"+guid(TrackFX_GetFXGUID(tr,fx));
    if(token==handled) return;
    if(trackExt(tr,"P_EXT:N2N:TOPLINE")!="1" && trackExt(tr,"P_EXT:N2N:ID").rfind("41_",0)!=0) {
        char name[1024]{};
        if(!GetTrackName(tr,name,sizeof(name)) || !contains(lower(name),"n2n topline")) return;
    }
    handled=token;
    opening=true;
    TrackFX_Show(tr,fx,window?2:0);
    if(EnumProjects(-1,nullptr,0)==project) openToplineTrack(project,id);
    opening=false;
}
} // namespace topline_opener
namespace action_menu { std::string report(); }
#include "native_boost.hpp"
void diagnostics() {
    const double priorAge=lastPublished>0 ? time_precise()-lastPublished : -1;
    refreshRegistry(true);
    std::ostringstream report;
    report<<"Numbers2Notes Core "<<kVersion<<"\n"<<action_menu::report();
    report<<"Harmony ruler: "<<harmonyStatus<<"\n";
    report<<"Menu display callbacks: "<<menuDisplays<<", lifecycle items: "<<menuMatches
          <<", state update failures: "<<menuErrors<<"\n";
    report<<"Project session: "<<sessions.token<<" activation: "<<sessions.activation
          <<" change: "<<registryChange<<" load notifications: "<<(loadHook?"on":"unavailable")<<"\n";
    report<<"Registry: V1 + V2; slot metadata: "<<(paramName?"available":"legacy only")
          <<"; previous snapshot age: "<<priorAge<<" s (-1 if none)\n";
    report<<"Hub: "<<(managedRunning()?(guiOpen()?"running, GUI open":"running, GUI closed"):
                   running()?"running, unmanaged":"stopped")<<"\n";
    report<<"Lifecycle: "<<lastStatus<<"\n";
    report<<"Matched script: "<<(mainScriptPath.empty()?"not located":mainScriptPath.filename().u8string())<<"\n";
#ifdef _WIN32
    report<<"Native popup state hook: "<<(menuSubclassInstalled?"installed":"unavailable")<<"\n";
#endif
    report<<"Startup timing (relative to extension entry, not REAPER process start):\n";
    if(firstLaunchAt>0.0) report<<"  First hub launch requested: "<<(firstLaunchAt-bootAt)<<" s\n";
    if(firstHeartbeatAt>0.0) report<<"  First heartbeat observed: "<<(firstHeartbeatAt-bootAt)<<" s\n";
    report<<"  Last script launch call: "<<lastLaunchMs<<" ms\n";
    report<<"  Registry scans: "<<registryScans<<", total "<<registryTotalMs<<" ms, max "<<registryMaxMs<<" ms\n";
    report<<"  Registry skipped (unchanged): "<<registryIdleSkips<<", transport: "<<registryTransportSkips<<", forced: "<<registryForcedScans<<"\n";
    report<<"  Shared inventory generation: "<<registryGeneration<<"\n";
    report<<"Active project tracks: "<<tracks.size()<<"\n";
    const auto cleanup=ext("N2N_SLOT_WATCH","status");
    report<<"Slot cleanup: "<<(running() && !cleanup.empty()?cleanup:"no current report")<<"\n";
    report<<"Component slots (identifier, build, services):\n";
    int duplicates=0;
    for(const auto& entry:tracks)
        for(const auto& fx:entry.fx) if(fx.component)
            report<<"  "<<entry.number<<". "<<"FX "<<fx.index+1<<" | "<<fx.component.key<<" "<<fx.component.build<<" "<<fx.component.capabilities<<" | "<<fx.arrangerID<<"\n";
    for(const auto& pair:arrangerCounts) if(pair.second>1) {
        ++duplicates;
        report<<"  CONFLICT: ID "<<pair.first<<" used "<<pair.second<<" times\n";
    }
    report<<"Duplicate IDs: "<<duplicates<<" (repair explicitly in Tracks; no automatic reassignment)\n";
    for(const auto& pair:arrangerCounts) if(pair.first<1 || pair.first>512) report<<"  INVALID ID "<<pair.first<<" ("<<pair.second<<" instances)\n";
    auto info=drafts.find(EnumProjects(-1,nullptr,0));
    report<<"N2N project origin: "<<(info==drafts.end()?"unmarked":info->second.describe())<<"\n";
    report<<"Rendered song state: "<<(info==drafts.end()?"none":info->second.render.describe())<<"\n";
    report<<"Playback source: "<<(info==drafts.end()?"none":info->second.playbackSource)<<"\n";
    report<<"Playback cache: "<<playbackBanks.summary(sessions.token)<<"\nPlayback service: "<<(fresh(playbackSection,"pulse",1.5)?ext(playbackSection,"health"):"inactive")<<"\n";
    report<<"gmem ownership: Hub chart publisher, Core session grants\n";
    report<<audition::summary()<<"\n";
    const std::string text=report.str();
    ShowConsoleMsg(text.c_str()); // User can select and copy the diagnostic report.
}

enum ActionIndex { Open, Mix, Topline, Close, Start, Quit, Restart, Status,
                   BindOpen, BindMix, BindTopline, OpenTracks, BindTracks, ToggleGUI, BindToggle, RefreshActions, CustomizeActions, BackupPatterns, RestorePatterns, BackupSongPatterns, RestoreSongPatterns, RetryTake, CancelTake, ToggleBoost, ClearBoost, ActionCount };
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
    {"N2NCOREBindTracks","Numbers2Notes: Assign shortcut to Open N2N Tracks"},
    {"N2NCOREToggleGUI","Numbers2Notes: Show / Hide Numbers2Notes"},
    {"N2NCOREBindToggle","Numbers2Notes: Assign shortcut to Show / Hide Numbers2Notes"},
    {"N2NCORERefreshActions","Numbers2Notes: Refresh N2N Actions"},
    {"N2NCORECustomizeActions","Numbers2Notes: Customize Actions"},
    {"N2NCOREBackupPatterns","Numbers2Notes: Back Up All Patterns"},
    {"N2NCORERestorePatterns","Numbers2Notes: Restore Pattern Backup"},
    {"N2NCOREBackupSongPatterns","Numbers2Notes: Back Up All Patterns and Chart"},
    {"N2NCORERestoreSongPatterns","Numbers2Notes: Restore All Patterns and Chart"},
    {"N2NCORERetryTake","Numbers2Notes: Retry Take"},
    {"N2NCORECancelTake","Numbers2Notes: Cancel Take"},
    {"N2NCOREToggleBoost","Numbers2Notes: Toggle Boost on selected track"},
    {"N2NCOREClearBoost","Numbers2Notes: Clear Boost"}
};
bool registerActions() {
    for(auto& action:actions) {
        action.id=reg("command_id",const_cast<char*>(action.key));
        if(action.id<=0 || action.id>65535) return false;
        if(&action==&actions[CustomizeActions]) continue; // Reserve the retired identifier only.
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
void append(HMENU menu,const std::string& label,int id=0,HMENU submenu=nullptr,bool separator=false,int at=-1) {
    if(!menu) return;
    if(at<0) at=GetMenuItemCount(menu);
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
    InsertMenuItemW(menu,static_cast<UINT>(at),TRUE,&info);
#else
    InsertMenuItem(menu,at,TRUE,&info);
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
#include "action_menu.hpp"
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
    action_menu::onDisplay(menu);
    for(int i=0;i<GetMenuItemCount(menu);++i) {
        const auto id=GetMenuItemID(menu,i);
        for(int which:{Close,Start,Restart,Quit}) {
            if(static_cast<int>(id)!=actions[which].id) continue;
            ++menuMatches;
            // The SDK allows dynamic state changes only on display. SWELL
            // implements EnableMenuItem via NSMenuItem.setEnabled (MF_GRAYED).
            const bool enabled=actionAvailable(which);
#ifdef _WIN32
            if(EnableMenuItem(menu,i,MF_BYPOSITION|(enabled?MF_ENABLED:MF_GRAYED))==static_cast<UINT>(-1))
                ++menuErrors;
#else
            if(!EnableMenuItem(menu,i,MF_BYPOSITION|(enabled?MF_ENABLED:MF_GRAYED)))
                ++menuErrors;
#endif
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
                             UINT_PTR,DWORD_PTR) {
    const auto result=DefSubclassProc(hwnd,msg,wp,lp);
    if(msg==WM_INITMENUPOPUP && !HIWORD(lp))
        updateLifecycleMenu(reinterpret_cast<HMENU>(wp));
    return result;
}
#endif
void menuHook(const char* name,HMENU menu,int flag) {
    if(flag==1) {
        ++menuDisplays;
        // Match our own command IDs even when the host uses another menu name.
        updateLifecycleMenu(menu);
        return;
    }
    if(!name || std::strcmp(name,kMenuName)!=0) return;
    if(flag==0) {
        auto root=appendSub(menu,"Numbers2Notes");
        appendAction(root,"Open Numbers2Notes",Open);
        appendAction(root,"Show / Hide Numbers2Notes",ToggleGUI);
        appendAction(root,"Open N2N Mix",Mix);
        appendAction(root,"Open N2N Topline",Topline);
        appendAction(root,"Open N2N Tracks",OpenTracks);
        append(root,"",0,nullptr,true);
        appendAction(root,"Back Up All Patterns",BackupPatterns);
        appendAction(root,"Restore Pattern Backup",RestorePatterns);
        appendAction(root,"Back Up All Patterns and Chart",BackupSongPatterns);
        appendAction(root,"Restore All Patterns and Chart",RestoreSongPatterns);
        append(root,"",0,nullptr,true);
        action_menu::populate(root,GetMenuItemCount(root),action_menu::shiftDown());
        auto keys=appendSub(root,"Key Commands");
        appendAction(keys,"Open Numbers2Notes...",BindOpen);
        appendAction(keys,"Show / Hide Numbers2Notes...",BindToggle);
        appendAction(keys,"Open N2N Mix...",BindMix);
        appendAction(keys,"Open N2N Topline...",BindTopline);
        appendAction(keys,"Open N2N Tracks...",BindTracks);
        appendAction(root,"System Status / Diagnostics",Status);
        append(root,std::string("N2N Core Version ")+kVersion);
        appendAction(root,"Close Numbers2Notes GUI",Close);
        appendAction(root,"Start Numbers2Notes (background)",Start);
        appendAction(root,"Restart Numbers2Notes",Restart);
        appendAction(root,"Shut Down Numbers2Notes",Quit);
    }
}
bool commandHook(int id,int) {
    // Release before the standard render dialog and last-settings render.
    if((id==40015 || id==41824) && audition::owner.track) audition::release();
    if(playbackCommand(id))return true;
    if(action_menu::handle(id)) return true;
    if(mainScriptAction>0 && id==mainScriptAction && !launchingMain) {
        if(!apiOpen()) notifyFailure(lastStatus);
        return true;
    }
    for(int i=0;i<ActionCount;++i) if(actions[i].id==id) {
        if(!actionAvailable(i)) return true;
        switch(i) {
        case RetryTake: audition::retry();break;
        case CancelTake: audition::cancel();break;
        case ToggleBoost: audition::toggle();break;
        case ClearBoost: audition::release();break;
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
        case CustomizeActions: break;
        case RefreshActions: action_menu::refresh();break;
        case Status: diagnostics();break;
        case BindOpen: case BindMix: case BindTopline: case BindTracks: case BindToggle: {
            const auto which=i==BindOpen?Open:i==BindMix?Mix:i==BindTopline?Topline:i==BindTracks?OpenTracks:ToggleGUI;
            if(auto* section=SectionFromUniqueID(0))
                DoActionShortcutDialog(mainHwnd,section,actions[which].id,-1);
            break;
        }
        case OpenTracks: if(!apiOpenTracks()) notifyFailure(lastStatus);break;
        case BackupPatterns: case RestorePatterns: case BackupSongPatterns: case RestoreSongPatterns: {
            if(!apiDraftContext()) { notifyFailure("Wait for the project to finish loading."); break; }
            const char* names[]={"backup","restore","backupchart","restorechart"};
            const auto request=std::string("patterns:")+names[i-BackupPatterns]+":"+ext(draftSection,"context");
            bootAttempted=true;
            restartPending=false;
            if(!launchMain(request.c_str())) notifyFailure(lastStatus);
            break;
        }
        case ToggleGUI: if(!apiToggle()) notifyFailure(lastStatus);break;
        default: break;
        }
        return true;
    }
    return false;
}
// Main-thread scheduler. The matched one-shot action owns the instrument
// vocabulary and host calls. No active editor or deferred Lua poll is needed.
namespace drum_sync {
constexpr auto section="N2N_CORE_DRUM_V1";
using Format=bool (*)(MediaTrack*,int,int,char*,int);
using Saved=int (*)(ReaProject*,const char*,const char*,char*,int);
Format format=nullptr;
Saved saved=nullptr;
struct State {
    std::string last,waiting,candidate;
    double stableAt=0;
    bool force=false;
};
std::map<std::uint64_t,std::map<std::string,State>> states;
double next=0, allowApplyAt=0;
constexpr double settleSeconds=.5, cooldownSeconds=1.5;
int action=0;
bool dispatching=false;
using GetPreset=bool (*)(MediaTrack*,int,char*,int);
using SetPreset=bool (*)(MediaTrack*,int,const char*);
using FxFlag=bool (*)(MediaTrack*,int);
GetPreset getPreset=nullptr;
SetPreset setPreset=nullptr;
FxFlag enabled=nullptr,offline=nullptr;

// Only an unambiguous local plug-in and a literal preset name are safe
// here. The existing worker resolves aliases, routing and replacements.
bool applyLocalPreset(ReaProject* project,MediaTrack* tr,int arranger,
                      const std::string& id,const std::string& map) {
    if(!getPreset || !setPreset || !enabled || !offline) return false;
    auto stem=map;
    if(stem.size()>4 && lower(stem.substr(stem.size()-4))==".txt") stem.resize(stem.size()-4);
    const auto sep=stem.find(" - ");
    if(sep==std::string::npos || !sep || sep+3>=stem.size()) return false;
    const auto family=lower(stem.substr(0,sep)), preset=stem.substr(sep+3);
    if(family=="general" || family=="chmaha avl" || family=="dr. nine" ||
       lower(preset)=="default" || lower(preset).rfind(family+" - ",0)==0 ||
       !ext("N2N_DrumMapAssociations",("map:"+lower(stem)).c_str()).empty()) return false;

    int index=-1;
    for(int i=0;i<TrackFX_GetCount(tr);++i) {
        if(i==arranger) continue;
        char name[1024]{};
        if(!TrackFX_GetFXName(tr,i,name,sizeof(name))) continue;
        auto label=lower(name);
        const auto colon=label.find(": ");
        if(colon==std::string::npos) continue;
        const auto type=label.substr(0,colon);
        if(type!="vst3i" && type!="vsti" && type!="vst2i" && type!="clapi" && type!="aui") continue;
        label=label.substr(colon+2);
        label=label.substr(0,label.find(" ("));
        if(label!=family && !(family=="monster drums" && label=="monster drums v3")) continue;
        if(index>=0 || !enabled(tr,i) || offline(tr,i)) return false;
        index=i;
    }
    if(index<0) return false;
    char current[4096]{};
    getPreset(tr,index,current,sizeof(current));
    bool ok=true;
    if(preset!=current) {
        // Avoid forcing a second FX state capture during automatic kit sync.
        // MONSTER Drums v3 crashed in Undo_EndBlock2 after SetPreset returned.
        ok=setPreset(tr,index,preset.c_str());
        if(ok && dirtyDraft) dirtyDraft(project);
    }
    // A failed SetPreset must not trigger a second attempt through Lua.
    if(!ok) {
        const auto key=std::to_string(sessions.token)+":"+id;
        const auto list=ext(section,"notices");
        set(section,("notice:"+key).c_str(),map+"\nNative preset not found: "+stem+". Previous instrument retained.");
        if(list.find(key+"\n")==std::string::npos) set(section,"notices",list+key+"\n");
    }
    SetProjExtState(project,"N2N_DrumKitSync",("map:"+id).c_str(),map.c_str());
    return true;
}
void poll(double now) {
    if(dispatching || !format || !saved || now<next || !registryProject || !sessions.token ||
       (projectInLoad && projectInLoad())) return;
    next=now+.5;
    if(fresh(section,"busy",2.0)) return;
    auto* project=registryProject;
    if(project!=EnumProjects(-1,nullptr,0)) return;
    for(auto i=states.begin();i!=states.end();) {
        bool open=false;
        for(const auto& pair:sessions.open) if(pair.second==i->first) {open=true;break;}
        if(!open) i=states.erase(i); else ++i;
    }
    auto& seen=states[sessions.token];
    const int play=GetPlayStateEx(project);
    for(const auto& row:tracks) for(const auto& f:row.fx) {
        if(f.kind!=Kind::Drum || f.id.empty() || f.arrangerID<1 || f.arrangerID>512) continue;
        const auto count=arrangerCounts.find(f.arrangerID);
        if(count==arrangerCounts.end() || count->second!=1) continue;
        auto* tr=GetTrack(project,row.number-1);
        if(!tr || guid(GetTrackGUID(tr))!=row.id || f.index>=TrackFX_GetCount(tr) ||
           guid(TrackFX_GetFXGUID(tr,f.index))!=f.id || arrangerID(tr,f.index)!=f.arrangerID ||
           TrackFX_GetNumParams(tr,f.index)<=9) continue;
        char text[4096]{};
        if(!format(tr,f.index,9,text,sizeof(text)) || !text[0]) continue;
        std::string map=text;
        map.erase(0,map.find_last_of("/\\")+1);
        if(map.empty()) continue;
        const auto id=f.id;
        auto [it,first]=seen.try_emplace(id);
        auto& state=it->second;
        const auto key="map:"+id;
        char baseline[4096]{};
        if(first) {
            state.last=saved(project,"N2N_DrumKitSync",key.c_str(),baseline,sizeof(baseline))>0?baseline:map;
        }
        const auto force="force:"+std::to_string(sessions.token)+":"+id;
        if(!ext(section,force.c_str()).empty()) {
            state.force=true;
            clear(section,force.c_str());
        }
        if(map!=state.waiting) state.waiting.clear();
        if(!state.force && state.last==map) {state.candidate.clear();continue;}
        if(!state.force && !first && state.waiting.empty() && saved(project,"N2N_DrumKitSync",key.c_str(),baseline,sizeof(baseline))>0 &&
           map==baseline) {state.last=map;state.candidate.clear();continue;}
        if(!state.waiting.empty() && play!=0) continue;
        // Never queue intermediate maps. Validate the current selection again
        // on each tick, including while the last instrument is settling.
        if(state.candidate!=map) {
            state.candidate=map;
            state.stableAt=now+settleSeconds;
        }
        if(now<state.stableAt || now<allowApplyAt) {
            next=now+.1;
            continue;
        }
        dispatching=true;
        const bool handled=applyLocalPreset(project,tr,f.index,id,map);
        dispatching=false;
        if(handled) {
            allowApplyAt=time_precise()+cooldownSeconds;
            state.last=map;state.waiting.clear();state.candidate.clear();state.force=false;
            next=now;
            return; // preset loads may invalidate registry iterators
        }
        if(!action) {
            const auto main=findMain();
            if(main.empty()) return;
            const auto path=main.parent_path()/"numbers2notes_drum_sync.lua";
            if(!isRegular(path)) {lastStatus="Missing drum sync worker";return;}
            action=AddRemoveReaScript(true,0,path.u8string().c_str(),true);
            if(action<=0) {action=0;lastStatus="Cannot register drum sync worker";return;}
        }
        set(section,"track",std::to_string(row.number-1));
        set(section,"fx",std::to_string(f.index));
        set(section,"slot",std::to_string(f.arrangerID));
        set(section,"guid",id);
        set(section,"map",map);
        set(section,"previous",state.force?"":state.last);
        set(section,"session",std::to_string(sessions.token));
        clear(section,"result");
        dispatching=true;
        Main_OnCommand(action,0);
        dispatching=false;
        const auto result=ext(section,"result");
        clear(section,"guid");
        if(result=="stop") state.waiting=map;
        else if(result!="retry") {
            // A synchronous plug-in load may outlast the entire interval.
            // Start the cooldown when it returns, not when it was requested.
            allowApplyAt=time_precise()+cooldownSeconds;
            state.last=map;state.waiting.clear();state.candidate.clear();state.force=false;
            if(result.empty()) lastStatus="Drum sync worker did not respond";
        }
        // The action can invalidate any registry iterator. Poll again on the
        // next host tick to service other instances without blocking this one.
        if(result!="retry") next=now;
        return;
    }
}
} // namespace drum_sync

#include "track_review.hpp"
void timer() {
    audition::watch();
    if(drum_sync::dispatching || track_review::running || topline_opener::opening) return;
    action_menu::poll();
    refreshRegistry();
    audition::service();
    topline_opener::poll();
    drum_sync::poll(time_precise());
    track_review::poll(time_precise());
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
    n2n_ruler::connect(nullptr);
    track_review::reset();
    drum_sync::states.clear(); drum_sync::action=0; drum_sync::next=drum_sync::allowApplyAt=0;
    action_menu::finish();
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
    if(loadHook) reg("-projectconfig",&projectHook);
    loadHook=false;
    drafts.clear();dirtyDraft=nullptr;newOrigin=nullptr;
    playbackBanks={};
    for(auto key:{"request","response","armed","intent","pulse","health"})clear(playbackSection,key);
    clear(draftSection,"context");
    clear(draftSection,"request");clear(draftSection,"response");
    sessions={};registryDirty=true;registryProject=nullptr;
    clear(kV2,"snapshot");clear(kV2,"generation");clear(kV2,"capabilities");
    registerApis(false);
    unregisterActions();
    tracks.clear();
    clear(kRegistrySection,"snapshot");clear(kRegistrySection,"generation");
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
    action_menu::init();
    newOrigin=reinterpret_cast<NewOrigin>(getApi("genGuid"));
    projectInLoad=reinterpret_cast<ProjectInLoad>(getApi("GetCurrentProjectInLoadSave"));
    paramName=reinterpret_cast<ParamName>(getApi("TrackFX_GetParamName"));
    dirtyDraft=reinterpret_cast<DirtyFn>(getApi("MarkProjectDirty"));
    loadHook=reg("projectconfig",&projectHook)!=0;
    registerApis(true);
    std::string features="inventory-v2";
    if(loadHook && projectInLoad) features+=",project-session-v1";
    if(loadHook && projectInLoad && newOrigin) features+=",project-origin-v1";
    if(loadHook && projectInLoad && dirtyDraft) features+=",draft-v1,playback-capture-v1,playback-banks-v1,render-state-v1,render-restore-v1";
    if(paramName) features+=",component-slot-v1";
    topline_opener::handled.clear();
    topline_opener::focused=reinterpret_cast<topline_opener::Focus>(getApi("GetTouchedOrFocusedFX"));
    topline_opener::floating=reinterpret_cast<topline_opener::Floating>(getApi("TrackFX_GetFloatingWindow"));
    topline_opener::chain=reinterpret_cast<topline_opener::Chain>(getApi("TrackFX_GetChainVisible"));
    drum_sync::getPreset=reinterpret_cast<drum_sync::GetPreset>(getApi("TrackFX_GetPreset"));
    drum_sync::setPreset=reinterpret_cast<drum_sync::SetPreset>(getApi("TrackFX_SetPreset"));
    drum_sync::enabled=reinterpret_cast<drum_sync::FxFlag>(getApi("TrackFX_GetEnabled"));
    drum_sync::offline=reinterpret_cast<drum_sync::FxFlag>(getApi("TrackFX_GetOffline"));
    drum_sync::format=reinterpret_cast<drum_sync::Format>(getApi("TrackFX_GetFormattedParamValue"));
    drum_sync::saved=reinterpret_cast<drum_sync::Saved>(getApi("GetProjExtState"));
    if(drum_sync::format && drum_sync::saved) features+=",drum-sync-v1";
    // Older standalone installations own the same source type. Check the
    // standard plug-in path as well as registered APIs, independent of load order.
    std::error_code rulerError;
    const auto legacyRuler=fs::u8path(GetResourcePath())/"UserPlugins"/
#ifdef _WIN32
        "reaper_n2nruler.dll";
#else
        "reaper_n2nruler.dylib";
#endif
    if(fs::exists(legacyRuler,rulerError) || getApi("N2N_HarmonyBuildV1") || getApi("N2N_HarmonyBuildV3"))
        harmonyStatus="standalone detected, built-in disabled";
    else if(rulerError) harmonyStatus="could not check UserPlugins";
    else if(n2n_ruler::connect(info)) {
        harmonyStatus="built-in (Build V3, Colors V2)";
        features+=",harmony-v3,harmony-colors-v2";
    } else harmonyStatus="unavailable (host APIs or source registration)";
    set(kV2,"capabilities",features);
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
