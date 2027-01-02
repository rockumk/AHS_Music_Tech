// Main-thread transport actions and temporary monitoring ownership.
// Included inside the Core namespace. Native meter grants are maintained by the Core timer.
namespace audition {
using Project = ReaProject;
template<class F> F host(const char* name) { return reinterpret_cast<F>(getApi(name)); }
struct Owner {
    Project* project{};
    MediaTrack* track{};
    std::string id;
    int ticket{};
    double deadline{};
};
Owner owner;
int seen=-1;
double pulseAt=-1;
Project* takeProject=nullptr;
double takeCursor=0;
bool dispatching=false;

bool native();
bool strong(bool);
const char* status();
void* statusArgs(void**,int n) { return n?nullptr:const_cast<char*>(status()); }
void* strongArgs(void** args,int n) {
    return reinterpret_cast<void*>(static_cast<INT_PTR>(n==1 && strong(reinterpret_cast<INT_PTR>(args[0])!=0)));
}
void revoke();
bool release() { revoke(); owner={}; return true; }
bool allowed(Project* p) {
    return p && !EnumProjects(0x40000000,nullptr,0) && !(GetPlayStateEx(p)&4);
}
std::string trackId(Project* p,MediaTrack* track) {
    if(!p || !track) return {};
    for(int i=0,n=CountTracks(p);i<n;++i)
        if(GetTrack(p,i)==track) return guid(GetTrackGUID(track));
    return {};
}
MediaTrack* current() {
    if(!owner.track) return nullptr;
    auto* p=EnumProjects(-1,nullptr,0);
    if(p!=owner.project || !allowed(p) || ((owner.ticket || !native()) && time_precise()>owner.deadline) ||
       trackId(p,owner.track)!=owner.id) release();
    return owner.track;
}
bool selectTrack(MediaTrack* t,int ticket=0) {
    auto* p=EnumProjects(-1,nullptr,0);
    if(!allowed(p)) { release(); return false; }
    auto id=trackId(p,t);
    if(id.empty()) return false;
    if(!native() && !ticket && !managedRunning() && !apiStart()) return false;
    if(EnumProjects(-1,nullptr,0)!=p || !allowed(p) || trackId(p,t)!=id) return false;
    release();
    owner={p,t,id,ticket,time_precise()+(ticket?.35:3.)};
    return true;
}
bool manual(MediaTrack* t) { return selectTrack(t); }
void toggle() {
    auto selected=host<MediaTrack*(*)(Project*,int)>("GetSelectedTrack");
    auto* p=EnumProjects(-1,nullptr,0);
    auto* t=p && selected ? selected(p,0) : nullptr;
    if(t && current()==t) release(); else if(t) manual(t);
}
// The counter never authorizes a request on its own. Lua supplies an FX
// source only after checking the sender, binding, focus and heartbeat.
MediaTrack* pulse(MediaTrack* t,int ticket) {
    if(native()) return current(); // Older callers cannot extend or replace native ownership.
    const auto now=time_precise();
    const bool first=seen<0 || now<pulseAt || now-pulseAt>.35;
    pulseAt=now;
    const bool changed=ticket!=seen;
    seen=ticket;
    if(!allowed(EnumProjects(-1,nullptr,0))) { release(); return nullptr; }
    if(first && owner.ticket) release();
    current();
    if(!first && changed && t && ticket>0) selectTrack(t,ticket);
    if(owner.ticket && (t!=owner.track || ticket!=owner.ticket)) release();
    if(owner.track) owner.deadline=now+.35;
    return owner.track;
}
void watch() {
    auto* p=EnumProjects(-1,nullptr,0);
    if(!p || !(GetPlayStateEx(p)&4)) takeProject=nullptr;
    else if(p!=takeProject) {
        auto cursor=host<double(*)(Project*)>("GetCursorPositionEx");
        if(cursor) { takeCursor=cursor(p); takeProject=p; }
    }
    if(owner.track) current();
}
bool take(bool retry) {
    auto* p=EnumProjects(-1,nullptr,0);
    if(dispatching || !p || !(GetPlayStateEx(p)&4) || EnumProjects(0x40000000,nullptr,0)) return false;
    auto command=host<void(*)(int,int,Project*)>("Main_OnCommandEx");
    auto cursor=host<double(*)(Project*)>("GetCursorPositionEx");
    auto seek=host<void(*)(Project*,double,bool,bool)>("SetEditCurPos2");
    if(!command || (retry && (!seek || !cursor))) return false;
    const double position=retry ? (p==takeProject?takeCursor:cursor(p)) : 0.;
    dispatching=true;
    release();
    command(40668,0,p); // Transport: Stop (DELETE all recorded media)
    takeProject=nullptr;
    bool ok=EnumProjects(-1,nullptr,0)==p && GetPlayStateEx(p)==0;
    if(ok && retry) {
        seek(p,position,false,false);
        ok=EnumProjects(-1,nullptr,0)==p && GetPlayStateEx(p)==0 && !EnumProjects(0x40000000,nullptr,0);
        if(ok) command(1013,0,p); // Native Record keeps the existing count-in and pre-roll.
    }
    dispatching=false;
    return ok;
}
bool retry() { return take(true); }
bool cancel() { return take(false); }
void* manualArgs(void** a,int n) {
    return reinterpret_cast<void*>(static_cast<INT_PTR>(n==1 && manual(static_cast<MediaTrack*>(a[0]))));
}
void* currentArgs(void**,int n) { return n==0 ? current() : nullptr; }
void* pulseArgs(void** a,int n) {
    return n==2 ? pulse(static_cast<MediaTrack*>(a[0]),static_cast<int>(reinterpret_cast<INT_PTR>(a[1]))) : nullptr;
}
void bindings(bool add) {
    auto bind=[&](const char* name,auto fn,auto args,const char* def) {
        std::string prefix=add?"":"-";
        reg((prefix+"API_"+name).c_str(),reinterpret_cast<void*>(fn));
        reg((prefix+"APIdef_"+name).c_str(),const_cast<char*>(def));
        reg((prefix+"APIvararg_"+name).c_str(),reinterpret_cast<void*>(args));
    };
    bind("N2N_BoostStatus",status,statusArgs,"const char*\0\0\0Direct Boost Trim status.");
    bind("N2N_BoostStrong",strong,strongArgs,"bool\0bool\0enabled\0Set the current manual audition depth to 15 or 9 dB.");
    bind("N2N_BoostTrack",manual,manualArgs,"bool\0MediaTrack*\0track\0Request a temporary manual audition.");
    bind("N2N_GetBoostedTrack",current,currentArgs,"MediaTrack*\0\0\0Return current audition owner or nil.");
    bind("N2N_BoostPulseV1",pulse,pulseArgs,"MediaTrack*\0MediaTrack*,int\0sourceOptional,ticket\0Internal hub monitoring heartbeat.");
    if(!add) { release(); seen=-1; takeProject=nullptr; }
}
}
