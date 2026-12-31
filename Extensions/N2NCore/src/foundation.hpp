#pragma once
#include <algorithm>
#include <cstdint>
#include <map>
#include <set>
#include <string>

namespace n2n {
// Main-thread, process-local identity. Never persist pointers or tab indices.
template<typename Project>
struct Sessions {
    std::map<Project,std::uint64_t> open;
    std::uint64_t serial=0, token=0, activation=0;

    bool select(Project project) {
        std::uint64_t next=0;
        if(!project) open.clear();
        if(project) {
            auto& id=open[project];
            if(!id) id=++serial;
            next=id;
        }
        if(token==next) return false;
        token=next;
        ++activation;
        return true;
    }
    void invalidate(Project project) {
        if(project) open.erase(project);
        else open.clear(); // No load context. Prefer a miss to a stale identity.
    }
    template<typename Enumerate> void prune(Enumerate enumerate) {
        if(open.size()<=1) return;
        std::set<Project> live;
        for(int i=0;;++i) {
            auto p=enumerate(i);
            if(!p) break;
            live.insert(p);
        }
        for(auto it=open.begin();it!=open.end();)
            if(!live.count(it->first)) it=open.erase(it);
            else ++it;
    }
};

struct Component {
    std::string key,build,capabilities;
    explicit operator bool() const { return !key.empty(); }
};

inline bool field(const std::string& input) {
    return !input.empty() && input.size()<=64 &&
        input.find_first_not_of("abcdefghijklmnopqrstuvwxyz0123456789._-")==std::string::npos;
}
inline std::string normalize(std::string text) {
    for(auto& c:text) if(c>='A' && c<='Z') c=static_cast<char>(c-'A'+'a');
    return text;
}

// Existing N2N JSFX expose slider 5 as Instance ID. New participants may
// declare a versioned slot descriptor there. No writes or routing decisions
// are authorized by this metadata.
inline Component describe(std::string file,std::string display,std::string parameter) {
    file=normalize(file);
    display=normalize(display);
    parameter=normalize(parameter);
    if(!parameter.empty() && parameter.front()=='-') parameter.erase(0,1);
    if(display.rfind("js:",0)!=0 && file.find(".jsfx")==std::string::npos) return {};
    if(parameter.rfind("n2n/1/",0)==0) {
        const auto a=parameter.find('/',6);
        if(a==std::string::npos) return {};
        const auto b=parameter.find('/',a+1);
        if(b==std::string::npos) return {};
        auto id=parameter.substr(6,a-6),build=parameter.substr(a+1,b-a-1),caps=parameter.substr(b+1);
        if(!field(id) || !field(build) || caps.size()>96) return {};
        std::size_t start=0;
        for(;;) {
            const auto end=caps.find(',',start);
            if(!field(caps.substr(start,end-start))) return {};
            if(end==std::string::npos) break;
            start=end+1;
        }
        return {id,build,"slot,"+caps};
    }
    if(parameter!="instance id") return {};
    auto name=file.substr(file.find_last_of("/\\")+1);
    if(name.size()>=5 && name.compare(name.size()-5,5,".jsfx")==0)
        name.resize(name.size()-5);
    if(file.empty() && display.rfind("js: n2n ",0)==0)
        name=display.substr(4);
    if(name.rfind("n2n ",0)!=0) return {};
    name.erase(0,4);
    std::replace(name.begin(),name.end(),' ','-');
    if(!field(name)) return {};
    return {name,"-","slot"};
}
}
