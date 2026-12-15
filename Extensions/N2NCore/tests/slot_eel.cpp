// Execute extracted JSFX registration code in a single-threaded WDL EEL2 VM.
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <fstream>
#include <sstream>
#include "ns-eel-int.h"
#define EEL_ATOMIC_SET_SCOPE(x)
#define EEL_ATOMIC_ENTER
#define EEL_ATOMIC_LEAVE
#include "eel_atomic.h"
void NSEEL_HOSTSTUB_EnterMutex() {}
void NSEEL_HOSTSTUB_LeaveMutex() {}
static NSEEL_VMCTX vm;
static NSEEL_CODEHANDLE compile(const std::string& src,int flags=0){
    auto c=NSEEL_code_compile_ex(vm,src.c_str(),0,flags);
    if(!c){fprintf(stderr,"%s\n",NSEEL_code_getcodeerror(vm));exit(1);}
    return c;
}
static void run(const std::string& src){
    auto c=compile(src);
    NSEEL_code_execute(c);
    NSEEL_code_free(c);
}
static void check(const char *condition){
    run(std::string("passed=(")+condition+");");
    if(!*NSEEL_VM_regvar(vm,"passed")){fprintf(stderr,"FAIL %s\n",condition);exit(1);}
}
static std::string extract(const std::string& text,const char* start,const char* end){
    const auto i=text.find(start), j=text.find(end,i);
    if(i==std::string::npos||j==std::string::npos)exit(2);
    return text.substr(i,j-i);
}
// Feed sampled mouse edges through the JSFX timing and label handlers.
static void test_clicks(const std::string& src,const std::string& id){
    const auto begin=src.find("(section_pair_id == "+id+")");
    const auto arm=src.find("last_tab_clk = section_press; last_tab_idx = "+id+";",begin);
    const auto end=src.find(");",arm);
    if(end==std::string::npos)exit(2);
    const auto edge=compile(extract(src,"// Section click timing:","// End section click timing"));
    const auto hit=compile("function section_play_request(tab,preroll)(requests+=1;target=tab;);"+
        src.substr(begin,end+2-begin));
    run("last_tab_clk=0;requests=0;play_state=0;TOTAL_TABS=128;ui_edit_tab=100;");
    auto press=[&](double time,int tab){
        run("mb=1;p_mb=0;rmb=0;clock="+std::to_string(time)+";gui_t=i="+std::to_string(tab)+";");
        NSEEL_code_execute(edge);
        if(tab>0)NSEEL_code_execute(hit);
    };
    press(20,5);check("mem[100]==5 && requests==0");
    press(20.5,5);check("requests==1 && target==5");
    press(20.6,5);check("requests==1");
    press(21.2,5);check("requests==1");
    press(21.3,4);check("mem[100]==4 && requests==1");
    press(21.4,0);press(21.5,4);check("requests==1");
    press(21.9,4);check("requests==2 && target==4");
    run("play_state=4;");
    press(22,4);press(22.2,4);check("requests==2");
    NSEEL_code_free(hit);
    NSEEL_code_free(edge);
}
// Exercise the real menu dispatch and pattern buffers without a REAPER window.
static void test_ruler(const std::string& src){
    const auto grid=extract(src,"function n2n_grid_edge","    ) : -1;")+"    ) : -1;\n);";
    run(grid+R"(
        errors=0; pitch=5.125;
        loop(12,
            col=0;
            loop(128,
                left=n2n_grid_edge(col,pitch);
                right=left+n2n_grid_span(col,1,pitch);
                errors+=(n2n_grid_pick(left,pitch)!=col);
                errors+=(n2n_grid_pick(right-1,pitch)!=col);
                col+=1;
            );
            pitch+=0.125;
        );
    )");
    check("errors==0");
    const auto helpers=extract(src,"function n2n_copy_pattern","\n);\n\n");
    const auto dispatch=extract(src,"n2n_pat_menu==1","\n        );");
    auto menu=compile(R"(
        function scan_active_tab()(scans+=1);
        function eff_bars(t)(4); function eff_sub(t)(16);
        function eff_hum(t)(0); function eff_swing(t)(0); function eff_half(t)(0);
        function check_tab_population(t)(0); function get_active_fallback(t)(t);
        function n2n_ruler_transpose(c,s,n)(choice=c;first=s;steps=n);
    )"+helpers+"\n);\n"+dispatch);
    run("mem=0; t_e=2; ui_edit_tab=200; mem[200]=2; tab_mute_base=210; mem[212]=1;"
        "vel_stride_tab=8; curr_pat_v_ptr=300; curr_pat_g_ptr=320; curr_pat_l_ptr=340;"
        "copy_tab_v_buf=400; copy_tab_g_buf=420; copy_tab_l_buf=440; st_v=32;"
        "mem[307]=91; mem[327]=1; mem[347]=3; mem[348]=77;");
    auto select=[&](int index){
        *NSEEL_VM_regvar(vm,"n2n_pat_menu")=index;
        NSEEL_code_execute(menu);
    };
    select(0); select(2);
    check("mem[307]==91 && mem[327]==1 && mem[347]==3 && !cp_valid");
    select(1); select(3);
    check("!mem[307] && !mem[327] && !mem[347] && !mem[212] && mem[348]==77");
    select(2);
    check("mem[307]==91 && mem[327]==1 && mem[347]==3 && mem[212]==1 && mem[348]==77");
    select(4);
    if(src.find("function n2n_ruler_transpose")!=std::string::npos)
        check("choice==4 && first==0 && steps==32");
    else check("choice==0");
    NSEEL_code_free(menu);
}
int main(int argc,char** argv) {
    if(argc<2)return 2;
    NSEEL_init();
    EEL_atomic_register();
    for(int i=1;i<argc;++i){
        void *gram=nullptr;
        vm=NSEEL_VM_alloc();
        NSEEL_VM_SetGRAM(vm,&gram);
        std::ifstream f(argv[i]);
        std::ostringstream source;
        source<<f.rdbuf();
        auto init=compile("function time_precise()(clock); function sliderchange(x)(notified+=1); function flush_inventory_to_gmem()(flushes+=1); reg_base=8000000; my_key=431;"+
            extract(source.str(),"// N2N registration v2","// End N2N registration init"),NSEEL_CODE_COMPILE_FLAG_COMMONFUNCS);
        auto block=compile(extract(source.str(),"// N2N registration refresh","// End N2N registration refresh"));
        run("clock=10;slider5=511;gmem[8000511]=11;gmem[8000512]=12;gmem[8000001]=13;");
        NSEEL_code_execute(init);
        check("reg_ready && my_slot==2 && slider5==2 && gmem[8000002]==431");
        run("slider5=1;");
        NSEEL_code_execute(block);
        check("slider5==2 && gmem[8000001]==13 && gmem[8000002]==431");
        run("slider5=5;");
        NSEEL_code_execute(block);
        check("my_slot==5 && gmem[8000002]==0 && gmem[8000005]==431");
        run("gmem[8000005]=999;");
        NSEEL_code_execute(block);
        check("my_slot==6 && gmem[8000005]==999 && gmem[8000006]==431");
        run("i=1;loop(512,gmem[8000000+i]=999;i+=1;);slider5=512;");
        NSEEL_code_execute(init);
        check("!reg_ready && slider5==512 && gmem[8000512]==999");
        run("gmem[8000029]=0;clock=10.5;");
        NSEEL_code_execute(block);
        check("!reg_ready && gmem[8000029]==0");
        run("clock=11.1;");
        NSEEL_code_execute(block);
        check("reg_ready && my_slot==29 && slider5==29 && gmem[8000029]==431 && gmem[8000512]==999");
        NSEEL_code_free(block);
        test_clicks(source.str(),"gui_t");
        if(source.str().find("// --- DRAW SLOTS MODE ---")!=std::string::npos)
            test_clicks(source.str(),"i");
        test_ruler(source.str());
        NSEEL_code_free(init);
        NSEEL_VM_free(vm);
        NSEEL_VM_FreeGRAM(&gram);
        printf("PASS %s\n",argv[i]);
    }
    NSEEL_quit();
}
