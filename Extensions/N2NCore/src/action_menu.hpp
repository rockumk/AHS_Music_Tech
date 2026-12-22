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
struct Section { Node top,divisions; };
Section userMenu,factoryMenu;
fs::path scripts,personal,factory,legacyUser,legacyFactory,destination;
unsigned generation=0;
int collisions=0,mirrors=0;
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
std::string orderKey(const std::string& name) {return fold(name)+"\n"+name;}
bool safePath(const fs::path& path) {
    auto p=scripts;
    if(!visible(p)) return false;
    for(const auto& part:path.lexically_relative(scripts)) {
        if(part==".." || part==".") return false;
        p/=part;
        if(!visible(p)) return false;
    }
    return p==path;
}
void readDir(Node& node,const fs::path& path,int depth=0,bool divisions=false) {
    if(!visible(path)) return;
    std::error_code ec;
    for(fs::directory_iterator it(path,ec),end;!ec && it!=end;it.increment(ec)) {
        const auto& p=it->path();
        if(!visible(p)) continue;
        std::error_code err;
        if(it->is_directory(err)) {
            if(depth>=24) {++skipped;continue;}
            auto name=p.filename().u8string();
            auto& child=node.folders[orderKey(name)];
            child.label=name;
            readDir(child,p,depth+1);
        } else if(!divisions && it->is_regular_file(err)) {
            auto ext=fold(p.extension().u8string());
            if(ext!=".lua" && ext!=".n2naction") continue;
            auto name=p.stem().u8string();
            auto& item=node.items[orderKey(name)+"\n"+p.generic_u8string()];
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
bool populated(const Node& node) {
    for(const auto& pair:node.items) if(pair.second.id) return true;
    for(const auto& pair:node.folders) if(populated(pair.second)) return true;
    return false;
}
void loadSection(Section& section,const fs::path& base,const fs::path& legacy,bool writable) {
    section={};
    if(safePath(legacy)) readDir(section.top,legacy);
    if(safePath(base/"Top Level")) readDir(section.top,base/"Top Level");
    if(safePath(base/"Divisions")) readDir(section.divisions,base/"Divisions",0,true);
    prepare(section.top,"Top Level",writable);
    for(auto& [key,division]:section.divisions.folders)
        prepare(division,fs::path("Divisions")/fs::u8path(division.label),writable);
}
// Only coalesce exact copies at the same logical location. Keep both
// registered targets available for shortcuts. Never compare on popup display.
bool identical(const fs::path& a,const fs::path& b) {
    std::error_code ec;
    auto size=fs::file_size(a,ec);
    if(ec || size>4*1024*1024 || fs::file_size(b,ec)!=size || ec) return false;
    std::ifstream left(a,std::ios::binary),right(b,std::ios::binary);
    if(!left || !right) return false;
    char x[4096],y[4096];
    while(size) {
        auto count=static_cast<std::streamsize>(std::min<uintmax_t>(size,sizeof(x)));
        if(!left.read(x,count) || !right.read(y,count) || std::memcmp(x,y,count)) return false;
        size-=count;
    }
    return true;
}
void collapseCopies(Node& node,const Node* preferred=nullptr) {
    std::map<std::string,fs::path> seen;
    if(preferred) for(const auto& [key,item]:preferred->items)
        if(item.id) seen[item.file.filename().u8string()]=item.file;
    for(auto& [key,item]:node.items) {
        auto& prior=seen[item.file.filename().u8string()];
        if(!prior.empty() && identical(prior,item.file)) {item.id=0;++mirrors;}
        else if(item.id) prior=item.file;
    }
    for(auto& [key,sub]:node.folders) collapseCopies(sub);
}
void refresh() {
    skipped=collisions=mirrors=0;
    bindings.clear();
    loadSection(factoryMenu,factory,legacyFactory,false);
    loadSection(userMenu,personal,legacyUser,true);
    collapseCopies(userMenu.top);
    collapseCopies(factoryMenu.top,&userMenu.top);
    ++generation;
}
void init() {
    prompt=reinterpret_cast<Prompt>(getApi("PromptForAction"));
    inputs=reinterpret_cast<Inputs>(getApi("GetUserInputs"));
    text=reinterpret_cast<Text>(getApi("kbd_getTextFromCmd"));
    reverseName=reinterpret_cast<Reverse>(getApi("ReverseNamedCommandLookup"));
    lookup=reinterpret_cast<Lookup>(getApi("NamedCommandLookup"));
    scripts=fs::u8path(GetResourcePath())/"Scripts";
    personal=scripts/"Numbers2Notes"/"N2N User Menu Addons";
    factory=scripts/"AHS_Music_Tech"/"Numbers2Notes"/"N2N Factory Menu Addons";
    legacyUser=scripts/"N2N Actions";
    legacyFactory=scripts/"AHS_Music_Tech"/"Scripts"/"N2N Factory Actions";
    refresh();
}
std::string report() {
    return "Personal menus: "+personal.u8string()+"\nFactory menus: "+factory.u8string()+
        "\nAlso reading: "+legacyUser.u8string()+" and "+legacyFactory.u8string()+
        "\nMenu bindings: "+std::to_string(bindings.size())+", skipped: "+std::to_string(skipped)+
        ", duplicate labels: "+std::to_string(collisions)+", identical copies hidden: "+std::to_string(mirrors)+"\n";
}
bool shiftDown() {
#ifdef _WIN32
    return (GetKeyState(VK_SHIFT)&0x8000)!=0;
#else
    return (GetAsyncKeyState(VK_SHIFT)&0x8000)!=0;
#endif
}
// Insert only inside the range bounded by Open Tracks and Key Commands.
// Keep nested menus alive throughout a popup unless its snapshot changed.
struct View {
    unsigned revision;
    bool editing;
    std::vector<int> signature;
};
std::map<HMENU,View> views;
void snapshot(HMENU menu,int from,int end,std::vector<int>& out) {
    for(int i=from;i<end;++i) {
        if(auto sub=GetSubMenu(menu,i)) {
            out.push_back(-2);
            snapshot(sub,0,GetMenuItemCount(sub),out);
            out.push_back(-3);
        } else out.push_back(int(GetMenuItemID(menu,i)));
    }
}
struct Writer {
    HMENU menu;
    int index;
    std::map<std::string,int> labels;
    void line() {append(menu,"",0,nullptr,true,index++);}
    void command(const std::string& name,int id) {
        if(id>0) append(menu,literalLabel(name),id,nullptr,false,index++);
    }
    HMENU submenu(const std::string& name) {
        auto sub=CreatePopupMenu();
        append(menu,literalLabel(name),0,sub,false,index++);
        return sub;
    }
    std::string unique(const std::string& name,const std::string& suffix) {
        if(++labels[fold(name)]==1) return name;
        ++collisions;
        auto base=name+" ("+suffix+")",display=base;
        for(int i=2;labels.count(fold(display));++i) display=base+" "+std::to_string(i);
        labels[fold(display)]=1;
        return display;
    }
    void controls(const Node& node) {
        command("+ Add Action...",node.add);
        command("+ Add Folder...",node.folder);
    }
    void contents(const Node& node,bool editing,bool personalSide) {
        for(const auto& [key,sub]:node.folders) {
            if(!editing && !populated(sub)) continue;
            Writer child{submenu(unique(sub.label,personalSide?"personal":"folder")),0,{}};
            child.contents(sub,editing,personalSide);
            if(editing) {
                if(child.index) child.line();
                child.controls(sub);
            }
        }
        for(const auto& [key,item]:node.items) {
            if(!item.id) continue;
            auto kind=fold(item.file.extension().u8string())==".lua"?"Lua":"action";
            command(unique(item.label,std::string(personalSide?"personal ":"")+kind),item.id);
        }
    }
    void section(const Section& section,bool editing,bool personalSide) {
        auto group=[&](const Node& node) {
            int start=index;
            contents(node,editing,personalSide);
            if(index>start) line();
        };
        group(section.top);
        for(const auto& [key,division]:section.divisions.folders) group(division);
        if(editing) {
            controls(section.top);
            if(!section.divisions.folders.empty()) {
                Writer divisions{submenu("Edit Divisions"),0,{}};
                for(const auto& [key,d]:section.divisions.folders) {
                    Writer target{divisions.submenu(d.label),0,{}};
                    target.controls(d);
                }
            }
            command("Refresh Actions",actions[RefreshActions].id);
            line();
        }
    }
};
void populate(HMENU menu,int at,bool editing) {
    collisions=0;
    Writer out{menu,at,{}};
    out.section(factoryMenu,false,false);
    out.section(userMenu,editing,true);
    View view{generation,editing,{}};
    snapshot(menu,at,out.index,view.signature);
    if(views.size()>128) views.clear();
    views[menu]=std::move(view);
}
void onDisplay(HMENU menu) {
    auto it=views.find(menu);
    bool editing=shiftDown();
    if(it!=views.end() && it->second.revision==generation && it->second.editing==editing) return;
    int n=GetMenuItemCount(menu),start=-1;
    for(int i=0;i+1<n;++i) {
        if(int(GetMenuItemID(menu,i))==actions[RestoreSongPatterns].id) {start=i+2;break;}
    }
    if(start<0) return;
    for(int i=start;i<n;++i) {
        auto keys=GetSubMenu(menu,i);
        if(!keys || int(GetMenuItemID(keys,0))!=actions[BindOpen].id) continue;
        std::vector<int> current;
        snapshot(menu,start,i,current);
        // Some hosts clone menus. Require both anchors and a known layout
        // before touching the copy. Preserve foreign additions in this span.
        if(it!=views.end()) {
            if(current!=it->second.signature) return;
        } else {
            auto source=std::find_if(views.begin(),views.end(),[&](const auto& v) {
                return v.second.signature==current;
            });
            if(source==views.end()) return;
        }
        for(int j=i-1;j>=start;--j) if(!DeleteMenu(menu,j,MF_BYPOSITION)) return;
        populate(menu,start,editing);
        return;
    }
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
    FILE* f=nullptr;
    if(_wfopen_s(&f,path.c_str(),L"wbx")!=0) return false;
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
        auto part=relative.begin();
        if(part==relative.end()) return;
        Node* node=nullptr;
        if(*part=="Top Level") node=&userMenu.top;
        if(*part=="Divisions") node=&userMenu.divisions;
        if(!node) return;
        for(++part;part!=relative.end();++part) {
            auto found=node->folders.find(orderKey(part->u8string()));
            if(found==node->folders.end()) {notifyFailure("That folder is gone. Choose another folder.");return;}
            node=&found->second;
        }
        bool duplicate=false;
        for(const auto& pair:node->folders) duplicate|=fold(pair.second.label)==fold(name);
        for(const auto& pair:node->items) duplicate|=fold(pair.second.label)==fold(name);
        if(duplicate) {
            notifyFailure("That name is already in use. Choose another name.");continue;
        }
        auto dir=scripts;
        std::error_code ec;
        if(!visible(scripts)) {notifyFailure("Check your Scripts folder.");return;}
        for(const auto& component:(personal/relative).lexically_relative(scripts)) {
            dir/=component;
            fs::create_directory(dir,ec);
            if(ec || !visible(dir)) {notifyFailure("Unable to open that folder.");return;}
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
    if(token.size()<sizeof(buf)) while(!token.empty() && (token.back()=='\n' || token.back()=='\r')) token.pop_back();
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
        if(!safePath(item.path) || !isRegular(item.path))
            notifyFailure("This item moved or was removed. Choose Refresh Actions.");
        else if(item.kind==Kind::Link) runLink(item.path);
        else if(!launchPath(item.path)) notifyFailure("REAPER could not open this script.");
        break;
    case Kind::Folder: create(item.path);break;
    case Kind::Add:
        if(!prompt || !inputs || !text || !reverseName || !lookup)
            notifyFailure("The action picker is unavailable. Existing menu items still work.");
        else if(!picking) {destination=item.path;picking=true;prompt(1,0,0);}
        break;
    }
    return true;
}
} // namespace action_menu
