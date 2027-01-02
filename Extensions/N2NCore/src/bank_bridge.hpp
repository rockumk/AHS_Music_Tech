#pragma once
#include "playback_policy.hpp"
#include <cmath>
#include <cstring>
#include <map>
#include <string>
#include <vector>
namespace n2n {
// Main thread, experimental transport only. No pointers, project paths or private text on the wire.
class BankBridge {
    using Id=PlaybackPolicy::Id;
    using Ticket=PlaybackPolicy::Ticket;
    static constexpr size_t maxCells=40+4096*3+24997*4+8192*2;
    struct Snapshot { Id revision; std::string encoded; std::uint64_t fingerprint; };
    std::map<Id,Snapshot> snapshots;
    PlaybackPolicy policy;
    unsigned page=0;
    Id sequence=0,stagingRevision=0,activation=0;
    Ticket staging{};
    std::string grant;
    static int digit(char v){
        if(v>='0' && v<='9')return v-'0';
        if(v>='A' && v<='F')return v-'A'+10;
        return -1;
    }
    static bool valid(const std::string& data,bool completed){
        static_assert(sizeof(double)==8);
        if(data.size()%16 || data.size()<40*16 || data.size()>maxCells*16)return false;
        std::vector<double> values(data.size()/16);
        for(size_t j=0;j<values.size();++j){
            std::uint64_t bits=0;
            for(unsigned k=0;k<16;++k){
                int d=digit(data[j*16+k]);if(d<0)return false;
                bits=(bits<<4)|static_cast<unsigned>(d);
            }
            std::memcpy(&values[j],&bits,8);
            if(!std::isfinite(values[j]))return false;
        }
        const auto integer=[](double x,unsigned hi){return x>=0 && x<=hi && x==std::floor(x);};
        const auto& v=values;
        if(v[0]!=1 || v[1]<0 || v[1]>100 || !integer(v[2],11) || !integer(v[3],11) ||
           !integer(v[4],4096) || !integer(v[5],24997) || !integer(v[6],8192) || v[7]!=0)return false;
        if(completed && (v[5]<1 || v[6]<1))return false;
        if(40+3*v[4]+4*v[5]+2*v[6]!=double(v.size()))return false;
        size_t i=40;double last=-1;
        for(unsigned j=0;j<v[4];++j,i+=3){
            if(v[i]<0 || v[i]<last || v[i+1]<=v[i] || !integer(v[i+2],65535))return false;
            last=v[i];
        }
        for(unsigned j=0;j<v[5];++j,i+=4){
            if(!integer(v[i],127)||v[i+1]<0||v[i+2]<=v[i+1]||!integer(v[i+3],127))return false;
        }
        last=-1;
        for(unsigned j=0;j<v[6];++j,i+=2){
            if(v[i]<0 || v[i]<last || !integer(v[i+1],4095))return false;
            last=v[i];
        }
        return true;
    }
    void cancel(){
        if(staging.session)policy.release(staging);
        staging={};stagingRevision=0;
    }
public:
    static bool validRender(const std::string& data) {return valid(data,true);}
    std::string summary(Id id) const {
        auto i=snapshots.find(id);
        if(i==snapshots.end())return "no render captured this session";
        return "revision "+std::to_string(i->second.revision)+", "+
               std::to_string(i->second.encoded.size()/16)+" cells";
    }
    std::uint64_t fingerprint(Id id) const {
        auto it=snapshots.find(id);
        return it==snapshots.end()?0:it->second.fingerprint;
    }
    std::string pageText(Id id,size_t start,size_t length) const {
        auto it=snapshots.find(id);
        return it==snapshots.end() || start>=it->second.encoded.size()
            ? std::string{} : it->second.encoded.substr(start,length);
    }
    Id revision(Id id) const {
        auto it=snapshots.find(id);
        return it==snapshots.end()?0:it->second.revision;
    }
    std::string ticket() const {return policy.owner().session?grant:std::string{};}
    Id playbackOwner() const {return policy.owner().session;}
    bool matchesListener(Id id,const std::string& armed) const {
        return snapshots.count(id) && !grant.empty() && armed==grant+"|"+std::to_string(id);
    }
    void invalidate(Id s) {
        if(!s || s==staging.session) cancel();
        if(!s || s==policy.owner().session){policy.release(policy.owner());grant.clear();}
        if(s)snapshots.erase(s);else snapshots.clear();
    }
    template<class Open> void prune(Open open) {
        for(auto i=snapshots.begin();i!=snapshots.end();) {
            auto s=(i++)->first;
            if(!open(s))invalidate(s);
        }
    }
    // Session and activation always come from Core, not the caller.
    std::string exchange(Id s,Id a,const std::string& request,bool stopped,bool completed=false) {
        if(!s || !a)return {};
        if(staging.session && (staging.session!=s || activation!=a))cancel();
        const auto prefix=std::to_string(s)+"/"+std::to_string(a)+"|";
        if(request.compare(0,prefix.size(),prefix))return {};
        const auto cmd=request.substr(prefix.size());
        if(cmd.compare(0,4,"put|")==0){
            auto data=cmd.substr(4);
            if(!valid(data,completed))return {};
            auto i=snapshots.find(s);
            if(i==snapshots.end() || i->second.encoded!=data){
                if(staging.session==s)cancel();
                // Match optional chart labels to the exact validated bank across project opens.
                std::uint64_t hash=14695981039346656037ULL;
                for(unsigned char b:data) hash=(hash^b)*1099511628211ULL;
                snapshots.insert_or_assign(s,Snapshot{++sequence,std::move(data),hash});
            }
            return "ok";
        }
        if(!stopped)return {};
        // Only the selected destination can refresh or take over with the exact old
        // ticket, its own session id, a captured snapshot and stopped transports.
        const bool transfer=policy.owner().session &&
            cmd=="transfer|"+grant+"|"+std::to_string(s) && snapshots.count(s);
        if(transfer) {policy.release(policy.owner());grant.clear();}
        if(cmd=="stage" || transfer){
            const auto i=snapshots.find(s);
            if(i==snapshots.end() || policy.owner().session)return {};
            auto q=policy.request(s);
            if(q.result!=PlaybackPolicy::Reply::stage)return {};
            staging=q.ticket;activation=a;stagingRevision=i->second.revision;
            grant=std::to_string(s)+"/"+std::to_string(q.ticket.generation)+"/"+
                  std::to_string(stagingRevision)+"/"+std::to_string(1-page);
            return grant+"|"+i->second.encoded;
        }
        if(cmd=="release|"+grant && !grant.empty() && policy.owner().session==s){
            policy.release(policy.owner());grant.clear();return "ok";
        }
        if(staging.session!=s || activation!=a || grant.empty())return {};
        if(cmd=="cancel|"+grant){cancel();return "ok";}
        if(cmd!="commit|"+grant || snapshots.at(s).revision!=stagingRevision ||
           !policy.commit(staging))return {};
        staging={};page=1-page;return "ok";
    }
};
}
