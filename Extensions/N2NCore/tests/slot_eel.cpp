// Execute extracted JSFX registration code in a single-threaded WDL EEL2 VM.
#include <cmath>
#include <vector>
#include <cstring>
#include <algorithm>
#include <regex>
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
// Round-trip the sparse tab loops with a memory-backed file in place of REAPER.
static void test_sparse_tabs(const std::string& src){
    const auto save=src.substr(src.find("// SAVING SECTION"));
    const auto reset=extract(src,"t_rst = 0; loop(TOTAL_TABS,", "file_mem(0, ui_base");
    const auto writer=extract(save,"t=0; loop(TOTAL_TABS,", "file_var(0, requested_start_bar)");
    // JSFX file_var writes through its second argument on load.
    const auto reader=std::regex_replace(
        extract(src,"cont_load = 1;", "file_var(0, requested_start_bar)"),
        std::regex(R"(file_var\(0, (\w+)\))"),"$1=read_scalar()");
    auto roundtrip=compile(
        extract(src,"function check_tab_population(", "function scan_active_tab(")+
        extract(src,"function eligible_song_tab(", "function default_tab(")+
        "function default_tab()(26);"+
        extract(src,"function needs_fallback(", "function update_active_row_list(")+R"(
        function file_var(f,x)(mem[pos]=x;pos+=1;);
        function read_scalar() local(x)(x=mem[pos];pos+=1;x;);
        function file_mem(f,base,n)(
            loading ? memcpy(base,pos,n) : memcpy(pos,base,n);
            pos+=n;
        );
        mem=0; TOTAL_TABS=84; vel_stride_row=128; vel_stride_tab=16384;
        bars_ov_base=100; subdiv_ov_base=200; hum_ov_base=300;
        swing_ov_base=400; half_speed_ov_base=500; tab_mute_base=600;
        LOC_TAB_POPULATED=700; LOC_TAB_ROW_EXTENT=800;
        vel_base=1000; grid_base=vel_base+84*16384; step_len_base=grid_base+84*16384;
        last=84*16384-1;
        fallback_base=5000000;
        mem[fallback_base+10]=83; mem[fallback_base+20]=83;
    )"+reset+R"(
        mem[601]=1; mem[102]=3; mem[203]=0; mem[304]=0;
        mem[405]=0; mem[506]=1; mem[607]=2; mem[608]=3;
        mem[grid_base+last]=1; mem[vel_base+last]=91; mem[step_len_base+last]=4;
        i=0; loop(84,check_tab_population(i);i+=1;);
        pos=4300000; loading=0;
    )"+writer+R"(
        saved=pos; pos=4300000; loading=1;
        memset(vel_base,0,3*84*16384);
    )"+reset+reader+R"(
        i=0; loop(84,check_tab_population(i);i+=1;);
    )",NSEEL_CODE_COMPILE_FLAG_COMMONFUNCS);
    NSEEL_code_execute(roundtrip);
    check("pos==saved && saved==4300000+9*(7+3*16384)+1 && mem[4300000]==1");
    check("!should_save_tab(0) && mem[601]==1 && !mem[701]");
    check("mem[102]==3 && mem[203]==0 && mem[304]==0 && mem[405]==0 && mem[506]==1");
    check("!(mem[702] || mem[703] || mem[704] || mem[705] || mem[706])");
    check("mem[607]==2 && mem[707] && mem[608]==3 && mem[708]");
    check("mem[783] && mem[883]==128 && mem[vel_base+last]==91 && mem[step_len_base+last]==4");
    check("get_active_fallback(1)==83 && get_active_fallback(2)==83 && get_active_fallback(7)==7");
    run("mem[601]=0;check_tab_population(1);");
    check("!mem[701] && !should_save_tab(1) && get_active_fallback(1)==83");
    NSEEL_code_free(roundtrip);
}

#include "arp_state.inc"

// Run the production guide functions with synthetic host placement, time and
// drawing counters. EEL2 has no JSFX string table, so substitute string handles.
static void test_arp_population(const std::string& src){
    vm=NSEEL_VM_alloc();
    auto helpers=compile("function time_precise()(clock);function flush_inventory_to_gmem()(0);"+
        extract(src,"function check_tab_population(","// ==="),NSEEL_CODE_COMPILE_FLAG_COMMONFUNCS);
    NSEEL_code_execute(helpers);
    run("TOTAL_TABS=128;vel_stride_tab=16384;grid_base=1024;tab_mute_base=128;LOC_TAB_POPULATED=512;"
        "clock=10;mem[129]=2;mem[130]=1;mem[grid_base+128*16384-1]=1;scan_all_tabs();");
    check("!mem[512] && mem[513] && !mem[514] && mem[639] && last_maint_time==10");
    run("mem[grid_base+128*16384-1]=0;check_tab_population(127);");
    check("!mem[639]");
    NSEEL_code_free(helpers);
    NSEEL_VM_free(vm);
}
// Use the actual row order, widths, rectangle capture and arrow geometry.
static void test_sections(const std::string& src){
    vm=NSEEL_VM_alloc();
    auto fn=[&](const char* name){return extract(src,name,"\n);")+"\n);\n";};
    auto init=extract(src,"function t(id,","function default_tab(")+fn("function default_tab(");
    init=std::regex_replace(init,std::regex("\"[^\"]*\""),"1");
    auto helpers=compile(R"(
        TOTAL_TABS=84;tab_ui_row_base=100;tab_w_base=200;tab_col_r=300;tab_col_g=400;tab_col_b=500;
        tab_mute_base=600;LOC_TAB_POPULATED=700;ui_tab_view_mode=800;mem[800]=1;fallback_base=1000;
    )"+init+extract(src,"// Initialize everything to -1","def_fb(1,")+fn("function needs_fallback(")+
        (src.find("function section_fallback(")!=std::string::npos?fn("function section_fallback("):std::string())+
        fn("function get_active_fallback(")+fn("function get_tab_from_pc(")+fn("function send_tab_trigger("),
        NSEEL_CODE_COMPILE_FLAG_COMMONFUNCS);
    NSEEL_code_execute(helpers);
    run(R"(
        errors=0;row=1;count=0;
        loop(3,
            x=0;i=0;loop(visible_tab_count(row),
                x+=section_gap(row,i);id=visible_tab_at(row,i);
                errors+=(mem[100+id]!=row || mem[3000+id] || mem[200+id]<34);
                mem[3000+id]=1;mem[3200+count]=id;mem[3400+id]=x;
                x+=mem[200+id];i+=1;count+=1;
            );
            errors+=(x!=27*ttabw+special_tab_w);row+=1;
        );
        i=0;loop(4,send_tab_trigger(80+i);
            errors+=(midi_trigger_queued!=15+i || get_tab_from_pc(15+i)!=80+i);i+=1;);
        mem[726]=1;
    )");
    check("!errors");
    check("count==64 && mem[3477]==-ttabw && mem[3401]==0 && mem[227]==2*ttabw && mem[3426]==lead_col && mem[226]==3*lead_col");
    check("mem[3405]==5*ttabw && lead_col==ttabw && mem[3427]==25*ttabw && mem[3432]==mem[3405] && mem[3459]==mem[3405]");
    check("mem[3480]==mem[3417] && mem[3417]==mem[3471] && mem[3401]==mem[3444]");
    check("get_active_fallback(80)==26 && get_active_fallback(77)==77");
    run("mem[701]=1;mem[704]=1;");
    check("get_active_fallback(80)==1 && get_active_fallback(83)==4");
    run("mem[780]=1;");
    check("get_active_fallback(83)==80");
    auto snapshot=extract(src,"// During playback use both ends","\n);")+"\n);";
    run("function resolve_pattern(t)(26);function resolve_requested(t)(26);"
        "play_state=gfx_vis_running=1;gfx_vis_requested=82;gfx_vis_source=80;gfx_requested_tab=5;"+snapshot);
    check("arrow_req==82 && arrow_eff==80");
    auto seed=extract(src,"// Seed the owned slot once","// End section seed");
    run("ui_locked_tab=901;ui_play_prog_tab=902;GM_BASE=7000000;mem[901]=26;mem[902]=77;section_seed=1;"+seed);
    check("gmem[7000001]==26 && gmem[7000002]==77 && !section_seed");
    run("gmem[7000001]=-1;"+seed);
    check("gmem[7000001]==-1");
    run("mem[901]=17;section_seed=1;"+seed);
    check("gmem[7000001]==17");
    run("mem[901]=-1;section_seed=1;"+seed);
    check("gmem[7000001]==-1");
    auto rects=extract(src,"arrow_show && gui_t == arrow_req","is_ed = (gui_t");
    auto geometry=extract(src,"arrow_req_cx = arrow_req_x","arrow_len > 1 ? (");
    run(R"(
        arrow_show=1;u=0;loop(count,v=0;loop(count,
            u!=v ? (
                arrow_req=mem[3200+u];arrow_eff=mem[3200+v];arrow_req_x=arrow_eff_x=-1;
                pass=0;loop(2,
                    gui_t=pass?arrow_eff:arrow_req;draw_x=173+mem[3400+gui_t];draw_y=30*mem[100+gui_t];
                    item_w=mem[200+gui_t];
    )"+rects+R"(
                    pass+=1;
                );
    )"+geometry+R"(
                errors+=(arrow_len<=1 || arrow_req_x<0 || arrow_eff_x<0 ||
                    arrow_x1<arrow_req_x || arrow_x1>arrow_req_x+arrow_req_w ||
                    arrow_y1<arrow_req_y || arrow_y1>arrow_req_y+26 ||
                    arrow_x2<arrow_eff_x || arrow_x2>arrow_eff_x+arrow_eff_w ||
                    arrow_y2<arrow_eff_y || arrow_y2>arrow_eff_y+26);
            );v+=1;);u+=1;);
    )");
    check("!errors");
    NSEEL_code_free(helpers);
    NSEEL_VM_free(vm);
}
static void test_guides(const std::string& src){
    void *gram=nullptr;
    vm=NSEEL_VM_alloc();
    NSEEL_VM_SetGRAM(vm,&gram);
    const std::string stubs=R"(
        FORM_MAX=4096;
        function get_host_placement(a,b)(0);
        function time_precise()(clock);
        function eff_bars(t)(1);
        function eff_half(t)(0);
        function rect(x,y,w,h,r,g,b,a)(h==17||h==5 ? lanes+=1;);
        function gfx_rect(x,y,w,h)(h==17?(blocks+=1;blockwidth=w;):h==5?bassblocks+=1;);
        function gfx_set(a,b,c,d)(0);
        function gfx_setfont(a,b,c,d)(0);
        function gfx_measurestr(a,b,c)(0);
        function gfx_drawstr(s)(0);
        function get_menu_item(s,i,o)(0);
        function strcpy(o,s)(0);
        function strcat(o,s)(0);
    )";
    auto body=extract(src,"function get_tab_from_pc(","\n);")+"\n);\n"+
        extract(src,"function form_find(","\n);")+"\n);\n"+
        extract(src,"function guide_heard(","\n);")+"\n);\n"+
        extract(src,"function guide_mark(","function tip_draw()");
    body=std::regex_replace(body,std::regex("\"[^\"]*\"|#guide_[a-z]+"),"1");
    auto helpers=compile(stubs+body,NSEEL_CODE_COMPILE_FLAG_COMMONFUNCS);
    NSEEL_code_execute(helpers);
    run(R"(
        reg_ready=1;my_slot=1;my_key=42;reg_base=8000000;gmem[8000001]=42;
        nb_kind=3;nb_managed=nb_ok=1;nb_owner=123;form_count=2;form_rev=-1;
        form_cache=512;mem[512]=0;mem[513]=8;mem[514]=5;mem[515]=8;mem[516]=16;mem[517]=5;
        gmem[6020000]=2;gmem[6020001]=10;gmem[6020002]=123;gmem[6020003]=4;
        gmem[6020004]=1;gmem[6020008]=42;gmem[6020009]=3;gmem[6020014]=1;
        FORM_BASE=6000000;gmem[6000001]=8;gmem[6000011]=42;
        clock=10;guide_prepare();
    )");
    check("guide_ok && !guide_dim(5) && !guide_dim(13) && guide_dim(1) && !guide_dim(26)");
    run("guide_heard(1);");
    check("!guide_dim(1)");
    run("play_state=1;beat_position=13;guide_show=guide_window(5);");
    check("guide_show && guide_start==12 && guide_stop==16");
    run("play_state=0;guide_show=guide_window(5);i=0;loop(4,gmem[6025000+6*i]=i;gmem[6025001+6*i]=i+1;i+=1;);guide_draw(100,400,10,80);");
    check("guide_start==0 && guide_stop==4 && blocks==4 && bassblocks==4 && blockwidth==99");
    run("blocks=bassblocks=0;guide_events=1;gmem[6025001]=4;guide_draw(100,400,10,80);");
    check("blocks==1 && bassblocks==1 && blockwidth==399");
    run("mem[517]=6;play_state=1;beat_position=13;guide_show=guide_window(6);");
    check("guide_show && guide_start==12 && guide_stop==16");
    run("play_state=0;guide_show=guide_window(6);");
    check("guide_show && guide_start==8 && guide_stop==12");
    run("guide_show=guide_window(26);");
    check("guide_show && guide_start==12");
    run("mem[514]=77;beat_position=0;guide_show=guide_window(26);");
    check("guide_show && guide_start==8");
    run("guide_show=guide_window(7);");
    check("!guide_show");
    run("play_state=1;beat_position=10;midi_form_override=1;ui_play_prog_tab=30;mem[30]=7;guide_show=guide_window(7);");
    check("guide_show && guide_start==8 && guide_stop==12");
    run("blocks=bassblocks=0;guide_events=3;gmem[6025006]=4;gmem[6025007]=8;gmem[6025012]=8;gmem[6025013]=12;guide_draw(100,400,10,80);");
    check("blocks==1 && bassblocks==1 && blockwidth==399");
    run("clock=40;guide_prepare();guide_show=guide_window(7);");
    check("guide_ok && guide_hold && guide_show && guide_dim(17)");
    run("nb_managed=0;form_rev=8;guide_prepare();");
    check("guide_ok && guide_hold && guide_dim(17) && !guide_dim(6) && !guide_dim(77)");
    run("gmem[6020000]=3;guide_prepare();");
    check("!guide_ok && guide_dim(17)");
    run("nb_managed=1;form_rev=-1;gmem[6020000]=2;clock=10;guide_prepare();clock=40;");
    run("gmem[6020010]=1;guide_prepare();guide_show=guide_window(7);lanes=blocks=bassblocks=0;guide_draw(100,400,10,80);");
    check("!guide_ok && !guide_dim(17) && !guide_show && lanes==2 && !blocks && !bassblocks");
    run("gmem[6020010]=0;guide_prepare();");
    check("!guide_ok");
    run("clock=10;guide_prepare();");
    check("guide_ok && !guide_hold && guide_lost_reason==1");
    run("clock=20;gmem[6020001]=-1;guide_prepare();");
    check("!guide_ok");
    run("clock=10;gmem[6020001]=10;guide_prepare();");
    check("guide_ok");
    run("clock=20;gmem[6020000]=4;guide_prepare();");
    check("!guide_ok");
    run("clock=10;guide_prepare();nb_owner=456;guide_prepare();");
    check("!guide_ok && !guide_dim(17)");
    run("nb_owner=123;clock=12;guide_prepare();");
    check("!guide_ok");
    NSEEL_code_free(helpers);
    NSEEL_VM_free(vm);
    NSEEL_VM_FreeGRAM(&gram);
}
static void test_step_seams(const std::string& src){
    if(src.find("step_seam=mem_pos")==std::string::npos) return;
    vm=NSEEL_VM_alloc();
    const std::string stubs=R"(
        function eff_bars(t)(1);
        function eff_sub(t)(8);
        function get_palette_values(i)(0);
        function gfx_set(a,b,c,d)(0);
        function gfx_line(a,b,c,d)(0);
        function gfx_rect(x,y,w,h)(h>1 ? (hits+=1;left=x;width=w;height=h;););
    )";
    auto helpers=compile(stubs+extract(src,"function n2n_grid_edge","function n2n_grid_pick"),NSEEL_CODE_COMPILE_FLAG_COMMONFUNCS);
    NSEEL_code_execute(helpers);
    run(R"(
        slider14=1;step_extent=3;step_seam=100;mem[100]=mem[102]=-1;mem[101]=1;
        visible_rows=2;row_h=15;st_v=16;gx_w=240;vel_stride_row=16;
        is_ghosting=1;fb_tab=5;fb_pat_g_ptr=200;fb_pat_l_ptr=300;curr_pat_g_ptr=400;curr_pat_l_ptr=500;
        mem[218]=1;mem[318]=2;
    )");
    auto draw=extract(src,"// Paint accidental notes","// Octave landmarks");
    run(draw);
    check("hits==1 && left==70 && width==40 && height==5");
    run("hits=0;is_ghosting=0;mem[418]=1;");
    run(draw);
    check("hits==1 && left==30 && width==14 && height==12");
    NSEEL_code_free(helpers);
    NSEEL_VM_free(vm);
}
int main(int argc,char** argv) {
    if(argc<2)return 2;
    NSEEL_init();
    EEL_atomic_register();
    NSEEL_addfunc_retval("file_avail",1,NSEEL_PProc_THIS,&available);
    NSEEL_addfunc_retval("file_var",2,NSEEL_PProc_THIS,&scalar_io);
    NSEEL_addfunc_retval("file_mem",3,NSEEL_PProc_THIS,&memory_io);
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
        if(std::string(argv[i]).find("N2N Arp.jsfx")==std::string::npos) test_sparse_tabs(source.str());
        else test_arp_state(source.str());
        NSEEL_code_free(init);
        NSEEL_VM_free(vm);
        NSEEL_VM_FreeGRAM(&gram);
        if(source.str().find("function arp_plane_mask(")!=std::string::npos) test_arp_population(source.str());
        test_sections(source.str());
        test_guides(source.str());
        test_step_seams(source.str());
        printf("PASS %s\n",argv[i]);
    }
    NSEEL_quit();
}
