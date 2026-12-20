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
bool limited=false;
double now=100;
int playing=0, slot=6, launches=0;
int tabs[2], track;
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
    if(limited && (k=="TrackFX_GetParamName" || k=="GetCurrentProjectInLoadSave")) return nullptr;
#define HOST(name,fn) if(k==#name) return reinterpret_cast<void*>(+fn)
    HOST(AddExtensionsMainMenu,[](){return true;});
    HOST(time_precise,[](){return now;});
    HOST(GetResourcePath,[](){return resource.c_str();});
    HOST(GetCurrentProjectInLoadSave,[](){return saving;});
    HOST(MarkProjectDirty,[](ReaProject* p){CHECK(p==active);++dirtyCount;});
    HOST(EnumProjects,[](int i,char*,int){return i<0 ? active : i<2 ? project(i) : nullptr;});
    HOST(CountTracks,[](ReaProject* p){return p==project(0)?1:0;});
    HOST(GetTrack,[](ReaProject*,int){return reinterpret_cast<MediaTrack*>(&track);});
    HOST(GetTrackGUID,[](MediaTrack*){return &ids[0];});
    HOST(GetTrackName,[](MediaTrack*,char* buf,int n){snprintf(buf,n,"Test");return true;});
    HOST(GetProjectStateChangeCount,[](ReaProject*){return 17;});
    HOST(GetPlayStateEx,[](ReaProject*){return playing;});
    HOST(GetMediaTrackInfo_Value,[](MediaTrack*,const char*){return 1.;});
    HOST(GetSetMediaTrackInfo_String,[](MediaTrack*,const char*,char* s,bool write){CHECK(!write);*s=0;return true;});
    HOST(genGuid,[](GUID* g){static unsigned next=9000;g->Data1=++next;});
    HOST(guidToString,[](const GUID* g,char* s){
        if(g->Data1>9000)snprintf(s,64,"{%08lX-0000-4000-8000-000000000000}",g->Data1);
        else snprintf(s,64,"{%lu}",g->Data1);
    });
    HOST(TrackFX_GetInstrument,[](MediaTrack*){return -1;});
    HOST(TrackFX_GetCount,[](MediaTrack*){return 4;});
    HOST(TrackFX_GetFXGUID,[](MediaTrack*,int i){return &ids[i+1];});
    HOST(TrackFX_GetNumParams,[](MediaTrack*,int){return 8;});
    HOST(TrackFX_GetParam,[](MediaTrack*,int i,int p,double*,double*){CHECK(p==4);return double(i==2?slot:i+1);});
    HOST(TrackFX_GetParamName,[](MediaTrack*,int i,int p,char* s,int n){
        CHECK(p==4);snprintf(s,n,"%s",i==3?"N2N/1/keys/1.2/sections":"Instance ID");return true;
    });
    HOST(TrackFX_GetFXName,[](MediaTrack*,int i,char* s,int n){snprintf(s,n,"JS: %s",names[i]);return true;});
    HOST(TrackFX_GetNamedConfigParm,[](MediaTrack*,int i,const char*,char* s,int n){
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
    HOST(AddRemoveReaScript,[](bool add,int,const char* path,bool){CHECK(add);script=path;return 5555;});
    HOST(Main_OnCommand,[](int i,int){if(i==5555) ++launches;else executed=i;});
    return reinterpret_cast<void*>(&unexpected);
}
bool api(const char* name) {
    auto fn=hooks.at(string("API_N2N_")+name);
    return reinterpret_cast<bool(*)()>(fn)();
}
}

int main(int argc,char** argv) {
    CHECK(argc==3 || argc==4);
    limited=argc==4 && string(argv[3])=="--limited";
    const bool baseline=argc==4 && string(argv[3])=="--baseline";
    auto temp=fs::temp_directory_path()/("n2n-host-"+to_string(GetCurrentProcessId()));
    CHECK(fs::create_directory(temp));
    resource=temp.u8string();
    auto scripts=temp/"Scripts";
    auto personal=scripts/"N2N Actions";
    auto factory=scripts/"AHS_Music_Tech"/"Scripts"/"N2N Factory Actions";
    fs::create_directories(scripts/"Notes2Numbers");
    fs::copy_file(fs::path(argv[2])/"Scripts"/"Notes2Numbers"/"Numbers2Notes.lua",
                  scripts/"Notes2Numbers"/"Numbers2Notes.lua");
    fs::create_directories(factory);
    fs::copy(fs::path(argv[2])/"Scripts"/"N2N Factory Actions",factory,fs::copy_options::recursive);
    ofstream(factory/"Factory test.lua")<<"-- test";
    fs::create_directories(personal/"Personal");
    ofstream(personal/"Personal"/"Local test.lua")<<"-- test";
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
    CHECK(fixed==(baseline?15:17));
    auto timer=reinterpret_cast<void(*)()>(hooks.at("timer"));
    auto menu=reinterpret_cast<void(*)(const char*,HMENU,int)>(hooks.at("hookcustommenu"));
    auto action=reinterpret_cast<bool(*)(int,int)>(hooks.at("hookcommand"));
    auto popup=CreatePopupMenu();CHECK(popup);
    AppendMenuA(popup,MF_STRING|MF_GRAYED,1234,"Unrelated");
    menu("Main extensions",popup,0);
    auto root=GetSubMenu(popup,1);CHECK(root);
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
        auto m=GetSubMenu(root,position(root,"N2N Actions"));CHECK(m);
        auto click=[&](HMENU parent,const char* label) {
            int i=position(parent,label);CHECK(i>=0);
            CHECK(action(GetMenuItemID(parent,i),0));
        };
        auto redraw=[&](){menu("Main extensions",popup,1);};
        CHECK(position(m,"Samples")==-1);
        CHECK(position(root,"Samples")>position(root,"Open N2N Tracks"));
        CHECK(position(root,"Factory test")>position(root,"Samples"));
        CHECK(position(root,"Factory test")<position(root,"N2N Actions"));
        auto samples=GetSubMenu(root,position(root,"Samples"));CHECK(samples);
        auto sub=GetSubMenu(samples,position(samples,"Project"));CHECK(sub);
        CHECK(launches==1 && executed==0);
        click(sub,"Selected tracks");
        CHECK(launches==2 && fs::u8path(script)==factory/"Samples"/"Project"/"Selected tracks.lua");
        CHECK(position(m,"+ Add Action...")==-1 && position(m,"Customize Actions")>=0);
        auto local=[&](){return GetSubMenu(m,position(m,"Personal"));};
        auto checked=[&](){return GetMenuState(m,commands.at("N2NCORECustomizeActions"),MF_BYCOMMAND)&MF_CHECKED;};
        CHECK(local() && position(local(),"Local test")>=0 && !checked());
        keys[VK_SHIFT]=0x80;CHECK(SetKeyboardState(keys));redraw();
        CHECK(!checked() && position(m,"+ Add Folder...")>=0 && position(local(),"+ Add Action...")>=0);
        CHECK(position(samples,"+ Add Action...")==-1 && position(sub,"+ Add Folder...")==-1);
        keys[VK_SHIFT]=0;CHECK(SetKeyboardState(keys));redraw();
        CHECK(position(m,"+ Add Folder...")==-1 && position(local(),"+ Add Action...")==-1);
        click(m,"Customize Actions");redraw();redraw();
        CHECK(checked() && position(local(),"+ Add Action...")>=0);
        CHECK(position(samples,"+ Add Folder...")==-1 && position(sub,"+ Add Action...")==-1);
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
        click(m,"Customize Actions");redraw();
        CHECK(!checked() && position(m,"+ Add Folder...")==-1);
        practice=GetSubMenu(m,position(m,"Practice"));CHECK(practice);
        CHECK(position(practice,"+ Add Action...")==-1);
        if(limited) CHECK(position(practice,"(Empty)")>=0);
        else {click(practice,"Named");CHECK(executed==456);}
        ofstream(personal/"Local.lua")<<"-- sample";
        ofstream(personal/".hidden.lua")<<"-- ignored";
        CHECK(position(m,"Local")==-1);
        click(m,"Refresh Actions");redraw();
        CHECK(position(m,".hidden")==-1 && position(m,"Local")>=0);
        fs::remove(personal/"Local.lua");
        click(m,"Local");CHECK(launches==2);
        click(m,"Refresh Actions");redraw();CHECK(position(m,"Local")==-1);
        CHECK(GetMenuState(popup,1234,MF_BYCOMMAND)&MF_GRAYED);
        puts("PASS: menu discovery, nested scripts, folder creation, action selection and refresh");
    }
    DestroyMenu(popup);
    entry(lib,nullptr);
    CHECK(!hooks.count("projectconfig") && !hooks.count("timer") && !hooks.count("API_N2N_RegistryV2"));
    CHECK(!values.count(v1+"snapshot") && !values.count(v2+"snapshot"));
    CHECK(!sessions);
    FreeLibrary(lib);
    fs::remove_all(temp);
    puts("PASS: unload");
}
