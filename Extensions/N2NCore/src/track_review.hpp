// Included in n2n_core.cpp after registry and project services.
// No track pointers outlive a timer tick. Only new GUIDs can prompt for MIDI.
namespace track_review {
constexpr auto channel="N2N_CORE_TRACK_REVIEW_V1";
struct Candidate { std::string id,role,source,original; };
struct Project {
    bool initialized=false, layout=false, offered=false;
    std::map<std::string,std::string> previous;
    std::set<std::string> known;
    std::vector<Candidate> pending;
};
std::map<std::uint64_t,Project> projects;
std::uint64_t generation=0;
std::string shown;
bool running=false;
double next=0;
std::string setting(ReaProject* p,const char* key) {
    char value[64]{};
    GetProjExtState(p,"N2N",key,value,sizeof(value));
    return value;
}
bool receiver(const std::string& role) {
    return role.size()==4 && (role.compare(0,3,"16_")==0 || role.compare(0,3,"17_")==0 ||
        role.compare(0,3,"20_")==0) && role[3]>='1' && role[3]<='6';
}
MediaTrack* resolve(ReaProject* p,const std::string& id,const std::string& role) {
    for(const auto& t:tracks) if(t.id==id && t.recipe==role) {
        auto* tr=GetTrack(p,t.number-1);
        if(tr && guid(GetTrackGUID(tr))==id && trackExt(tr,"P_EXT:N2N:ID")==role) return tr;
    }
    return nullptr;
}
bool reaches(MediaTrack* from,MediaTrack* target,bool follow) {
    std::vector<MediaTrack*> stack{from};
    std::set<MediaTrack*> visited;
    while(!stack.empty()) {
        auto* t=stack.back();stack.pop_back();
        if(!t || !visited.insert(t).second) continue;
        if(t==target) return true;
        for(int i=0;i<GetTrackNumSends(t,0);++i) {
            auto* dest=static_cast<MediaTrack*>(GetSetTrackSendInfo(t,0,i,"P_DESTTRACK",nullptr));
            if(dest==target) return true;
            if(follow && dest) stack.push_back(dest);
        }
        if(follow && GetMediaTrackInfo_Value(t,"B_MAINSEND")!=0) stack.push_back(GetParentTrack(t));
    }
    return false;
}
void display(const std::string& value) {
    if(value==shown) return;
    shown=value;
    if(value.empty()) clear(channel,"offer"); else set(channel,"offer",value);
}
void observe(Project& state,ReaProject* p) {
    std::string source;
    int sources=0;
    std::map<std::string,std::string> current;
    for(const auto& t:tracks) {
        current[t.id]=t.recipe;
        if(t.recipe=="17_0") {source=t.id;++sources;}
        if(!state.offered && !t.recipe.empty() && (t.name.rfind("N2N ",0)==0 ||
           t.name=="Black Key Live" || t.name=="White Key Live")) state.layout=true;
    }
    if(state.layout && setting(p,"LegacyAppearanceV1")!="") state.layout=false;
    for(const auto& t:tracks) {
        if(!state.known.insert(t.id).second || !state.initialized || t.recipe.empty()) continue;
        if(!receiver(t.recipe) && t.recipe!="31_1" && t.recipe!="42_1") continue;
        auto* dest=resolve(p,t.id,t.recipe);
        if(!dest) continue;
        const auto origin=trackExt(dest,"P_EXT:N2N:OWNER");
        if(origin==t.id) continue; // Newly built by Setup, not a duplicate.
        for(const auto& other:tracks) {
            const auto old=state.previous.find(other.id);
            if(old==state.previous.end() || old->second!=t.recipe || other.recipe!=t.recipe ||
               other.id==t.id || other.fx.size()!=t.fx.size()) continue;
            if(origin.empty() && other.name!=t.name) continue;
            bool same=true;
            for(size_t i=0;i<t.fx.size();++i) if(t.fx[i].ident!=other.fx[i].ident) {same=false;break;}
            if(!same) continue;
            for(const auto& f:t.fx) if(f.component && arrangerCounts.count(f.arrangerID) &&
                arrangerCounts.at(f.arrangerID)>1)
                set(channel,"warning",t.name+" shares sequencer ID "+std::to_string(f.arrangerID)+". Check N2N Tracks.");
            if(sources==1 && receiver(t.recipe)) {
                auto* src=resolve(p,source,"17_0");
                if(src && !reaches(src,dest,false)) state.pending.push_back({t.id,t.recipe,source,other.id});
            }
            break;
        }
    }
    state.previous=std::move(current);
    state.initialized=true;
}
void poll(double now) {
    if(now<next || running) return;
    next=now+.20;
    auto* p=registryProject;
    if(!p || !sessions.token || p!=EnumProjects(-1,nullptr,0) || (projectInLoad && projectInLoad())) {
        display("");return;
    }
    if(fresh(drum_sync::section,"busy",2.0)) return;
    auto& state=projects[sessions.token];
    if(generation!=registryGeneration) {
        generation=registryGeneration;
        for(auto i=projects.begin();i!=projects.end();) {
            bool open=false;
            for(const auto& pair:sessions.open) if(pair.second==i->first) {open=true;break;}
            if(!open && i->first!=sessions.token) i=projects.erase(i);else ++i;
        }
        observe(state,p);
    }
    if(GetPlayStateEx(p)!=0) return;
    const auto prefix=std::to_string(sessions.token)+"/"+std::to_string(sessions.activation)+"|";
    if(!state.pending.empty() && GetProjectStateChangeCount(p)!=registryChange) {
        registryDirty=true;return; // keep a pending reply until the registry catches up
    }
    const auto answer=ext(channel,"answer");
    if(!answer.empty()) clear(channel,"answer");
    while(!state.pending.empty()) {
        const auto job=state.pending.front();
        auto* src=resolve(p,job.source,"17_0");
        auto* dest=resolve(p,job.id,job.role);
        int sources=0;
        for(const auto& t:tracks) if(t.recipe=="17_0") ++sources;
        if(!src || !dest || sources!=1 || !resolve(p,job.original,job.role) ||
           reaches(src,dest,false) || reaches(dest,src,true)) {
            state.pending.erase(state.pending.begin());continue;
        }
        const auto key=prefix+"midi|"+job.id;
        auto choice=setting(p,"DuplicateMidiV1");
        const bool remember=answer==key+"|always" || answer==key+"|never";
        if(answer==key+"|connect" || answer==key+"|always") choice="connect";
        if(answer==key+"|skip" || answer==key+"|never") choice="skip";
        if(choice!="connect" && choice!="skip") {
            char name[4096]{};GetTrackName(dest,name,sizeof(name));
            set(channel,"name",name);
            display(key);return;
        }
        state.pending.erase(state.pending.begin());
        running=true;
        if(choice=="connect" || remember) {
            Undo_BeginBlock2(p);
            bool ok=true;
            if(choice=="connect") {
                int send=CreateTrackSend(src,dest);
                ok=send>=0 && SetTrackSendInfo_Value(src,0,send,"I_SRCCHAN",-1) &&
                   SetTrackSendInfo_Value(src,0,send,"I_MIDIFLAGS",0) &&
                   SetTrackSendInfo_Value(src,0,send,"B_MUTE",0);
                if(!ok) {
                    if(send>=0) RemoveTrackSend(src,0,send);
                    set(channel,"warning","Could not connect the duplicate to the MIDI source.");
                }
            }
            if(remember && ok) SetProjExtState(p,"N2N","DuplicateMidiV1",choice.c_str());
            Undo_EndBlock2(p,choice=="connect"?"N2N: Connect duplicate to MIDI":"N2N: Remember MIDI preference",-1);
            registryDirty=true;
        }
        running=false;display("");return;
    }
    if(state.layout && !state.offered) {
        const auto key=prefix+"layout";
        if(answer==key+"|later" || setting(p,"LegacyAppearanceV1")!="") state.offered=true;
        if(!state.offered) {display(key);return;}
    }
    display("");
}
void reset() {
    projects.clear();generation=0;next=0;shown.clear();
    for(auto key:{"name","answer","offer","warning"}) clear(channel,key);
}
}
