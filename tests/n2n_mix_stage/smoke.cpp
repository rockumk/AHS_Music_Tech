#include "ysfx.h"
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <vector>
#include <algorithm>
static void check(bool x,const char* msg){if(!x){std::fprintf(stderr,"%s\n",msg);std::exit(1);}}
static void logger(intptr_t,ysfx_log_level level,const char* msg){std::fprintf(stderr,"%s: %s\n",ysfx_log_level_string(level),msg);}
int main(int argc,char**argv){
 check(argc==3,"Paths required");
 ysfx_config_u cfg{ysfx_config_new()};ysfx_set_log_reporter(cfg.get(),logger);
 for(int file=1;file<=2;++file){
   ysfx_u fx{ysfx_new(cfg.get())};
   check(ysfx_load_file(fx.get(),argv[file],0),"JSFX load failed");
   check(ysfx_compile(fx.get(),0),"JSFX compile failed");
   if(file==2)continue;
   for(double sr:{44100.,48000.,96000.,192000.}){
     ysfx_set_sample_rate(fx.get(),sr);ysfx_set_block_size(fx.get(),64);
     ysfx_slider_set_value(fx.get(),0,0);ysfx_slider_set_value(fx.get(),3,0);
     ysfx_init(fx.get());
     constexpr int N=65536;
     std::vector<double> l(N),r(N),ol(N),orr(N);
     l[10]=0.25;r[10]=-0.125;
     for(int i=0;i<N;i+=64){const double*in[]={l.data()+i,r.data()+i};double*out[]={ol.data()+i,orr.data()+i};ysfx_process_double(fx.get(),in,out,2,2,64);}
     int delay=int(ysfx_get_pdc_delay(fx.get()));
     check(delay==int(sr*.003+.5)+8,"PDC delay mismatch");
     for(int i=0;i<N;++i){check(std::abs(ol[i]-(i==10+delay?.25:0))<1e-10,"Off L not delayed identity");check(std::abs(orr[i]-(i==10+delay?-.125:0))<1e-10,"Off R not delayed identity");}
     ysfx_slider_set_value(fx.get(),3,1);ysfx_slider_set_value(fx.get(),4,6);
     ysfx_slider_set_value(fx.get(),5,-10);ysfx_slider_set_value(fx.get(),6,100);
     ysfx_slider_set_value(fx.get(),7,1);ysfx_slider_set_value(fx.get(),8,-3);
     ysfx_slider_set_value(fx.get(),9,1);ysfx_slider_set_value(fx.get(),10,-2);
     for(int i=0;i<N;++i){l[i]=.8*std::sin(6.283185307179586*1000*i/sr);r[i]=l[i];}
     for(int i=0;i<N;i+=64){const double*in[]={l.data()+i,r.data()+i};double*out[]={ol.data()+i,orr.data()+i};ysfx_process_double(fx.get(),in,out,2,2,64);}
     double peak=0;for(int i=0;i<N;++i){check(std::isfinite(ol[i])&&std::isfinite(orr[i]),"Nonfinite audio");if(i>N/2){peak=std::max(peak,std::abs(ol[i]));check(std::abs(ol[i]-orr[i])<1e-10,"Stereo linking mismatch");}}
     check(peak<=std::pow(10.,-2./20)+1e-5&&peak>.1,"Limiter steady-state peak guard");
     std::printf("%.0f Hz: PDC %d, processed peak %.5f\n",sr,delay,peak);
   }
 }
}
