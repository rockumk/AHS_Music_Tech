#pragma once
#include <cstdint>
#include <string>
#include <vector>

namespace n2n {
// D1 and D2 are opaque envelopes. Core checks transfer integrity, Lua owns chart fields.
struct Draft {
    static constexpr size_t limit=2*1024*1024;
    static constexpr size_t width=768;
    static constexpr const char* prefix="N2N_DRAFT ";
    std::vector<std::string> lines;
    std::uint64_t revision=0;
    static int digit(char c) {
        if(c>='0' && c<='9') return c-'0';
        if(c>='A' && c<='F') return c-'A'+10;
        return -1;
    }
    static bool valid(const std::string& data) {
        const bool extended=data.compare(0,2,"D2")==0;
        const int count=extended ? 7 : 6;
        if(data.size()<60 || data.size()>limit || data.size()%2 || (!extended && data.compare(0,2,"D1"))) return false;
        std::uint32_t want=0,hash=2166136261u;
        for(size_t i=2;i<10;i++) {
            int d=digit(data[i]); if(d<0) return false;
            want=want*16u+static_cast<unsigned>(d);
        }
        size_t remaining=0;
        int fields=0,bytes=0;
        for(size_t i=10;i<data.size();i+=2) {
            int hi=digit(data[i]),lo=digit(data[i+1]);
            if(hi<0 || lo<0) return false;
            auto octet=static_cast<unsigned>(hi*16+lo);
            hash=(hash^octet)*16777619u;
            if(i==10) {
                if(octet!='1' && octet!='7') return false;
            } else if(bytes || remaining==0) {
                if(fields==count) return false;
                remaining |= static_cast<size_t>(octet)<<(bytes*8);
                if(++bytes==4) { bytes=0; ++fields; }
            } else --remaining;
        }
        return fields==count && !bytes && !remaining && hash==want;
    }
    std::string join() const {
        std::string data;
        for(const auto& line:lines) {
            if(data.size()+line.size()>limit) return {};
            data+=line;
        }
        return data;
    }
    bool replace(const std::string& data) {
        if(!valid(data)) return false;
        const auto old=join();
        if(!lines.empty() && !valid(old)) return false;
        if(old!=data) {
            std::vector<std::string> next;
            for(size_t i=0;i<data.size();i+=width) next.push_back(data.substr(i,width));
            lines.swap(next); ++revision;
        }
        return true;
    }
};
}
