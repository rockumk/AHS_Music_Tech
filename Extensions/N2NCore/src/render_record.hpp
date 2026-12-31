#pragma once
#include "bank_bridge.hpp"
#include <string_view>
#include <cstdio>
#include <utility>

namespace n2n {
// Keep the serialized lines, never a transport ticket or project pointer.
// Unknown records remain opaque. Bound even malformed input per project.
class RenderRecord {
    static constexpr size_t width=768;
    static constexpr size_t limit=4*1024*1024;
    std::vector<std::string> lines;
    size_t bytes=0;
    enum class State { empty, unchecked, valid, opaque, overflow };
    State state=State::empty;

    static constexpr std::string_view sourceTag="N2N_RENDER_SOURCE 1 ";
    std::string source;
    static std::vector<std::string> encode(const std::string& data,const std::string& signature) {
        std::uint32_t crc=0xffffffffu;
        auto digit=[](char c){return c<='9'?c-'0':c-'A'+10;};
        for(size_t i=0;i<data.size();i+=2) {
            crc^=(digit(data[i])<<4)|digit(data[i+1]);
            for(int j=0;j<8;++j)crc=(crc>>1)^((crc&1)?0xedb88320u:0u);
        }
        char hash[9];
        std::snprintf(hash,sizeof(hash),"%08X",static_cast<unsigned>(~crc));
        const size_t count=(data.size()+width-1)/width;
        std::vector<std::string> result;
        result.reserve(count+1);
        result.push_back("N2N_RENDER 1 "+std::to_string(data.size()/16)+" "+std::to_string(count)+" "+hash);
        for(size_t i=0;i<count;++i)
            result.push_back("N2N_RENDER_DATA "+std::to_string(i)+" "+data.substr(i*width,width));
        if(!signature.empty())
            result.push_back(std::string(sourceTag)+signature+" "+hash);
        return result;
    }
    bool canonical() {
        if(lines.size()<2 || lines.front().compare(0,13,"N2N_RENDER 1 ")!=0)return false;
        size_t end=lines.size();
        if(std::string_view(lines.back()).substr(0,sourceTag.size())==sourceTag) {
            source=lines.back().substr(sourceTag.size(),16);
            if(!validSource(source))return false;
            --end;
        }
        std::string data;
        for(size_t i=1;i<end;++i) {
            const auto prefix="N2N_RENDER_DATA "+std::to_string(i-1)+" ";
            const auto& line=lines[i];
            if(line.compare(0,prefix.size(),prefix)!=0)return false;
            const auto n=line.size()-prefix.size();
            if(!n || n%16 || n>width || (i+1<end && n!=width))return false;
            data.append(line,prefix.size(),n);
        }
        return BankBridge::validRender(data) && encode(data,source)==lines;
    }
    void check() {
        if(state==State::unchecked)state=canonical()?State::valid:State::opaque;
    }
public:
    static bool validSource(const std::string& s) {
        return s.size()==16 && s.find_first_not_of("0123456789ABCDEF")==std::string::npos;
    }
    // A 2C record lacks a source signature. Only reuse it after independent
    // reconstruction matches every cell except swing and the 32 groove cells.
    std::string restore(const std::string& evidence,bool reconstructed) {
        check();
        if(state!=State::valid)return {};
        if(reconstructed) {
            if(!source.empty() || !BankBridge::validRender(evidence))return {};
        } else if(source.empty() || source!=evidence)return {};
        std::string data;
        const size_t end=lines.size()-(source.empty()?0:1);
        for(size_t i=1;i<end;++i)data.append(lines[i],lines[i].rfind(' ')+1);
        if(reconstructed && (data.size()!=evidence.size() ||
            data.compare(32,96,evidence,32,96)!=0 || data.compare(640,std::string::npos,evidence,640)!=0))
            return {};
        return data;
    }
    static bool matches(std::string_view line) {
        auto tag=line.substr(0,line.find_first_of(" \t"));
        return tag=="N2N_RENDER" || tag=="N2N_RENDER_DATA" || tag=="N2N_RENDER_SOURCE";
    }
    void load(std::string_view line) {
        if(state==State::overflow)return;
        if(line.size()>limit-bytes || lines.size()>=8192) {
            state=State::overflow;
            return;
        }
        bytes+=line.size();
        lines.emplace_back(line);
        state=State::unchecked;
    }
    const std::vector<std::string>& saved() const {return lines;}
    // Only the explicit commit path calls this after validating the frame.
    bool replaceValidated(const std::string& data,const std::string& signature) {
        check();
        if(state==State::opaque || state==State::overflow)return false;
        auto next=encode(data,signature);
        if(next==lines)return false;
        source=signature;
        lines=std::move(next);
        state=State::valid;
        return true;
    }
    std::string describe() {
        check();
        switch(state) {
        case State::empty:return "none";
        case State::valid:return "V1, "+std::to_string(lines.size()-(source.empty()?1:2))+" chunks";
        case State::overflow:return "record exceeds safety limit, truncated";
        default:return "unknown or damaged record preserved";
        }
    }
};
}
