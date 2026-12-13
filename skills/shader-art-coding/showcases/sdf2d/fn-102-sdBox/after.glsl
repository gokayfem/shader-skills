// HEADROOM   /   vacuum fluorescent stereo bridge
// @render time=0.38
const float PITCH=27.;
const float DRIVE=1.0;
const float GLASS=.85;
float aa;
float cover(float d){ return 1.-smoothstep(-aa,aa,d); }
float bell(float x){return exp(-x*x);}
float rim(float d,float w){return bell(d/w);}
float windowD(vec2 p){return sdBox(p,vec2(356,120))-11.;}

// Recorded phrase substitute. The second channel shares the bass envelope.
float level(float a,float s){
    return 16.+DRIVE*(4.*sin(2.*a+.22*s)+2.8*sin(5.*a+.65*s)+1.8*cos(9.*a+s));
}
float digit(vec2 p,int n){
    int bits=int[10](63,6,91,79,102,109,125,7,127,111)[n];
    vec2 q=abs(p);
    float d=100.;
    if((bits&1)!=0)d=min(d,sdBox(p-vec2(0,6),vec2(3.5,1)));
    if((bits&8)!=0)d=min(d,sdBox(p+vec2(0,6),vec2(3.5,1)));
    if((bits&64)!=0)d=min(d,sdBox(p,vec2(3.5,1)));
    if((bits&(p.y>0.?2:4))!=0)d=min(d,sdBox(vec2(p.x-3.5,q.y-3.),vec2(1,3.)));
    if((bits&(p.y>0.?32:16))!=0)d=min(d,sdBox(vec2(p.x+3.5,q.y-3.),vec2(1,3.)));
    return d;
}
float scaleInk(vec2 p){
    float d=200.;
    if(abs(p.y)<14.){
        for(int k=0;k<9;k++){
            float idx=float(int[9](0,4,8,12,14,16,18,20,22)[k]);
            int v=int[9](-40,-30,-20,-10,-6,-3,0,3,6)[k];
            vec2 q=p-vec2((idx-11.5)*PITCH,0);
            if(abs(q.x)>23.)continue;
            if(v!=0){
                vec2 a=q+vec2(v<=-10?12.:6.,0.);
                d=min(d,sdBox(a,vec2(3.4,1)));
                if(v>0)d=min(d,sdBox(a,vec2(1,3.4)));
                q.x-=5.;
            }
            if(v<=-10){d=min(d,digit(q+vec2(5.5,0),abs(v)/10)); q.x-=5.5;}
            d=min(d,digit(q,abs(v)%10));
        }
    }
    vec2 u=vec2(p.x+341.,p.y-sign(p.y)*59.);
    d=min(d,sdBox(u+vec2(5,0),vec2(1.55,10)));
    if(p.y>0.) d=min(d,sdBox(u+vec2(0,8.5),vec2(6,1.5)));
    else{
        if(u.x>=0.) d=min(d,abs(length(vec2(u.x,u.y-4.5))-4.5)-1.5);
        d=min(d,sdBox(vec2(u.x+2.5,abs(u.y-4.5)-4.5),vec2(2.6,1.5)));
        d=min(d,sdSegment(u,vec2(-1,0),vec2(6,-9))-1.5);
    }
    return cover(d);
}
vec3 phosphor(vec2 p,float a){
    vec3 c=vec3(.003,.006,.008);
    for(int row=0;row<2;row++){
        float s=row==0?1.:-1.;
        float h=level(a,s);
        float peak=h;
        // Finite decaying peak memory, evaluated across the loop boundary.
        for(int j=1;j<=24;j++){
            float age=.05*float(j);
            peak=max(peak,level(a-age,s)-12.*age*age);
        }
        peak=min(23.,peak);
        for(int k=0;k<24;k++){
            float i=float(k);
            vec2 q=p-vec2((i-11.5)*PITCH,59.*s);
            if(abs(q.x)>150.)continue;
            float d=sdBox(q,vec2(9.3,29.));
            vec3 tint=k<16?vec3(.036,1.,.67):k<18?vec3(1.,.53,.055):vec3(1.,.046,.011);
            float on=smoothstep(i-.55,i+.55,h);
            float hold=1.-smoothstep(.25,.75,abs(peak-i));
            float power=max(on,.78*hold);
            c+=tint*power*(.38*exp(-abs(d)/3.)+.032*exp(-max(d,0.)/18.));
            if(abs(q.x)>13.5)continue;
            float screen=1.-.16*bell(sin(q.y*.93)*2.)-.12*bell(sin(q.x*.91)*2.);
            float grit=valueNoise(p*.71);
            c+=cover(d-1.)*vec3(.012,.014,.016);
            c+=cover(d)*tint*(.013+power*screen*(1.1+grit*.87+1.85*rim(q.x,5.)*rim(q.y,27.)));
            c+=tint*power*.11*rim(q.y+s*36.,2.)*cover(abs(q.x)-8.);
            c+=vec3(.56,.64,.63)*cover(sdBox(vec2(q.x,q.y*s+37.),vec2(k%2==0?1.:.65,k%2==0?4.:2.)));
        }
    }
    c+=scaleInk(p)*mix(vec3(.64,.71,.7),vec3(.97,.14,.036),step(151.,p.x));
    return c;
}
// Narrow directional cuts in the anodizing, with discontinuous lengths.
float cuts(vec2 p){
    vec2 id=floor(p/vec2(84,3));
    vec2 q=mod(p,vec2(84,3))-vec2(42,1.5);
    vec2 r=hash22(id);
    return bell(q.x/(3.+18.*r.y))*bell((q.y+r.x-.5)/.47)*smoothstep(.74,.99,r.x);
}
vec3 screw(vec3 plate,vec2 q,float angle){
    float r=length(q);
    float ca=cos(angle),sa=sin(angle);
    vec2 u=mat2(ca,sa,-sa,ca)*q;
    vec2 l=vec2(-.5,.86);
    float h=dot(q,l)/max(r,.1);
    vec3 steel=vec3(.79,.85,.89);
    float rings=.8+.2*valueNoise(vec2(r*1.6,0.));
    vec3 c=steel*(.018+.47*pow(max(-h,0.),4.));
    c*=smoothstep(12.,17.,r);
    c+=steel*.76*rim(r-17.,.65);
    c=mix(c,vec3(.004),cover(r-13.5));
    vec3 head=steel*(.075+.07*h+1.55*bell((dot(q,l)-5.)/2.4)+.42*bell((dot(q,l)+6.)/1.5))*rings;
    head+=steel*rim(r-10.5,.85)*(.52+.5*h);
    float slot=sdBox(u,vec2(9.,1.75));
    head=mix(head,steel*(.009+.22*rim(u.y+1.6,.54)),cover(slot));
    c=mix(c,head,cover(r-11.4));
    return mix(plate,c,cover(r-18.));
}
vec3 bridge(vec2 p,float t){
    float d=windowD(p);
    float light=.074+1.46*bell((p.x+.41*p.y+212.)/120.)+.55*bell((p.x-340.)/74.);
    light+=.31*bell((p.x+.35*p.y+47.)/28.);
    float grain=.36*valueNoise(p*vec2(.006,.69))+.39*valueNoise(p*vec2(.034,1.3))+.25*valueNoise(p*.43);
    vec3 alloy=mix(vec3(.91,.69,.43),vec3(.62,.74,.84),smoothstep(-260.,180.,p.x));
    vec3 plate=alloy*light*(.26+.88*grain);
    plate+=alloy*light*(cuts(p)+.4*cuts(p*mat2(.91,.414,-.414,.91)));
    float y=abs(p.y);
    // Milled trim and ventilation slots above and below the bridge.
    plate*=1.-.88*smoothstep(174.,178.,y);
    plate+=alloy*light*1.7*rim(y-173.,1.);
    plate*=1.-.88*rim(y-182.,3.);
    vec2 vent=vec2(mod(p.x+16.,32.)-16.,y-225.);
    float vd=sdBox(vent,vec2(7,22))-3.;
    float back=sdBox(vent+vec2(3.,-6.*sign(p.y)),vec2(7,22))-3.;
    plate=mix(plate,alloy*(.008+.09*light*grain)*(.9-.86*cover(back)),cover(vd));
    plate+=alloy*light*.42*rim(vd,.85)*smoothstep(-5.,8.,-vent.y*sign(p.y)-vent.x);
    vec2 q=p-sign(p)*vec2(413.,105.);
    if(length(q)<20.)plate=screw(plate,q,1.4*sign(p.y)+.6*sign(p.x));
    // Raised black enamel lip, contact shadow and cut edge.
    float shadowD=windowD(p+vec2(-4,8));
    plate*=1.-.86*(1.-smoothstep(13.,31.,shadowD));
    plate+=alloy*light*rim(d-22.,.96);
    vec2 n=normalize(vec2(windowD(p+vec2(.5,0))-windowD(p-vec2(.5,0)),
                           windowD(p+vec2(0,.5))-windowD(p-vec2(0,.5)))+vec2(.0001));
    float nl=dot(n,vec2(-.54,.84));
    vec3 lip=vec3(.77,.86,1.)*(.012+.022*grain+.14*max(nl,0.)*rim(d-17.,2.));
    lip+=light*alloy*(.9+.8*nl)*rim(d-18.,.8);
    lip*=1.-.8*rim(d-12.,1.);
    lip+=alloy*light*(.14-.12*nl)*rim(d-5.,4.);
    lip+=alloy*(.8-.76*nl)*rim(d-1.,.78);
    plate=mix(plate,lip,cover(d-20.));
    if(d>2.)return plate;
    vec2 b=p+vec2(6.,-10.);
    vec3 display=phosphor(b,t);
    display*=.16+.84*smoothstep(0.,24.,-windowD(b));
    // Reflected studio strip on smoked glass.
    // Rear image of the filament on the lower glass edge.
    display+=vec3(.046,.061,.067)*rim(b.y+101.,.85)*cover(abs(b.x)-329.);
    display+=vec3(.095,.11,.12)*rim(b.y-101.,.7)*cover(abs(b.x)-329.);
    float x=p.x-.63*p.y;
    float strip=smoothstep(-355.,-340.,x)*(1.-smoothstep(-200.,-139.,x));
    float dust=smoothstep(.84,.99,valueNoise(p*.8))*valueNoise(p*.031);
    display+=GLASS*vec3(.72,.84,1.)*(.057*strip+.014*bell((x+220.)/192.)+.04*dust+.023*cuts(p)
        +.068*bell((x+186.)/7.)*smoothstep(-74.,124.,p.y)
        +.15*bell((x-326.)/44.)*bell((p.y-123.)/37.));
    // Internal bounce from the cut edge of the cover.
    display+=vec3(.036,.066,.078)*rim(d+6.,1.6)*(.5+.5*nl);
    display+=vec3(.16,.21,.24)*rim(d+3.,1.)*(.5-.5*nl);
    return mix(plate,display,cover(d));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(fragCoord-.5*iResolution.xy)*540./iResolution.y;
    float t=6.2831853*fract(iTime/3.);
    aa=350./iResolution.y;
    vec3 sum=vec3(0);
    for(int k=0;k<4;k++){
        vec2 offset=vec2(k%2,k/2)-.5;
        vec2 p=uv+offset*270./iResolution.y;
        p=mat2(.984,-.178,.178,.984)*p;
        p=p*vec2(1.,1.13)/(1.+.00022*p.x-.00012*p.y)+vec2(36.,0.);
        vec3 c=bridge(p,t)*exp(-.0000023*dot(uv,uv));
        sum+=c/(1.+c);
    }
    fragColor=vec4(linearToSrgb(.25*sum),1.);
}
