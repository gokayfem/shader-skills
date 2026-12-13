// Last light | Physalis alkekengi
// @render time=0.25
// @variant DEBUG_MODE=5
#define DEBUG_MODE 0 // 5 front veins, ribs, surviving membrane
const float VEIN = .041;       // half width, in cell units
const float SWAY = .071;
const float TWIST = .132;
const float KEY = 1.05;

float bell(float x){return exp(-x*x);}
vec3 hedge(vec2 uv,float t){
    vec2 q=uv+.023*vec2(sin(t),cos(t));
    vec2 sun=vec2(-1.16,.83);
    float n=fbm(rot2(.6)*q*vec2(1.3,2.8),3);
    vec3 c=vec3(.004,.019,.022)*exp(2.75*n);
    c+=vec3(.63,.31,.085)*exp(-2.68*length(q-sun)+1.4*n);
    for(int i=0;i<84;i++){
        float k=float(i);
        vec2 p=(hash22(vec2(i,47))-.5)*vec2(4.1,2.4);
        vec2 v=hash22(vec2(i,28));
        float r=.019+.19*v.x*v.x;
        float b=length(q-p+.021*sin(k+t))/r;
        float bokeh=(1.-smoothstep(.8,1.18,b))*(.69+.42*bell((b-.87)*7.));
        vec3 hue=mix(vec3(.28,.64,.65),vec3(1.,.7,.3),smoothstep(.1,1.,-p.x));
        c+=hue*bokeh*v.y*v.y*(.09+1.68*exp(-2.6*length(p-sun)));
    }
    // Out-of-focus crossing stems and leaves
    float stem=q.x+1.01-.53*q.y+.11*q.y*q.y;
    float shade=.81*bell(stem/.14)+.68*bell((stem-.59*q.y+.23)/.08);
    vec2 leaf=rot2(-.7)*(q-vec2(1.35,-.36));
    shade+=.95*bell(length(leaf*vec2(1.3,3.9)));
    c*=1.-min(.95,shade);
    return c+vec3(1.,.52,.21)*.18*bell(length(q-sun)*2.1);
}

float shell(float h){
    return .925*sqrt(max(0.,sin(3.14159265*h)*h))*(1.+.024*sin(13.*h));
}
float heightAt(float y){return clamp((y+.962)/1.73,0.,1.);}
float axisAt(float h){return .052*sin(5.8*h)*(1.-h)+.03*bell(h*8.);}
float twistAt(float h,float t){return .27*h+.09*sin(5.*h)+TWIST*sin(t-.7)*(1.-.5*h);}

// Chart fixed to the drying wall. Use distance across a vein for
// cylindrical highlights, and the site for local patches of papery skin.
vec4 tissue(float a,float h,float side,float aa,out vec3 masks){
    vec2 chart=vec2(a*(6.9+2.8*sin(h*3.14)),h*21.+side*43.);
    vec2 q=chart+.43*vec2(simplexNoise(.32*chart),simplexNoise(.34*chart+71.));
    q+=.09*vec2(simplexNoise(chart*1.38),simplexNoise(chart*1.45+7.));
    vec3 v=voronoiBorder(q,.86);
    float id=hash12(floor(q+v.yz));
    float age=fbm(chart*.24,4);
    float grain=valueNoise(chart*8.);
    float width=VEIN*(.68+.58*grain+.49*age);
    float d=v.x/max(.014,width);
    float strand=1.-smoothstep(width-aa,width+aa,v.x);
    float meridian=a*1.59155+.11+.046*sin(12.*h+2.*a)+.005*simplexNoise(chart);
    float u=fract(meridian)-.5;
    float w=(.016+.019*step(.5,fract(meridian*.5))+.041*pow(h,7.))*(.9+.2*grain);
    float rib=1.-smoothstep(w-.18*aa,w+.18*aa,abs(u));
    float decay=smoothstep(.18,.55,length(vec2(a*.62,(h-.69)*1.7)));
    float paper=decay*smoothstep(.21,.55,age+.16*id+.13*grain+.15*h-.12);
    float mesh=voronoiBorder(q*2.9,.82).x;
    float silk=(.05+.95*decay)*(1.-smoothstep(.01,.055+aa*2.,mesh))*smoothstep(-.19,.32,age+.21*h);
    float high=bell((u/w+.42)*3.);
    float edge=mix(.24+.82*bell((d-.45)*2.1),.21+.75*high+.26*bell(u/w*1.3),rib);
    float cover=max(rib,strand);
    float opacity=mix(.63*paper+.29*silk,1.,cover);
    masks=vec3(strand,rib,paper);
    vec3 pigment=mix(vec3(.66,.235,.043),vec3(1.,.77,.39),.54+.31*age+.21*grain);
    vec3 fiber=pigment*mix(.49+.54*silk,edge,cover)*(.56+.78*grain);
    return vec4(fiber,opacity);
}

// Find the exit point of a ray from the wax skin toward the sun.
float shadeAt(vec3 point,vec3 light,float t){
    float lo=0.,hi=1.38;
    for(int j=0;j<11;j++){
        float mid=.5*(lo+hi);
        vec3 s=point+mid*light;
        float h=heightAt(s.y);
        if(length(s.xz-vec2(axisAt(h),0.))<shell(h)) lo=mid;
        else hi=mid;
    }
    vec3 s=point+lo*light;
    float h=heightAt(s.y);
    float a=atan(s.x-axisAt(h),max(.0001,s.z))+twistAt(h,t);
    vec3 masks;
    float occ=tissue(a,h,1.,.063+lo*.21,masks).a;
    return 1.-.89*occ;
}

vec3 cherry(vec2 p,vec3 light,float t,vec3 bg,float px){
    vec2 b=(p-vec2(.003,.245))/vec2(.344,.359);
    b.x*=1.+.045*b.y+.01*sin(7.*b.y);
    float d=length(b);
    if(d>1.+px*4.)return bg;
    vec3 n=vec3(b,sqrt(max(0.,1.-d*d)));
    vec2 f=b*36.+n.z*5.;
    vec3 skin=valueNoiseD(f*1.95);
    float speck=smoothstep(.76,.97,skin.x);
    float blush=fbm(f*.18,4);
    vec3 point=vec3(p,n.z*.344);
    float vis=shadeAt(point,light,t);
    n=normalize(n+vec3(.014*skin.yz+.025*blush,0.));
    float cosine=dot(n,light);
    float sun=max(0.,cosine)*vis;
    float wrap=pow(max(0.,.5+.5*cosine),3.);
    float ao=1.-.87*smoothstep(.76,1.,b.y);
    vec3 flesh=mix(vec3(.62,.007,.0004),vec3(.91,.124,.003),clamp(.52+.6*blush+.28*b.y,0.,1.));
    flesh*=.94+.1*skin.x+.25*speck;
    vec3 c=flesh*(vec3(.058,.04,.04)+KEY*(1.72*sun+vec3(.64,.18,.014)*wrap));
    c+=vec3(.133,.012,.0006)*bell((b.y+.56)*2.9)*(.75+.2*blush);
    vec3 refl=reflect(vec3(0.,0.,-1.),n);
    float fres=pow(1.-clamp(n.z,0.,1.),4.);
    c+=vec3(.056,.119,.134)*fres*(.4+.6*n.x);
    c+=vec3(.036,.064,.081)*smoothstep(.23,.75,refl.y)*(.34+.65*vis);
    c+=vec3(1.,.85,.55)*vis*(.22*bell(length(refl-light)*3.)+10.*bell(length(refl-light)*10.));
    return mix(bg,c*ao,1.-smoothstep(1.-px*3.,1.+px*3.,d));
}

vec3 lantern(vec2 uv,float t,vec3 c,float px){
    float angle=-.60+SWAY*sin(t);
    vec2 p=rot2(angle)*(uv-vec2(-.18,.69))+vec2(0.,.768);
    vec3 light=normalize(vec3(rot2(angle)*vec2(-.84,.53),.41));
    float h=heightAt(p.y);
    float r=shell(h);
    float x=(p.x-axisAt(h))/max(r,.001);
    float stemX=p.x-.52*(p.y-.768)*(p.y-.768)-.002*simplexNoise(p*37.);
    float stemR=.026+.052*bell((p.y-.752)*20.)+.012*bell((p.y-.639)*40.);
    if(abs(stemX)<stemR+px && p.y>.48){
        float u=stemX/stemR;
        float grain=fbm(vec2(u*6.,p.y*21.),4);
        vec3 bark=vec3(.36,.153,.033)*(.36+.64*bell((u+.47)*2.8)+2.2*bell((u+.86)*9.))*exp(grain*1.5);
        c=mix(c,bark*(.23+.77*smoothstep(.57,.76,p.y)),1.-smoothstep(stemR-px,stemR+px,abs(stemX)));
    }
    if(abs(x)>=1. || r<.001)return c;
    float z=sqrt(max(0.,1.-x*x));
    float slope=(shell(h+.001)-shell(h-.001))/.00346;
    float twist=twistAt(h,t);
    for(int i=0;i<2;i++){
        float side=float(i);
        float a=asin(x)+mix(-twist,twist,side);
        vec3 masks;
        float aa=min(.24,px*(12.+5./max(.13,z)));
        vec4 wall=tissue(a,h,side,aa+.034*(1.-side),masks);
        vec3 n=normalize(vec3(x,-slope,z*(2.*side-1.)));
        vec3 pos=vec3(p,z*r*(2.*side-1.));
        vec3 delta=vec3(.003,.245,0.)-pos;
        float shadow=smoothstep(.29,.42,length(delta-light*max(0.,dot(delta,light))));
        float lit=max(0.,dot(n,light));
        float rim=pow(1.-abs(n.z),3.);
        float power=.077+.095*side+.73*rim+KEY*shadow*(3.15*lit*lit+.51*rim+.24*lit);
        vec3 fiber=wall.rgb*power*mix(.39,1.,side);
        fiber+=vec3(.13,.017,.002)*bell(length(delta)*2.);
        // Tangential view through the bundled fibers around the silhouette
        float rimAlpha=.72*bell(z*6.)+.52*bell(r*18.);
        c=mix(c,fiber,max(wall.a,min(1.,rimAlpha)));
        if(i==0)c=cherry(p,light,t,c,px);
#if DEBUG_MODE == 5
        if(i==1)c=masks;
#endif
    }
    return c;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float t=6.2831853*fract(iTime/3.);
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 garden=hedge(uv,t);
    vec3 c=vec3(0.);
    for(int i=0;i<9;i++){
        vec2 offset=vec2(i%3,i/3)-1.;
        vec2 q=uv+offset*(.666667/iResolution.y);
        vec3 sampleColor=lantern(q,t,garden,.53/iResolution.y);
        c+=tonemapAgX(sampleColor*(1.23-.15*dot(q,q)));
    }
    fragColor=vec4(linearToSrgb(c/9.)+ditherTPDF(fragCoord,0),1.);
}
