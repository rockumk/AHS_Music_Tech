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
Bus mix,eco;
bool native() {
    if(!getApi) return false;
    mix.attach("N2N_Mix_Analysis_v1");
    eco.attach("N2N_Ecosystem_RSKennedy");
    return mix.space && eco.space;
}
struct Meter { double nonce=0,stamp=0,changed=-1,grant=0; };
std::array<Meter,4096> meters{};
std::vector<int> addressed;
constexpr int base=800000,seq=8330000;
int liveCount=0,finalCount=0,confirmed=0,depth=9;
std::string reason="idle";
void revoke() {
    for(int i:addressed) {
        auto &m=meters[i];
        if(mix.read(base+8*i+3)==m.grant) mix.write(base+8*i+3,0);
        m.grant=0;
    }
    addressed.clear();
    if(mix.space) {
        mix.write(839005,0);
        mix.write(839006,0);
    }
    liveCount=finalCount=confirmed=0;
    reason="idle";
}
bool enabled(MediaTrack* t,int fx) {
    using Flag=bool(*)(MediaTrack*,int);
    auto on=host<Flag>("TrackFX_GetEnabled"),off=host<Flag>("TrackFX_GetOffline");
    return on && off && on(t,fx) && !off(t,fx);
}
bool source(MediaTrack* t,bool ownerOnly=false) {
    if(!t || GetMediaTrackInfo_Value(t,"I_FOLDERDEPTH")>0 ||
       !GetMediaTrackInfo_Value(t,"I_FXEN") || (!ownerOnly && GetMediaTrackInfo_Value(t,"I_NCHAN")!=2) ||
       !GetMediaTrackInfo_Value(t,"B_MAINSEND") || GetTrackNumSends(t,1)>0) return false;
    auto send=host<double(*)(MediaTrack*,int,int,const char*)>("GetTrackSendInfo_Value");
    for(int cat:{-1,0}) for(int j=0,n=GetTrackNumSends(t,cat);j<n;++j) {
        if(!send || (send(t,cat,j,"I_SRCCHAN")!=-1 && (cat<0 || send(t,cat,j,"I_SENDMODE")==1))) return false;
    }
    return true;
}
bool isMeter(MediaTrack* t,int fx) {
    char buf[2048]{};
    if(TrackFX_GetNamedConfigParm(t,fx,"fx_ident",buf,sizeof(buf))) {
        auto id=lower(buf);
        auto file=id.substr(id.find_last_of("/\\")+1);
        if(file=="n2n mix meter.jsfx" || file=="js: n2n mix meter.jsfx") return true;
    }
    auto tag=trackExt(t,"P_EXT:N2N_MIX_FX");
    return !tag.empty() && tag==guid(TrackFX_GetFXGUID(t,fx));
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
    auto p=EnumProjects(-1,nullptr,0);
    double now=time_precise(),raw=eco.read(seq);
    eco.write(seq+4108,now);
    int ticket=raw>0 && raw<=2147483647 && raw==std::floor(raw)?int(raw):0;
    static Project* lastProject=nullptr;
    static int pending=0;
    if(p!=lastProject || seen<0) {
        seen=ticket; lastProject=p; pending=0;
        meters.fill(Meter{});
    }
    if(!allowed(p) || mix.read(0)!=0) {
        if(owner.track) release();
        seen=ticket; pending=0;
        reason=mix.read(0)!=0?"Mix analysis":"recording, rendering or no project";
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
    if(!source(owner.track,true)) { release();reason="unsupported source routing or bypass";return; }
    int number=int(GetMediaTrackInfo_Value(owner.track,"IP_TRACKNUMBER"));
    double age=now-mix.read(839001);
    depth=age>=0 && age<.35 && number>0 && mix.read(839000)==number?15:9;
    liveCount=finalCount=confirmed=0;
    std::vector<int> next;
    for(int i=0,n=std::min(4096,CountTracks(p));i<n;++i) {
        int a=base+8*i;
        auto nonce=mix.read(a),stamp=mix.read(a+2);
        if(!(nonce>0 && stamp>0 && std::isfinite(stamp))) continue;
        auto &m=meters[i];
        if(nonce!=m.nonce) { m.nonce=nonce;m.stamp=stamp;m.changed=-1; }
        if(stamp!=m.stamp) { m.stamp=stamp;m.changed=now; }
        if(m.changed<0 || now-m.changed>.19) continue;
        auto t=GetTrack(p,i);
        if(!t || t==owner.track) continue;
        ++liveCount;
        int fx=TrackFX_GetCount(t)-1;
        if(fx<0 || mix.read(a+1)!=fx || !isMeter(t,fx)) continue;
        ++finalCount;
        if(!source(t) || !enabled(t,fx) || mix.read(a)!=nonce) continue;
        if(mix.read(a+6)==nonce && mix.read(a+3)==nonce && mix.read(a+5)>0 && mix.read(a+5)<.98) ++confirmed;
        mix.write(a+7,depth);
        mix.write(a+4,stamp); // expiry is in the meter's own clock
        mix.write(a+3,nonce);
        m.grant=nonce;
        next.push_back(i);
    }
    for(int i:addressed) if(!std::binary_search(next.begin(),next.end(),i)) {
        if(mix.read(base+8*i+3)==meters[i].grant) mix.write(base+8*i+3,0);
        meters[i].grant=0;
    }
    addressed.swap(next);
    mix.write(839003,liveCount);mix.write(839004,finalCount);
    mix.write(839005,double(addressed.size()));mix.write(839006,number);
    mix.write(839002,now);mix.write(839007,now);
    reason=!(GetPlayStateEx(p)&1)?"ready, stopped":!liveCount?"no moving meter heartbeats":
        !finalCount?"no matching final Mix Meter":addressed.empty()?"routing or FX bypass":
        !confirmed?"awaiting gain response":"attenuating";
}
std::string summary() {
    std::ostringstream out;
    out<<"Boost: "<<(native()?"native":"legacy Lua")<<" | "<<reason;
    if(owner.track) out<<" | owner "<<owner.id<<" | target -"<<depth<<" dB";
    out<<"\nOther tracks: "<<liveCount<<" live meters, "<<finalCount<<" final, "
       <<addressed.size()<<" commanded, "<<confirmed<<" reporting reduction";
    return out.str();
}
}
