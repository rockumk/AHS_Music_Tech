// Independent read path. Never acquire a transport grant or touch playback mailboxes.
namespace queries {
const char* version() { return "0.4.0-rc.1"; }
const char* capabilities() {
    if(!loadHook || !projectInLoad || !dirtyDraft) return "colors-v1,sequencers-v1";
    return "context-v1,render-pages-v1,harmony-v1,sections-v1,timing-v1,colors-v1,sequencers-v1,chart-history-v1";
}
const char* context() {
    static std::string result;
    if(!apiDraftContext()) return "";
    const auto s=sessions.token;
    const auto i=drafts.find(EnumProjects(-1,nullptr,0));
    const auto* d=i==drafts.end()?nullptr:&i->second;
    result=std::to_string(s)+"/"+std::to_string(sessions.activation)+"/"+
        std::to_string(d?d->revision:0)+"/"+std::to_string(playbackBanks.revision(s))+"/"+
        std::to_string(playbackBanks.fingerprint(s))+"/"+(d && !d->lines.empty()?"1":"0");
    return result.c_str();
}
const char* page(int number) {
    static std::string result;
    if(number<0 || number>=128 || !apiDraftContext()) return "";
    result=playbackBanks.pageText(sessions.token,static_cast<size_t>(number)*32768,32768);
    return result.c_str();
}
template<const char* (*F)()> void* stringResult(void**,int n) {
    return const_cast<char*>(n==0?F():"");
}
void* pageArgs(void** a,int n) {
    return const_cast<char*>(n==1?page(static_cast<int>(reinterpret_cast<INT_PTR>(a[0]))):"");
}
void bindings(bool add) {
    auto bind=[&](const char* name,auto fn,auto args,const char* def) {
        std::string prefix=add?"":"-";
        reg((prefix+"API_"+name).c_str(),reinterpret_cast<void*>(fn));
        reg((prefix+"APIdef_"+name).c_str(),const_cast<char*>(def));
        reg((prefix+"APIvararg_"+name).c_str(),reinterpret_cast<void*>(args));
    };
    bind("N2N_GetVersion",version,stringResult<version>,"const char*\0\0\0Core development version.");
    bind("N2N_GetCapabilities",capabilities,stringResult<capabilities>,"const char*\0\0\0Supported query protocols.");
    bind("N2N_QueryContextV1",context,stringResult<context>,"const char*\0\0\0Session/activation/draft/render/fingerprint/draft-present.");
    bind("N2N_ReadRenderPageV1",page,pageArgs,"const char*\0int\0page\0Zero-based read-only page of active validated render.");
}
}
