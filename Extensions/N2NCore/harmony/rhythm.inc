#include "symbols.inc"
// Shared chart glyphs. All positions are backing pixels relative to the item.
struct RhythmPaint {
  unsigned* bits;
  int row,w,h;
  double offset,z,pps,start;
  double center(const Event& e)const{return round(((e.a+e.b)*.5-start)*pps*256)/256;}
  template<class F> void paint(double x,double y,double width,double height,F sample){
    y-=offset;
    if(!(x<w&&y<h&&x+width>0&&y+height>0))return;
    int right=(int)ceil(fmin(w,x+width)),bottom=(int)ceil(fmin(h,y+height));
    for(int j=(int)fmax(0,y);j<bottom;j++)
      for(int i=(int)fmax(0,x);i<right;i++){
        auto& pixel=bits[(long long)j*row+i];
        pixel=blend(pixel,0xffe5eaf0,sample(i+.5-x,j+.5-y));
      }
  }
  void line(double x,double y,double length,double thick){
    if(length<=0)return;
    paint(x,y,length,thick,[=](double dx,double dy){
      return int(255*fmin(1,fmin(dx+.5,length-dx+.5))*fmin(1,fmin(dy+.5,thick-dy+.5)));
    });
  }
  void icon(int k,double x,double y){
    auto g=notes[k];double scale=z*9/47.;
    paint(x-g.w*scale*.5,y-g.h*scale*.5,g.w*scale,g.h*scale,
          [=](double a,double b){return alphaAt(g,a/scale,b/scale,scale);});
  }
  void number(const char* text,double x,double y,double room){
    Label label;label.set(text);
    double scale=fmin(10*z/60,room/label.width);
    if(scale<.065)return;
    paint(x-label.width*scale*.5,y-40*scale,label.width*scale,80*scale,
          [&](double a,double b){return label.sample(a/scale,b/scale,scale);});
  }
  void draw(const Event* events,int count,int depth){
    double base=(22+depth*10)*z,top=base-16*z;
    auto beams=[&](int i){
      if(i<0||i>=count)return 0;
      const Rhythm& r=events[i].rh;
      return r.present&&!(r.flags&2)&&r.n>=3?r.n-2:0;
    };
    for(int i=0;i<count;i++){
      const Event& e=events[i];const Rhythm& r=e.rh;
      if(!r.present)continue;
      double x=center(e),room=(e.b-e.a)*pps;
      if(r.num){
        // Align the signature with the bar even if this chord was anticipated.
        double mark=(r.meterTime-start)*pps;
        double space=fmin(18*z,(e.b-r.meterTime)*pps*.50);
        if(space>=9*z){
          char text[8];double cx=mark+space*.5+z;
          snprintf(text,sizeof text,"%d",r.num); number(text,cx,base-13*z,space-2*z);
          snprintf(text,sizeof text,"%d",r.den); number(text,cx,base-2*z,space-2*z);
          if(x>mark-6*z&&x<mark+space+5*z)x=mark+space+5*z;
        }
      }
      // Brackets and beams may begin outside a partial redraw.
      for(int j=0;j<depth;j++)if(r.g[j]&1){
        int end=i;
        while(!(events[end].rh.g[j]&2)&&end+1<count&&events[end+1].rh.g[j]&&!(events[end+1].rh.g[j]&1))end++;
        double right=center(events[end]),mid=(x+right)*.5,y=(4+10*j)*z;
        if(right<0||x>w||right-x<10*z)continue;
        char text[12];snprintf(text,sizeof text,"%d",r.g[j]>>2);
        double gap=(r.g[j]>=40?9:5)*z;
        number(text,mid,y+z,right-x);
        if(mid-x>gap+z){
          line(x,y,mid-x-gap,z);line(mid+gap,y,right-mid-gap,z);
          line(x,y,z,3*z);line(right-z,y,z,3*z);
        }
      }
      int levels=beams(i);
      int left=(r.flags&4)?beams(i-1):0;
      int right=i+1<count&&(events[i+1].rh.flags&4)?beams(i+1):0;
      if(levels&&(left||right)){
        double stem=x+2*z;
        for(int k=0;k<levels;k++){
          double y=top+3.4*k*z;
          if(right>k)line(stem,y,center(events[i+1])-x+z,1.9*z);
          else if(left<=k){
            double hook=fmin(5*z,room*.4);
            line(stem-(left?hook:0),y,hook+z,1.9*z);
          }
        }
      }
      if(x< -20*z||x>w+20*z||room<7*z)continue;
      if(r.n<0){
        char text[32]="-";if(r.b)snprintf(text,sizeof text,"%d/%d",r.a,r.b);
        number(text,x,base-7*z,room*.9);continue;
      }
      if(r.flags&2)icon(6+r.n,x,base-7*z);
      else if(levels&&(left||right)){
        icon(13,x,base);line(x+1.6*z,top,1.25*z,16*z);
      }else icon(r.n,x+(r.n>=3?2.4*z:0),base-(r.n?7:0)*z);
      if(r.flags&1)icon(14,x+(r.n>=3&&!left&&!right?8:5)*z,base-(r.flags&2?7:1)*z);
    }
  }
};
