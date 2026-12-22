// JS_SER uses 32-bit floats. Exercise the actual Arp @serialize code in both
// directions without opening a REAPER project or depending on a user profile.
using Payload = std::vector<float>;
static Payload stream;
static size_t cursor;
static bool reading;
static EEL_F NSEEL_CGEN_CALL available(void*, EEL_F*){
    // Live REAPER 7.86 returns 1 both before and after the first scalar.
    return reading ? (cursor<stream.size() ? 1.0 : 0.0) : -1.0;
}
static EEL_F NSEEL_CGEN_CALL scalar_io(void*, EEL_F*, EEL_F* value){
    if(reading) *value=stream.at(cursor++);
    else stream.push_back(float(*value));
    return 1;
}
static EEL_F NSEEL_CGEN_CALL memory_io(void*, EEL_F*, EEL_F* base, EEL_F* count){
    int offset=int(*base), left=int(*count);
    if(reading) left=(std::min)(left,int(stream.size()-cursor));
    while(left>0){
        int span=0;
        auto data=NSEEL_VM_getramptr(vm,offset,&span);
        if(!data || span<=0) std::abort();
        int n=(std::min)(span,left);
        if(reading){
            if(cursor+n>stream.size()) std::abort();
            std::copy_n(stream.data()+cursor,n,data);
            cursor+=n;
        } else {
            const size_t start=stream.size();
            stream.resize(start+n);
            std::transform(data,data+n,stream.begin()+start,[](EEL_F x){return float(x);});
        }
        offset+=n;
        left-=n;
    }
    return *count;
}
static void require_state(bool ok,const char* reason){
    if(!ok){fprintf(stderr,"Arp state failure: %s\n",reason);std::exit(1);}
}
static void test_arp_state(const std::string& src){
    NSEEL_VM_setramsize(vm,24000000);
    run("mem=0;mem_pos=10000;ui_base=9000;FORM_MAX=4096;form_cache=8000000;nb_managed=1;"+
        extract(src,"MAX_ROWS = 128;", "// EXTENSIONS"));
    run("mem_pos=16000000;");
    auto init=compile("function form_refresh()(0); function scan_all_tabs()(scans+=1);"+
        extract(src,"// Arp project state.", "@serialize"),NSEEL_CODE_COMPILE_FLAG_COMMONFUNCS);
    NSEEL_code_execute(init);
    auto code=compile(extract(src,"@serialize","@block").substr(10));
    auto save=[&](bool dense){
        reading=false;stream.clear();
        run(dense ? "arp_write_dense=1;" : "arp_write_dense=0;");
        NSEEL_code_execute(code);
        check("arp_valid");
        return stream;
    };
    auto load=[&](const Payload& bytes,bool valid=true){
        reading=true;stream=bytes;cursor=0;
        NSEEL_code_execute(code);
        check(valid ? "arp_valid" : "!arp_valid");
        if(valid) require_state(cursor==stream.size(),"unconsumed data");
    };
    auto identical=[](const Payload& a,const Payload& b){
        require_state(a.size()==b.size() && !std::memcmp(a.data(),b.data(),a.size()*sizeof(float)),
                      "dense bytes changed");
    };
    const int plane=128*128, bank=plane*128, header=32+13*128;
    const auto blank=save(false);
    require_state(blank.size()==3+128+header+2+128,"empty bank size");
    run("mem[vel_base+1]=0.00000001;mem[vel_base+2]=-0.00000001;"
        "mem[grid_base+vel_stride_tab]=1;mem[step_len_base+128*vel_stride_tab-1]=4;"
        "mem[tab_mute_base+6]=3;mem[half_speed_ov_base+7]=1;mem[row_in_chan_base+3]=-1;"
        "input_filter_mask=123;global_out_mask=8;form_count=1;mem[form_cache+2]=9;");
    const auto dense=save(true), sparse=save(false);
    require_state(sparse.size()==blank.size()+3*plane+3 && sparse[3]==1 &&
                  sparse[4]==2 && sparse[130]==4,"independent plane masks");
    load(blank);
    identical(blank,save(false));
    load(sparse);
    identical(dense,save(true));
    for(auto index : {1,2,3,4,5}){
        auto bad=sparse;
        if(index==1) bad[1]=2;
        if(index==2) bad[2]=4097;
        if(index==3) bad[3]=8;
        if(index==4) bad[4]=1.5f;
        if(index==5) bad.pop_back();
        load(bad,false);
        identical(dense,save(true));
    }
    load({},false);
    load({-24633},false);
    load({-24633,1,0,1},false);
    auto extra=sparse;
    extra.push_back(0);
    load(extra,false);
    auto damaged=dense;
    damaged[header+3*bank+2]=123;
    load(damaged,false);
    damaged.resize(header+3*bank-300);
    load(damaged,false);
    identical(dense,save(true));
    auto full=dense;
    std::fill_n(full.begin()+header,3*bank,0.5f);
    load(full);
    auto all=save(false);
    load(blank);
    load(all);
    identical(full,save(true));
    // Normalize older layouts with explicit defaults, including preset replacement.
    auto legacy=dense;
    legacy.resize(header+3*bank+2);
    auto expected=legacy;
    expected.push_back(24632);
    expected.resize(expected.size()+129,0);
    load(legacy);
    identical(expected,save(true));
    legacy.pop_back();
    legacy.erase(legacy.begin()+32+7*128,legacy.begin()+32+8*128);
    std::fill_n(expected.begin()+32+7*128,128,-1.0f);
    expected[header+3*bank+1]=1;
    load(legacy);
    identical(expected,save(true));
    legacy.pop_back();
    legacy.erase(legacy.begin()+header-256,legacy.begin()+header-128);
    std::fill_n(expected.begin()+header-128,128,0.0f);
    expected[header+3*bank]=32767;
    load(legacy);
    identical(expected,save(true));
    NSEEL_code_free(code);
    NSEEL_code_free(init);
}
