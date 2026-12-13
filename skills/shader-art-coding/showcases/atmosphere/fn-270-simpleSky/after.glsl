// The vermilion passage
const vec2 SUN=vec2(-.206,.437);
const float FOCAL=4.5;
float ink(float d,float w){return 1.-smoothstep(-w,w,d);}
float lineDist(vec2 p,vec2 a,vec2 b){
    vec2 v=b-a;
    return length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.,1.));
}
const vec3 tar=vec3(.004,.004,.006);
const vec3 brass=vec3(.84,.32,.062);
const float BERTH=.233;

vec3 junk(vec3 c,vec2 p,float t,float w){
    p-=vec2(.51+.018*cos(t),-BERTH+.006*sin(t));
    p.x+=p.y*.035*sin(t+.4);
    if(abs(p.x)>.65||p.y<-.01||p.y>1.23)return c;
    // Shrouds and bowsprit
    float cord=lineDist(p,vec2(-.56,.19),vec2(-.194,.726));
    cord=min(cord,lineDist(p,vec2(-.194,.726),vec2(.105,1.134)));
    cord=min(cord,lineDist(p,vec2(.105,1.134),vec2(.402,.16)));
    cord=min(cord,lineDist(p,vec2(.105,1.134),vec2(-.14,.09)));
    c=mix(c,tar,ink(cord-.0016,w));
    c=mix(c,tar,ink(lineDist(p,vec2(-.56,.19),vec2(-.26,.079))-.005,w));
    for(int j=0;j<2;j++){
        float k=float(j);
        float s=1.-.395*k;
        vec2 q=(p-vec2(.123-.306*k,.096))/s;
        float a=w/s;
        float x=q.x+.018*q.y;
        float v=q.y/(1.+.59*max(x,-.5));
        float flap=sin(15.*v-t*2.+k);
        float span=.224+.049*sin(4.6*v)-.08*v+.006*flap;
        float h=(v-.088-.052*k)/(.807-.052*k);
        float bay=fract(h*10.);
        float rib=min(bay,1.-bay)*.081;
        float billow=4.*bay*(1.-bay);
        float left=-.143+.064*v*v;
        float edge=max(max(-h,h-1.)*.8,max(left-x,x-span)+.007*billow);
        float mast=max(abs(x)-.009,max(-q.y-.035,q.y-1.05));
        c=mix(c,tar+brass*.21*ink(x+.004,a),ink(mast,a));
        // Wind streamer attached to the masthead
        float flag=max(abs(q.y-1.024-.021*sin(x*32.-2.*t)*smoothstep(0.,.12,x))-.023+.095*x,max(-x,x-.209));
        c=mix(c,vec3(.68,.034,.004)*(.75+.25*cos(x*32.-2.*t)),ink(flag,a));
        if(edge<.016){
            float u=(x-left)/(span-left);
            float warp=fbm(vec2(u*8.,h*3.),4);
            float fold=sin(39.*u+3.*warp+flap*.44);
            float crease=sin(83.*u+warp*5.+2.*bay);
            float light=(.46+.41*sin(3.9*u+.7)+.11*fold+.045*crease)*(.45+.51*bay);
            light=max(.022,light)*(.78+.22*billow);
            light*=.82+.18*valueNoise(vec2(floor(h*10.),k));
            light*=.81+.23*warp+.14*valueNoise(q*245.);
            light*=1.-.72*ink(abs(x-.011)-.012,.009);
            light*=1.-.51*ink(abs(fract(5.*u)-.5)-.019,a*10.);
            vec3 silk=vec3(2.12,.108,.012)*light+vec3(.024,.002,.001);
            silk+=brass*.8*ink(x-left-.007,a);
            silk=mix(silk,tar,ink(rib-.0037,a));
            silk=mix(silk,tar,ink(-edge-.005,a));
            c=mix(c,silk,ink(edge,a));
            c=mix(c,tar,ink(max(rib-.003,edge-.012),a));
        }
        float tip=.224+.049*sin(4.6*.895)-.08*.895+.006*sin(15.*.895-t*2.+k);
        float top=.895*(1.+.59*tip);
        vec2 eye=vec2(tip-.018*top,top);
        vec2 cleat=(mix(vec2(.408,.179),vec2(-.046,.108),k)-vec2(.123-.306*k,.096))/s;
        c=mix(c,tar,ink(lineDist(q,eye,cleat)-.00125/s,a));
    }
    // Running lines from the yard tips to the gunwale
    float lines=lineDist(p,vec2(-.24,.606),vec2(-.383,.166));
    lines=min(lines,lineDist(p,vec2(.029,.944),vec2(-.069,.114)));
    c=mix(c,tar,ink(lines-.00125,w));
    // Raised stern house, warm apertures under projecting eaves
    vec2 b=p-vec2(.205,.164);
    float cabin=max(abs(b.x)-.134,abs(b.y)-.05);
    float window=max(abs(fract((b.x+.12)/.04)-.5)*.04-.012,max(abs(b.x)-.117,abs(b.y)-.027));
    vec3 wood=vec3(.038,.013,.006)*(.3+valueNoise(p*vec2(48,260)));
    c=mix(c,mix(wood,brass*(.21+.77*valueNoise(vec2(floor(b.x*25.),1.)))*(.66-.33*sin(104.*b.y)),ink(window,w)),ink(cabin,w));
    c=mix(c,tar,ink(max(abs(b.x)-.16,abs(b.y-.052-.71*b.x*b.x)-.01),w));
    float deck=.098+.43*p.x*p.x;
    float y=p.y-deck;
    float rail=max(abs(p.x)-.407,min(abs(y-.039)-.003,max(abs(y-.02)-.021,abs(fract(p.x*23.)-.5)*.043-.002)));
    c=mix(c,tar,ink(rail,w));
    float hull=max(max(-p.y,y),abs(p.x)-.334-.5*p.y);
    vec3 plank=wood*(.35+smoothstep(.01,.114,p.y))*(.6+.38*sin(374.*y));
    plank+=brass*(.41*ink(abs(y+.008)-.003,w)+.18*ink(abs(y+.043)-.002,w));
    plank*=1.-.87*ink(max(abs(y+.069)-.01,abs(fract(p.x*15.)-.5)-.14),w);
    return mix(c,plank,ink(hull,w));
}
// Tapered, fluted limestone towers. Light reconstructed from projected flank
// and local relief. Each tower has its own waterline and mirrored elevation.
vec3 crag(vec3 c,vec2 p,vec4 form,float air,vec3 haze,vec2 uv,float w){
    float base=form.w;
    bool sea=uv.y < -base;
    if(!sea)p=uv;
    vec2 q=vec2(p.x-form.x,p.y+(sea?-base:base));
    if(abs(q.x)>form.z*1.7||q.y>form.y+.19)return c;
    vec2 st=q+form.x*3.;
    float cut=fbm(st*vec2(9.,4.),6,2.07,.59);
    float teeth=fbm(st*vec2(72.,59.),4);
    float h=q.y/form.y;
    // Profile by elevation along the sides, by polar angle across the crown.
    float ridge=fbm(vec2(form.x*16.,q.y*7.),6,2.07,.58);
    float u=(q.x+.064*sin(7.*h+form.x)+.079*ridge)/form.z;
    float d=(abs(u)*abs(u)+pow(max(h,0.),4.)-1.)*form.z*.43+.024*fbm(vec2(form.x*17.,q.y*51.),4)+.039*ridge;
    vec2 crown=vec2((q.x+.064*sin(7.+form.x))/form.z,max(h,.01));
    float angleKey=normalize(crown).x;
    float canopy=fbm(vec2(angleKey*7.,form.x*93.),6,2.13,.64);
    d+=smoothstep(.71,.95,h)*(.079*canopy+.013*teeth+.043*sin(4.1*angleKey+form.x*6.));
    if(d>w)return c;
    float vein=valueNoise(st*vec2(103.,13.)+cut*2.);
    float side=sign(SUN.x-form.x)*u;
    float lit=smoothstep(.43,1.1,side+.62*cut+.53*(vein-.5));
    float leaf=smoothstep(-.2,.24,teeth+cut+.18*sin(31.*st.y+cut*11.));
    vec3 stone=mix(vec3(.021,.039,.049)*(.43+vein),vec3(.003,.012,.012),leaf);
    stone+=vec3(.48,.191,.044)*lit*(.3+vein)*(1.-.81*leaf);
    stone*=.28+.72*smoothstep(-.01,.072,q.y);
    float fog=air+.12*exp(-max(q.y,0.)*8.)*(.82+cut);
    return mix(c,mix(stone,haze,fog)*(.29+.71*smoothstep(.0,.033,abs(q.y))),ink(d,w));
}
vec3 viewBay(vec2 uv,float t,float w){
    bool sea=uv.y<0.;
    float z=abs(uv.y);
    vec2 p=vec2(uv.x,z);
    float ripple=0.;
    if(sea){
        vec2 a=vec2(uv.x*7.,log(1.+z*4.)*36.);
        vec2 slope=vec2(0.);
        for(int i=0;i<7;i++){
            float k=float(i);
            vec2 dir=vec2(3.1*sin(32.1*k+1.),1.9+.86*k);
            float phase=dot(a,dir)+floor(1.+.51*k)*t+3.*sin(a.x*.74+k);
            slope+=vec2(sin(phase),cos(phase+2.*k))/(4.+k);
        }
        ripple=slope.y;
        slope+=.123*valueNoiseD(a*vec2(1.82,1.21)+vec2(cos(t),sin(t))).yz;
        p+=slope*vec2(.21,.52)*sqrt(z)*smoothstep(0.,.095,z);
    }
    vec3 rd=normalize(vec3(p,FOCAL)),sunDir=normalize(vec3(SUN,FOCAL));
    vec3 sky=simpleSky(rd,sunDir);
    float r=length(p-SUN);
    vec3 haze=sky*vec3(.039,.173,.31)+vec3(.38,.078,.008)*pow(sky.r,2.28);
    haze+=vec3(1.,.37,.054)*.065/(.034+r);
    vec3 c=haze;
    vec2 a=p*vec2(2.7,13.)+vec2(.035*cos(t),0.);
    float vapor=fbm(a+fbm(a*.62,4)*.69,7);
    c*=1.+vapor*.46;
    c=mix(c,vec3(.055,.06,.089)+haze*.4,smoothstep(.084,.55,vapor));
    c+=sunDisk(rd,sunDir,.013,w/FOCAL)*vec3(32.,17.,5.)*(1.-smoothstep(.12,.57,vapor));
    for(int i=0;i<3;i++){
        float k=float(i);
        float base=.003+k*.005;
        float y=p.y+(sea?-base:base);
        float h=.255-.071*k+.13*sin(p.x*6.+k*4.)+.33*fbm(vec2(p.x*3.,k*9.),7);
        vec3 mist=haze*(.47-.155*k+.21*exp(-max(y,0.)*11.))+vec3(.003,.018,.033);
        c=mix(c,mist,ink(y-h,w));
    }
    c=crag(c,p,vec4(-.94,.72,.237,.024),.158,haze,uv,w);
    c=crag(c,p,vec4(1.19,.74,.29,.032),.121,haze,uv,w);
    c=crag(c,p,vec4(-1.52,1.21,.51,.063),.026,haze,uv,w);
    c=crag(c,p,vec4(1.72,1.04,.392,.082),.013,haze,uv,w);
    if(sea){
        float waterline=BERTH-.006*sin(t);
        if(z>waterline)c=junk(c,vec2(p.x,max(p.y-waterline*2.,-waterline)),t,w*1.7);
        float f=.03+.97*pow(max(0.,1.-z/FOCAL),5.);
        c=mix(vec3(.004,.043,.058)*(.85+ripple),c,f*.85);
        float shadow=abs(uv.x-.51-.018*cos(t)-.37*(z-waterline));
        c*=1.-.84*exp(-abs(z-waterline)*17.)*ink(shadow-.36,.084);
    }
    // A trio riding a thermal in the open pass
    if(!sea && uv.y>.49){
        for(int j=0;j<3;j++){
            float k=float(j);
            float turn=t+.83*k;
            vec2 b=uv-vec2(-.54+.137*k+.094*cos(turn),.737+.047*k+.036*sin(turn));
            b.y+=.32*b.x*cos(turn);
            float wing=.037-.006*k;
            float u=abs(b.x)/wing;
            float rise=(.009+.006*sin(3.*t+k))*sin(u*2.64);
            float dist=max(abs(b.y-rise)-.004*(1.-u),abs(b.x)-wing);
            c=mix(c,vec3(.042,.031,.029),ink(dist,w));
        }
    }
    return junk(c,uv,t,w);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float t=6.2831853*fract(iTime/3.);
    vec3 sum=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 off=vec2(float(i)-1.5,mod(2.*float(i)+floor(float(i)/2.),4.)-1.5)*.25;
        vec2 uv=(2.*(fragCoord+off)-iResolution.xy)/iResolution.y;
        vec3 c=viewBay(uv+vec2(0.,.31),t,1.32/iResolution.y);
        sum+=tonemapAgX(c*(1.12-.173*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(.25*sum)+ditherTPDF(fragCoord,0),1.);
}
