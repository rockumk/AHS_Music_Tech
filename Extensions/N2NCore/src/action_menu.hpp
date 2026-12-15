// Included inside Core's private namespace, after the native menu helpers.
namespace action_menu {
enum class Kind { Script, Link, Add, Folder };
struct Binding { Kind kind; fs::path path; };
struct Node {
    std::string label;
    fs::path file;
    std::map<std::string,Node> folders,items;
    int id=0,add=0,folder=0;
};
Node tree, bundled;
bool customizing=false, dirty=false;
fs::path personal, factory, destination;
std::map<int,Binding> bindings;
std::map<std::string,int> ids;
bool picking=false;
int skipped=0;
using Prompt=int(*)(int,int,int);
using Inputs=bool(*)(const char*,int,const char*,char*,int);
using Text=const char*(*)(int,KbdSectionInfo*);
using Reverse=const char*(*)(int);
using Lookup=int(*)(const char*);
Prompt prompt=nullptr;
Inputs inputs=nullptr;
Text text=nullptr;
Reverse reverseName=nullptr;
Lookup lookup=nullptr;

std::string fold(std::string s) {
    for(auto& c:s) if(c>='A' && c<='Z') c+='a'-'A';
    return s;
}
bool visible(const fs::path& p) {
    std::error_code ec;
    auto name=p.filename().u8string();
    if(name.empty() || name.front()=='.' || fs::is_symlink(p,ec) || ec) return false;
#ifdef _WIN32
    auto a=GetFileAttributesW(p.c_str());
    if(a==INVALID_FILE_ATTRIBUTES || (a&(FILE_ATTRIBUTE_REPARSE_POINT|FILE_ATTRIBUTE_HIDDEN))) return false;
#endif
    return true;
}
void readDir(Node& node,const fs::path& path,int depth=0) {
    if(!visible(path)) return;
    std::error_code ec;
    for(fs::directory_iterator it(path,ec),end;!ec && it!=end;it.increment(ec)) {
        const auto& p=it->path();
        if(!visible(p)) continue;
        std::error_code err;
        if(it->is_directory(err)) {
            if(depth>=24) {++skipped;continue;}
            auto name=p.filename().u8string();
            auto& child=node.folders[fold(name)];
            child.label=name;
            readDir(child,p,depth+1);
        } else if(it->is_regular_file(err)) {
            auto ext=fold(p.extension().u8string());
            if(ext!=".lua" && ext!=".n2naction") continue;
            auto name=p.stem().u8string();
            auto& item=node.items[fold(name)];
            item.label=name;
            item.file=p;
        }
    }
    if(ec) ++skipped;
}
// Keep each command tied to one target even when a refresh changes sort order.
int bindItem(Kind kind,const fs::path& path) {
    auto key=std::to_string(int(kind))+"/"+path.generic_u8string();
    auto& id=ids[key];
    if(!id) {
        uint64_t hash=14695981039346656037ULL;
        for(unsigned char c:key) hash=(hash^c)*1099511628211ULL;
        auto name="N2NCOREMenu"+std::to_string(hash);
        int cmd=reg("command_id",name.data());
        if(cmd<=0 || cmd>65535) {++skipped;return 0;}
        id=cmd;
    }
    bindings[id]={kind,path};
    return id;
}
void prepare(Node& node,const fs::path& relative,bool writable) {
    if(writable) {
        node.add=bindItem(Kind::Add,relative);
        node.folder=bindItem(Kind::Folder,relative);
    }
    for(auto& [key,sub]:node.folders) prepare(sub,relative/fs::u8path(sub.label),writable);
    for(auto& [key,item]:node.items)
        item.id=bindItem(fold(item.file.extension().u8string())==".lua"?Kind::Script:Kind::Link,item.file);
}
void refresh() {
    skipped=0;
    tree={};bindings.clear();
    dirty=true;
    readDir(tree,personal);
    prepare(tree,{},true);
    prepare(bundled,{},false);
}
void init() {
    prompt=reinterpret_cast<Prompt>(getApi("PromptForAction"));
    inputs=reinterpret_cast<Inputs>(getApi("GetUserInputs"));
    text=reinterpret_cast<Text>(getApi("kbd_getTextFromCmd"));
    reverseName=reinterpret_cast<Reverse>(getApi("ReverseNamedCommandLookup"));
    lookup=reinterpret_cast<Lookup>(getApi("NamedCommandLookup"));
    auto scripts=fs::u8path(GetResourcePath())/"Scripts";
    personal=scripts/"N2N Actions";
    factory=scripts/"AHS_Music_Tech"/"Scripts"/"N2N Factory Actions";
    // Package menus are fixed for this load. Never rewrite the host's parent menu.
    customizing=false;
    bundled={};
    readDir(bundled,factory);
    std::error_code ec;
    fs::create_directories(personal,ec);
    refresh();
}
std::string report() {
    return "N2N Actions: "+personal.u8string()+"\nFactory: "+factory.u8string()+
        "\nMenu commands: "+std::to_string(bindings.size())+", skipped: "+std::to_string(skipped)+"\n";
}
void render(HMENU menu,const Node& node,bool editing) {
    for(auto& [key,sub]:node.folders) render(appendSub(menu,literalLabel(sub.label)),sub,editing);
    for(auto& [key,item]:node.items) append(menu,literalLabel(item.label),item.id);
    if(&node==&tree) {
        if(GetMenuItemCount(menu)) append(menu,"",0,nullptr,true);
        appendAction(menu,"Refresh Actions",RefreshActions);
        appendAction(menu,"Customize Actions",CustomizeActions);
    }
    if(editing) {
        if(GetMenuItemCount(menu)) append(menu,"",0,nullptr,true);
        append(menu,"+ Add Action...",node.add);
        append(menu,"+ Add Folder...",node.folder);
    } else if(!GetMenuItemCount(menu)) append(menu,"(Empty)");
}
void renderFactory(HMENU root) {
    if(bundled.folders.empty() && bundled.items.empty()) return;
    render(root,bundled,false);
    append(root,"",0,nullptr,true);
}
// Leave customized menus alone if another extension inserted an entry.
bool owned(HMENU menu) {
    for(int i=0;i<GetMenuItemCount(menu);++i) {
        if(auto sub=GetSubMenu(menu,i)) {
            if(!owned(sub)) return false;
        } else {
            int cmd=int(GetMenuItemID(menu,i));
            if(cmd<=0 || cmd==actions[RefreshActions].id || cmd==actions[CustomizeActions].id) continue;
            if(std::none_of(ids.begin(),ids.end(),[cmd](const auto& p){return p.second==cmd;}))
                return false;
        }
    }
    return true;
}
bool shiftDown() {
#ifdef _WIN32
    return (GetKeyState(VK_SHIFT)&0x8000)!=0;
#else
    return (GetAsyncKeyState(VK_SHIFT)&0x8000)!=0;
#endif
}
void onDisplay(HMENU menu) {
    int n=GetMenuItemCount(menu);
    if(n<2) return;
    bool showing=n>=5 && tree.folder && int(GetMenuItemID(menu,n-1))==tree.folder &&
        int(GetMenuItemID(menu,n-2))==tree.add;
    int toggle=n-(showing?4:1);
    if(int(GetMenuItemID(menu,toggle))!=actions[CustomizeActions].id ||
       int(GetMenuItemID(menu,toggle-1))!=actions[RefreshActions].id) return;
    bool editing=customizing || shiftDown();
    if((dirty || showing!=editing) && owned(menu)) {
        for(int i=n-1;i>=0;--i) if(!DeleteMenu(menu,i,MF_BYPOSITION)) return;
        render(menu,tree,editing);
        dirty=false;
        toggle=GetMenuItemCount(menu)-(editing?4:1);
    }
    // A temporary Shift reveal must not imply the session toggle is on.
    if(toggle>=0) CheckMenuItem(menu,toggle,MF_BYPOSITION|(customizing?MF_CHECKED:MF_UNCHECKED));
}

bool validTitle(const std::string& name) {
    if(name.empty() || name.front()=='.' || name.back()=='.' || name.back()==' ' ||
       name.find_first_of("\\/:*?\"<>|")!=std::string::npos) return false;
    for(unsigned char c:name) if(c<32) return false;
    auto stem=fold(name.substr(0,name.find('.')));
    if(stem=="con" || stem=="prn" || stem=="aux" || stem=="nul") return false;
    return !(stem.size()==4 && (stem.substr(0,3)=="com" || stem.substr(0,3)=="lpt") &&
             stem[3]>='0' && stem[3]<='9');
}
bool writeLink(const fs::path& path,const std::string& command) {
#ifdef _WIN32
    auto f=_wfopen(path.c_str(),L"wbx");
#else
    auto f=std::fopen(path.c_str(),"wbx");
#endif
    if(!f) return false;
    bool ok=std::fwrite(command.data(),1,command.size(),f)==command.size();
    return std::fclose(f)==0 && ok;
}
void create(fs::path relative,std::string title={},std::string command={}) {
    bool folder=command.empty();
    if(!inputs) {notifyFailure("This version of REAPER cannot name menu items.");return;}
    for(auto& c:title) if(std::strchr("\\/:*?\"<>|",c) || (unsigned char)c<32) c='-';
    char buf[1024]{};
    if(title.size()<sizeof(buf)) std::memcpy(buf,title.data(),title.size());
    while(inputs(folder?"Add Folder":"Add Action",1,folder?"Folder name,extrawidth=160":"Menu title,extrawidth=160,separator=|",buf,sizeof(buf))) {
        std::string name=buf;
        if(!validTitle(name)) {notifyFailure("Please use a simple file name.");continue;}
        // Recheck the personal folder after the dialog.
        refresh();
        auto dir=personal;
        auto* node=&tree;
        std::error_code ec;
        if(!visible(dir)) {notifyFailure("Check your N2N Actions folder.");return;}
        for(const auto& part:relative) {
            auto found=node->folders.find(fold(part.u8string()));
            if(found==node->folders.end()) {notifyFailure("That folder is gone. Choose another folder.");return;}
            node=&found->second;
            dir/=part;
            fs::create_directory(dir,ec);
            if(ec || !visible(dir)) break;
        }
        if(ec || !visible(dir)) {notifyFailure("Unable to open that folder.");return;}
        if(node->items.count(fold(name)) || node->folders.count(fold(name))) {
            notifyFailure("That name is already in use. Choose another name.");continue;
        }
        auto path=dir/fs::u8path(name+(folder?"":".n2naction"));
        if(folder?fs::create_directory(path,ec):writeLink(path,command)) {refresh();return;}
        notifyFailure("Could not save the item. Check the folder and name.");return;
    }
}
void finish() {
    if(picking) {picking=false;prompt(-1,0,0);}
}
const char* description(int id) {
    auto section=SectionFromUniqueID(0);
    return text && section && id>0 && !bindings.count(id)?text(id,section):nullptr;
}
void poll() {
    if(!picking) return;
    int cmd=prompt(0,0,0);
    if(!cmd) return;
    auto relative=destination;
    finish();
    if(cmd<0) return;
    auto label=description(cmd);
    if(!label || !*label) {notifyFailure("Choose an action from the Main list.");return;}
    std::string title=label;
    auto named=reverseName(cmd);
    std::string token=named?"_"+std::string(named):std::to_string(cmd);
    if(named && lookup(token.c_str())!=cmd) {notifyFailure("REAPER could not find that action.");return;}
    create(relative,title,token);
}
void runLink(const fs::path& path) {
    std::ifstream in(path,std::ios::binary);
    char buf[512]{};
    in.read(buf,sizeof(buf));
    std::string token(buf,size_t(in.gcount()));
    int cmd=0;
    if(!token.empty() && token.size()<sizeof(buf) && token.find('\0')==std::string::npos) {
        if(token.front()=='_' && lookup) cmd=lookup(token.c_str());
        else if(token.size()<=5 && token.find_first_not_of("0123456789")==std::string::npos && reverseName) {
            int native=std::atoi(token.c_str());
            if(native>0 && native<=65535 && !reverseName(native)) cmd=native;
        }
    }
    auto label=description(cmd);
    if(label && *label) Main_OnCommand(cmd,0);
    else notifyFailure("This action is unavailable. Check the REAPER Actions list.");
}
bool handle(int id) {
    auto found=bindings.find(id);
    if(found==bindings.end()) return false;
    auto item=found->second; // A nested dialog can refresh the inventory.
    switch(item.kind) {
    case Kind::Script:
    case Kind::Link:
        if(!visible(item.path) || !isRegular(item.path))
            notifyFailure("This item moved or was removed. Choose Refresh Actions.");
        else if(item.kind==Kind::Link) runLink(item.path);
        else if(!launchPath(item.path)) notifyFailure("REAPER could not open this script.");
        break;
    case Kind::Folder: create(item.path);break;
    case Kind::Add:
        if(!prompt || !inputs || !text || !reverseName || !lookup)
            notifyFailure("The action picker is unavailable. You can still add Lua files to N2N Actions.");
        else if(!picking) {destination=item.path;picking=true;prompt(1,0,0);}
        break;
    }
    return true;
}
} // namespace action_menu
