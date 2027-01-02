// Included in the Core translation unit after the registry definitions.
namespace audition {
// REAPER owns the named EEL tables. Use only existing WDL 64K pages.
// Never allocate pages on behalf of JSFX, or retain a sample pointer.
struct Bus {
    double*** space=nullptr;
    void attach(const char* name) {
        auto connect=host<double***(*)(const char*,bool)>("eel_gmem_attach");
        if(connect && !space) space=connect(name,true);
    }
    volatile double* cell(unsigned i) const {
        if(!space || !*space || i>=8388608) return nullptr;
        double* page=(*space)[i>>16];
        return page ? page+(i&65535) : nullptr;
    }
    double read(unsigned i) const { auto p=cell(i);return p?*p:0.; }
    void write(unsigned i,double v) const { if(auto p=cell(i)) *p=v; }
};
Bus eco; // Sequencer button requests only. Meters never use this bus.
using Setter=bool(*)(MediaTrack*,int,int,double);
Setter setter() { return host<Setter>("TrackFX_SetParam"); }
bool native() { return getApi && setter()!=nullptr; }
constexpr int seq=8330000,trimIndex=13;
int depth=9,found=0,protectedCount=0,oldMeters=0,failed=0;
std::string reason="idle";
struct Target { MediaTrack* track; int fx; int db; };
using Targets=std::map<std::string,Target>;
Targets active;
bool strong(bool on) {
    if(!current() || owner.ticket) return false;
    depth=on?15:9;
    return true;
}
bool enabled(MediaTrack* t,int fx) {
    using Flag=bool(*)(MediaTrack*,int);
    auto on=host<Flag>("TrackFX_GetEnabled"),off=host<Flag>("TrackFX_GetOffline");
    return on && off && on(t,fx) && !off(t,fx);
}
bool isMeter(MediaTrack* t,int fx) {
    char buf[2048]{};
    if(TrackFX_GetNamedConfigParm(t,fx,"fx_ident",buf,sizeof(buf))) {
        auto id=lower(buf);
        auto file=id.substr(id.find_last_of("/\\")+1);
        if(file=="n2n mix meter.jsfx" || file=="js: n2n mix meter.jsfx") return true;
    }
    if(TrackFX_GetFXName(t,fx,buf,sizeof(buf))) {
        auto label=lower(buf);
        if(label=="js: n2n mix meter (mix stage)" || label=="js: n2n mix meter") return true;
    }
    auto tag=trackExt(t,"P_EXT:N2N_MIX_FX");
    return !tag.empty() && tag==guid(TrackFX_GetFXGUID(t,fx));
}
bool supportsTrim(MediaTrack* t,int fx) {
    if(TrackFX_GetNumParams(t,fx)<=trimIndex || !paramName) return false;
    char label[128]{};
    if(!paramName(t,fx,trimIndex,label,sizeof(label))) return false;
    auto name=lower(label);
    return name=="boost trim (db)" || name=="-boost trim (db)";
}
// Resolve by FX GUID again on removal, including moves to a different track.
bool clearTrim(Project* p,const std::string& id,const Target& old) {
    if(!p || !setter()) return false;
    bool open=false;
    for(int j=0;auto* proj=EnumProjects(j,nullptr,0);++j)
        if(proj==p) {open=true;break;}
    if(!open) return true;
    for(int i=0,n=CountTracks(p);i<n;++i) if(GetTrack(p,i)==old.track) {
        if(old.fx<TrackFX_GetCount(old.track) && guid(TrackFX_GetFXGUID(old.track,old.fx))==id &&
           supportsTrim(old.track,old.fx) && setter()(old.track,old.fx,trimIndex,1.)) return true;
        break;
    }
    for(int i=0,n=CountTracks(p);i<n;++i) {
        auto* t=GetTrack(p,i);
        if(!t) continue;
        for(int fx=0,k=TrackFX_GetCount(t);fx<k;++fx) {
            if(guid(TrackFX_GetFXGUID(t,fx))!=id) continue;
            return supportsTrim(t,fx) && setter()(t,fx,trimIndex,1.);
        }
    }
    return true; // FX deleted
}
void clearAll() {
    Targets old;
    old.swap(active);
    for(auto& pair:old) if(!clearTrim(owner.project,pair.first,pair.second)) ++failed;
}
void revoke() {
    failed=0;
    clearAll();
    depth=9;found=protectedCount=oldMeters=0;
    reason=failed?"trim reset failed":"idle";
}
using Graph=std::map<MediaTrack*,std::vector<MediaTrack*>>;
using Paths=std::set<MediaTrack*>;
Paths reachable(const Graph& graph,MediaTrack* origin) {
    Paths visited;
    std::vector<MediaTrack*> stack{origin};
    while(!stack.empty()) {
        auto t=stack.back();stack.pop_back();
        if(!visited.insert(t).second) continue;
        auto it=graph.find(t);
        if(it!=graph.end()) stack.insert(stack.end(),it->second.begin(),it->second.end());
    }
    return visited;
}
void updateTrim(Project* p) {
    Graph out,in;
    const int count=CountTracks(p);
    auto edge=[&](MediaTrack* from,MediaTrack* to) {
        if(to) {out[from].push_back(to); in[to].push_back(from);}
    };
    for(int i=0;i<count;++i) {
        auto t=GetTrack(p,i);
        if(!t) continue;
        if(GetMediaTrackInfo_Value(t,"B_MAINSEND")!=0) edge(t,GetParentTrack(t));
        for(int j=0,n=GetTrackNumSends(t,0);j<n;++j)
            edge(t,static_cast<MediaTrack*>(GetSetTrackSendInfo(t,0,j,"P_DESTTRACK",nullptr)));
    }
    // Walk directions separately. Siblings sharing a bus are still eligible.
    auto keep=reachable(out,owner.track);
    auto upstream=reachable(in,owner.track);
    keep.insert(upstream.begin(),upstream.end());
    Targets next;
    found=protectedCount=oldMeters=failed=0;
    for(int i=0;i<count;++i) {
        auto t=GetTrack(p,i);
        if(!t) continue;
        for(int fx=TrackFX_GetCount(t)-1;fx>=0;--fx) {
            if(!isMeter(t,fx)) continue;
            ++found;
            if(keep.count(t)) {++protectedCount;break;}
            if(!supportsTrim(t,fx)) {++oldMeters;continue;}
            if(!enabled(t,fx)) continue;
            auto id=guid(TrackFX_GetFXGUID(t,fx));
            if(id.empty()) {++failed;break;}
            next.emplace(id,Target{t,fx,depth});
            break; // only one trim per track
        }
    }
    for(const auto& pair:active) if(!next.count(pair.first))
        if(!clearTrim(p,pair.first,pair.second)) ++failed;
    for(auto it=next.begin();it!=next.end();) {
        auto old=active.find(it->first);
        const auto& t=it->second;
        if(old==active.end() || old->second.db!=depth || old->second.track!=t.track || old->second.fx!=t.fx) {
            if(!setter()(t.track,t.fx,trimIndex,-double(depth))) {
                ++failed;
                if(old!=active.end()) it->second=old->second;
                else {it=next.erase(it);continue;}
            }
        }
        ++it;
    }
    active.swap(next);
    reason=failed?"parameter write failed":!active.empty()?"trim sent":oldMeters?"update Mix Meter to 0.2.5":
        !found?"no Mix Meter found":"no eligible meters outside signal path";
}
// A JSFX ticket is actionable only while its unique bound instance has focus.
MediaTrack* focused(Project* p,int ticket,double now) {
    constexpr int direct=seq+4100;
    if(eco.read(direct)==ticket) {
        int tr=-1,item=-1,take=-1,fx=-1,flags=0;
        auto focus=host<bool(*)(int,int*,int*,int*,int*,int*)>("GetTouchedOrFocusedFX");
        if(!focus || !focus(1,&tr,&item,&take,&fx,&flags) || item!=-1 || (flags&1) ||
           tr<0 || fx<0 || tr!=eco.read(direct+3)-1 || fx!=eco.read(direct+4)-1 ||
           eco.read(direct+7)!=2 || std::abs(now-eco.read(direct+6))>=.5 ||
           p!=registryProject || tr>=CountTracks(p)) return nullptr;
        auto t=GetTrack(p,tr);
        if(!t || fx>=TrackFX_GetCount(t) || !enabled(t,fx)) return nullptr;
        const auto kind=eco.read(direct+2);
        for(auto& track:tracks) if(track.number==tr+1) for(auto& f:track.fx) if(f.index==fx) {
            const auto& id=f.component.key;
            if(!((kind==1 && id=="arp") || (kind==2 && (id=="drum-arranger" || id=="drum")) ||
                 (kind==3 && id=="step") || (kind==5 && (id=="soundgrid" || id=="sound-grid")))) return nullptr;
            if(f.id==guid(TrackFX_GetFXGUID(t,fx)) && eco.read(seq)==ticket && eco.read(direct)==ticket) return t;
        }
        return nullptr;
    }
    int slot=0;
    for(int i=1;i<=512;++i) if(eco.read(seq+1+(i-1)*8)==ticket) {slot=i;break;}
    if(!slot || p!=registryProject) return nullptr;
    int a=seq+1+8*(slot-1),b=4300000+32*slot;
    auto key=eco.read(a+1),kind=eco.read(a+2),session=eco.read(a+3),binding=eco.read(a+4);
    if(key<=0 || session<=0 || binding<=0 || eco.read(a+7)!=1 ||
       std::abs(now-eco.read(a+6))>=.5 || eco.read(8000000+slot)!=key ||
       eco.read(b)!=binding || eco.read(b+1)!=key || eco.read(b+3)!=kind ||
       eco.read(b+5)!=binding || eco.read(b+6)!=session) return nullptr;
    auto focus=host<bool(*)(int,int*,int*,int*,int*,int*)>("GetTouchedOrFocusedFX");
    int tr=-1,item=-1,take=-1,fx=-1,flags=0;
    if(!focus || !focus(1,&tr,&item,&take,&fx,&flags) || item!=-1 || (flags&1) ||
       tr<0 || fx<0 || tr!=eco.read(b+2) || fx!=eco.read(b+7)) return nullptr;
    MediaTrack* match=nullptr;
    int count=0;
    for(auto& track:tracks) for(auto& f:track.fx) if(f.component && f.arrangerID==slot) {
        ++count;
        auto& id=f.component.key;
        if(track.number!=tr+1 || f.index!=fx ||
           !((kind==1 && id=="arp") || (kind==2 && (id=="drum-arranger" || id=="drum")) ||
             (kind==3 && id=="step") || (kind==5 && (id=="soundgrid" || id=="sound-grid")))) continue;
        auto t=GetTrack(p,tr);
        if(t && fx<TrackFX_GetCount(t) && f.id==guid(TrackFX_GetFXGUID(t,fx)) &&
           arrangerID(t,fx)==slot && enabled(t,fx)) match=t;
    }
    return count==1 && eco.read(seq)==ticket && eco.read(a)==ticket ? match : nullptr;
}
void service() {
    if(!native()) return;
    eco.attach("N2N_Ecosystem_RSKennedy");
    auto p=EnumProjects(-1,nullptr,0);
    double now=time_precise(),raw=eco.read(seq);
    eco.write(seq+4108,now);
    int ticket=raw>0 && raw<=2147483647 && raw==std::floor(raw)?int(raw):0;
    static Project* lastProject=nullptr;
    static int pending=0;
    if(p!=lastProject || seen<0) {
        seen=ticket; lastProject=p; pending=0;

    }
    if(!allowed(p)) {
        if(owner.track) release();
        seen=ticket; pending=0;
        reason="recording, rendering or no project";
        return;
    }
    if(ticket!=seen) { seen=ticket; pending=ticket; pulseAt=now; }
    if(pending && now-pulseAt>.25) pending=0;
    if(owner.ticket || pending) {
        auto sender=ticket?focused(p,ticket,now):nullptr;
        if(owner.ticket && (owner.ticket!=ticket || sender!=owner.track)) release();
        if(pending && sender) { selectTrack(sender,ticket);pending=0; }
        if(owner.ticket) owner.deadline=now+.5;
    }
    if(!current()) return;
    if(GetPlayStateEx(p)!=1) {
        if(!active.empty()) clearAll();
        reason="ready, stopped";
        return;
    }
    // Avoid polling every FX at the GUI refresh rate. Re-scan on routing
    // changes and periodically, but write only when the desired trim changes.
    static double last=-1;
    static int revision=-1,previousDepth=0;
    const int change=GetProjectStateChangeCount(p);
    if(reason!="idle" && reason!="ready, stopped" && now>=last && now-last<.25 &&
       change==revision && previousDepth==depth) return;
    last=now;revision=change;previousDepth=depth;
    updateTrim(p);
}
const char* status() {
    static std::string result;
    result="Boost | "+(active.empty() || failed?reason:
       "Sent -"+std::to_string(depth)+" dB to "+std::to_string(active.size())+(active.size()==1?" track":" tracks"));
    return result.c_str();
}
std::string summary() {
    std::ostringstream out;
    out<<"Boost: direct parameter | "<<reason;
    if(owner.track) out<<" | owner "<<owner.id<<" | target -"<<depth<<" dB";
    out<<"\nMeters: "<<found<<" found, "<<protectedCount<<" protected, "<<active.size()
       <<" commanded, "<<oldMeters<<" outdated, "<<failed<<" failed writes";
    return out.str();
}
}
