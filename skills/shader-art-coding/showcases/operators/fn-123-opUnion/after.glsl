// Last train | oxblood calfskin, blue twill, antique brass
// @render time=0.86
#define DEBUG_MODE 0
#define SAMPLES 3
const float pitch=.56;
float slide, swing, lift;
float spread(float x){
    float t=max(0.,x-slide+.66);
    return .36*t*t/(1.+t);
}
float foldX(float x,float period){
    return x-period*floor(x/period+.5);
}
float press(float contour,float z,float height,float edge){
    vec2 d=vec2(contour,abs(z)-height)+edge;
    return min(max(d.x,d.y),0.)+length(max(d,0.))-edge;
}
float tooth(vec3 p,float side){
    p.y=side*p.y-spread(p.x);
    p.x=foldX(p.x-.25*pitch*side,pitch);
    float crimp=sdBox(p.xy-vec2(0,.462),vec2(.158,.146))-.073;
    float head=sdBox(p.xy-vec2(0,-.094),vec2(.059,.054))-.072;
    float neck=sdBox(p.xy-vec2(0,.148),vec2(.074,.13))-.034;
    float outline=opUnion(crimp,opUnion(head,neck));
    float d=press(outline,p.z-.126,.147,.037);
    // Slightly crowned die stamping and a shallow punch at the root
    d+=.012*pow(min(abs(p.x)*4.,1.),2.);
    return max(d,.099-length(p-vec3(0,.466,.352)));
}
vec3 localTab(vec3 q){
    // Keep the rounded crossbar tangent to the bridge ceiling at z=.746.
    q.z-=.746-.036-.038*cos(lift)-.113*sin(lift);
    q.xy=rot2(-swing)*q.xy;
    q.xz=rot2(lift)*q.xz;
    q.x+=1.16;
    return q;
}
float pullProfile(vec2 r){
    float w=.312+.205*smoothstep(.18,1.12,-r.x);
    float outer=sdBox(r,vec2(1.105,w-.175))-.175;
    float hole=sdBox(r-vec2(.64,0),vec2(.265,.134))-.106;
    float grip=sdBox(r-vec2(-.818,0),vec2(.106,.157))-.122;
    return max(outer,-opUnion(hole,grip));
}
float deck(vec2 q){
    float w=.713+.29*smoothstep(-.56,.96,q.x);
    return sdBox(q,vec2(.79,w-.273))-.273;
}
float metal(vec3 p){
    float chain=opUnion(tooth(p,1.),tooth(p,-1.));
    vec3 q=p-vec3(slide,0,0);

    float edge=deck(q.xy);
    float plate=press(edge,q.z-.377,.083,.044);
    float rim=press(abs(edge+.071)-.059,q.z-.452,.058,.036);
    float arch=sdRoundBox(q-vec3(.034,0,.65),vec3(.496,.153,.231),.122);
    arch=max(arch,-(sdBox(q.xz-vec2(0,.54),vec2(.199,.124))-.082));
    vec3 r=localTab(q);
    float tab=press(pullProfile(r.xy),r.z,.074,.036);
    // Three chased chevrons cut with a round graver.
    vec2 mark=vec2(r.x,abs(r.y));
    float cut=sdSegment(mark,vec2(-.43,0),vec2(-.323,.203));
    cut=min(cut,sdSegment(mark,vec2(-.304,0),vec2(-.217,.166)));
    cut=min(cut,sdSegment(mark,vec2(-.178,0),vec2(-.111,.129)));
    tab=max(tab,.026-length(vec2(cut,r.z-.086)));
    return opUnion(chain,opUnion(opUnion(plate,rim),opUnion(arch,tab)));
}
vec2 map(vec3 p){
    float d=metal(p);
    float y=abs(p.y)-spread(p.x);
    float tape=max(p.z,.45-y);
    float cord=length(vec2(y-.64,p.z))-.163;
    float hide=sdRoundBox(vec3(0,y-5.32,p.z+.14),vec3(2,4,.43),.145);
    float dy=y-1.69;
    hide+=.035*exp(-68.*dy*dy);
    float sx=foldX(p.x+.23*sign(p.y),.525);
    vec3 s=vec3(sx,dy-.034*sx,p.z-.26+1.0*sx*sx);
    s.x-=clamp(s.x,-.249,.249);
    float stitch=length(s)-.042;
    vec2 m=vec2(d,1);
    if(tape<m.x)m=vec2(tape,2);
    if(cord<m.x)m=vec2(cord,3);
    if(hide<m.x)m=vec2(hide,4);
    if(p.z+.36<m.x)m=vec2(p.z+.36,5);
    if(stitch<m.x)m=vec2(stitch,6);
    return m;
}
vec3 normalAt(vec3 p){
    vec2 e=vec2(.002,0);
    return normalize(vec3(map(p+e.xyy).x-map(p-e.xyy).x,map(p+e.yxy).x-map(p-e.yxy).x,map(p+e.yyx).x-map(p-e.yyx).x)+vec3(0,0,.0000001));
}
float shadowAt(vec3 p,vec3 L){
    float s=1.,t=.012;
    for(int i=0;i<26;i++){
        float d=map(p+t*L).x;
        s=min(s,3.*d/t);
        t+=max(.008,d*.78);
        if(s<.01||p.z+t*L.z>1.)break;
    }
    return clamp(s,0.,1.);
}
vec3 photograph(vec2 uv){
    vec3 v=normalize(vec3(.19,-.56,1));
    vec3 p=vec3(rot2(-.24)*uv*2.66,0)+v*2.;
    vec2 h;
    for(int i=0;i<96;i++){
        h=map(p);
        if(h.x<.0008)break;
        p-=v*h.x*.69;
    }
    vec3 n=normalAt(p);
    vec3 L=normalize(vec3(-.55,.83,.78));
    float sh=shadowAt(p+n*.004,L);
    float ao=1.;
    for(int i=1;i<=5;i++){
        float t=.032*float(i*i);
        ao*=.67+.33*clamp(map(p+n*t).x/t,0.,1.);
    }
    float y=abs(p.y)-spread(p.x);
    vec2 st=vec2(p.x,y);
    vec3 col;
    if(h.y==1.){
        vec3 q=p-vec3(slide,0,0);
        vec3 r=localTab(q);
        bool handle=p.z>.528&&q.x<-.47;
        vec2 u=handle?r.xy:(p.z>.29?q.xy:st);
        float oxide=.48+.61*fbm(u*9.,3);
        vec3 brush=valueNoiseD(u*vec2(3.,96.));
        vec3 dent=valueNoiseD(u*24.);
        float pits=smoothstep(.8,.96,valueNoise(u*58.));
        float rub=smoothstep(.08,.7,1.-n.z);
        float patina=clamp((oxide-.52)*1.7+.51*(1.-ao)+.42*pits-.35*rub,0.,.86);
        vec3 tint=mix(vec3(.98,.62,.294),vec3(.32,.113,.032),patina);
        n=normalize(n+vec3(.012*brush.y,.023*brush.z,0)+vec3(dent.yz,0)*(.011+.033*patina));
        vec3 R=reflect(-v,n);
        float F=pow(1.-clamp(dot(n,v),0.,1.),4.);
        // Reflect two long windows, a black flag and a warm bounce card.
        float stripe=R.y-.47*R.x+.109*p.x-.21*p.y;
        float windowLight=smoothstep(.28,.65,stripe)*(1.-smoothstep(.69,.78,stripe));
        float narrow=1.-smoothstep(.023,.085,abs(stripe-.93));
        float sky=smoothstep(.22,.89,-R.x);
        float kick=smoothstep(.33,.79,-R.y);
        vec3 env=vec3(.136,.093,.068)+vec3(.59,.73,1.)*(sky*2.1+kick*.77);
        env+=vec3(1.,.91,.73)*(.55*max(R.x,0.)+sh*(windowLight*3.4+narrow*4.6));
        env+=vec3(6.,5.,4.)*sh*pow(max(dot(R,L),0.),36.);
        col=mix(tint,vec3(1),F)*env*ao*ao*(.87+.23*brush.x);
    }else{
        vec3 dye=vec3(.044,.079,.105);
        vec2 bump=vec2(0);
        float sheen=.045;
        if(h.y==4.){
            vec2 u=st+valueNoiseD(st*4.).yz*.009;
            vec3 pebble=valueNoiseD(u*18.);
            vec3 pore=valueNoiseD(u*53.);
            float cracks=1.-smoothstep(.01,.105,abs(pebble.x-.49));
            float hole=length(vec2(foldX(p.x+.23*sign(p.y)+.2625,.525),y-1.69));
            dye=vec3(.163,.027,.014)*(.91+.58*fbm(st*3.,4))*(1.-.37*cracks)*smoothstep(.001,.068,hole);
            bump=.093*pebble.yz+.069*pore.yz;
            sheen=.073;
        }else if(h.y==6.){
            dye=vec3(.68,.377,.148);
            bump=.155*vec2(1.,-.52)*sin(223.*p.x-111.*y);
        }else{
            if(h.y==5.)dye=vec3(.018,.157,.156)*(.88+.45*sin(11.*p.y+2.*sin(p.x*3.)));
            float warp=sin(137.*st.x+1.8*sin(69.*st.y));
            float weft=sin(119.*st.y+1.6*sin(68.5*st.x));
            bump=vec2(warp,weft)*.19;
            dye*=.91+.21*warp+.24*weft;
        }
        n=normalize(n+vec3(bump.x,bump.y*sign(p.y),0.));
        float spec=pow(max(dot(reflect(-v,n),L),0.),10.);
        col=dye*(vec3(.34,.4,.54)*ao+sh*max(dot(n,L),0.)*1.58);
        col+=vec3(.79,.91,1.)*spec*sheen*sh;
        col*=ao;
    }
    if(DEBUG_MODE==2)return n*.5+.5;
    return tonemapAgXPunchy(col*max(.2,1.36-.29*dot(uv,uv)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float phase=6.2831853*fract(iTime/3.);
    slide=.59-1.09*cos(phase);
    swing=.105*sin(phase-.44);
    lift=.115+.084*sin(phase)*sin(phase);
    vec3 c=vec3(0);
    for(int j=0;j<SAMPLES;j++)
    for(int i=0;i<SAMPLES;i++){
        vec2 offset=(vec2(i,j)+.5)/float(SAMPLES)-.5;
        c+=photograph((2.*(fragCoord+offset)-iResolution.xy)/iResolution.y);
    }
    fragColor=vec4(linearToSrgb(c/float(SAMPLES*SAMPLES))+ditherTPDF(fragCoord,0),1.);
}
