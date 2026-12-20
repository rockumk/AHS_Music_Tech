#pragma once
#include "draft.hpp"
#include "render_record.hpp"
#include <string_view>

namespace n2n {
// A saved song's origin survives Save As, templates and copies. It is never
// an instance key or a transport credential. Only Sessions owns live identity.
struct ProjectData : Draft {
    static constexpr std::string_view marker="N2N_PROJECT ";
    std::vector<std::string> identity;
    RenderRecord render;
    const char* playbackSource="pending";
    bool verifiedRender=false;

    static bool validOrigin(std::string_view s) {
        if(s.size()!=38 || s.front()!='{' || s.back()!='}')return false;
        bool nonzero=false;
        for(size_t i=1;i<37;++i) {
            if(i==9 || i==14 || i==19 || i==24) {
                if(s[i]!='-')return false;
            } else {
                const char c=s[i];
                if(Draft::digit(c)<0 && !(c>='a' && c<='f'))return false;
                if(c!='0')nonzero=true;
            }
        }
        return nonzero;
    }
    bool eligible() const {
        return verifiedRender || (!lines.empty() && Draft::valid(join()));
    }
    std::string describe() const {
        if(identity.empty())return eligible()?"recognized, ID pending save":"unmarked";
        if(identity.size()!=1 || identity[0].compare(0,2,"1 ") ||
           !validOrigin(std::string_view(identity[0]).substr(2)))
            return "unrecognized or duplicate marker preserved";
        return identity[0].substr(2);
    }
    template<class Create> void ensureOrigin(Create create) {
        if(!identity.empty() || !eligible())return;
        auto value=create();
        if(validOrigin(value))identity.push_back("1 "+value);
    }
};
}
