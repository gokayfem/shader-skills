// Low cathedral | tidal sandstone, first light
// @render time=0.35
#define AA 2
const float rise=.185;
const vec3 up=vec3(0,1,0);
float phase,level;
vec3 sun;
float bevel(float a,float b){
    float r=max(.0,.135-abs(a-b));
    return max(a,b)+r*r/.54;
}
float bed(vec3 p){
    return p.y+.245*p.x-.137*p.z+.045*valueNoise(p.xz*2.);
}
float ledge(float y){
    float b=y*2.4+.46*valueNoise(vec2(y*2.1,5.));
    return abs(fract(b)-.5);
}
float coast(vec3 p){
    vec3 q=p;
    q.x+=1.79+.13*p.y;
    q.z+=.13*p.y+.12*p.x;
    float a=max(length(q.xz*vec2(.44,1.))-1.52+.138*p.y,abs(q.z)-1.12+.095*p.y);
    float cap=p.y-3.56+.19*q.x+.124*q.x*q.x;
    float arch=length(vec2(q.x*1.03,max(0.,q.y-.63)*.88))-1.46;
    float d=bevel(bevel(a,cap),-arch);
    vec2 s=p.xz-vec2(4.28,-3.65)+vec2(.26,.16)*p.y;
    float spire=max(max(abs(s.x)*.85,abs(.64*s.x+.76*s.y))+.32*p.y-1.04,p.y-2.64+.25*s.x);
    float tooth=length(p.xz-vec2(5.98,-3.34))+.46*p.y-.55;
    d=min(d,min(spire,tooth));
    if(d>.68)return d-.44;
    float y=bed(p);
    float fault=valueNoise(p*vec3(3.,.79,3.))-.5;
    float r=.29*(valueNoise(p*1.37)-.5)+.19*fault+.057*(valueNoise(p*9.)-.5);
    return d+r+.104*(ledge(y)-.21)+.023*abs(fract(11.*y)-.5)
        +.078*(valueNoise(vec3(p.x*6.,y*4.,p.z*6.))-.5);
}
float traceCoast(vec3 o, vec3 v,float end){
    float t=max(0.,(o.z-2.45)/max(.01,-v.z));
    for(int i=0;i<210;i++){
        if(t>=end)break;
        float d=coast(o+t*v);
        if(d<.0016)return t;
        t+=d*.365;
    }
    return 100.;
}
float cloud(vec2 p){
    float f=0.,w=.53;
    for(int j=0;j<7;j++){
        f+=w*valueNoise(p);
        p=mat2(1.61,1.23,-1.23,1.61)*p+3.1;
        w*=.53;
    }
    return f;
}
vec3 sky(vec3 v,float blur){
    float a=length(v-sun);
    float y=max(v.y,0.);
    vec3 c=mix(vec3(2.7,.87,.29),vec3(.054,.195,.33),1.-exp(-6.8*y));
    vec2 uv=v.xy/(-v.z);
    vec2 st=vec2(uv.x,1.)/(y+.105)*vec2(1.75,1.18);
    st.x+=.028*sin(phase);
    float f=cloud(st+1.2*cloud(st*.73));
    vec3 cl=mix(vec3(1.9,.69,.27),vec3(.14,.135,.195),smoothstep(.365,.74,f));
    c=mix(c,cl,smoothstep(.39,.59,f)*smoothstep(.008,.14,y));
    c+=vec3(1.,.47,.13)*(.094/(a+.008)+.97*exp(-9.*a));
    c+=vec3(13,7,2.3)*(1.-smoothstep(.032-.03*blur,.035+.055*blur,a))/(1.+2.*blur);
    for(int j=0;j<3;j++){
        float k=float(j);
        float h=(.032+.19*smoothstep(.19,.97,abs(uv.x+.18)))*(.24+1.09*cloud(vec2(uv.x*7.+3.*k,k+1.)))-.029*k-.027;
        h-=.035*(1.-smoothstep(.0,.24,abs(uv.x+.23)));
        vec3 mist=mix(vec3(.095,.099,.152),vec3(1.43,.61,.29),(.68-.235*k)*exp(-1.8*a));
        mist+=vec3(.37,.155,.041)*exp(-21.*y);
        c=mix(c,mist,1.-smoothstep(h-.002,h+.002,uv.y));
    }
    // Three distant fulmars banking in the gap.
    for(int j=0;j<3;j++){
        float id=float(j);
        float u=phase+.83*id;
        vec2 center=vec2(.301+.091*id+.038*cos(u),.215+.065*sin(2.2*id)+.015*sin(u));
        vec2 q=uv-center;
        q.y+=q.x*(.29*sin(u)+.21);
        float wing=.016-.002*id;
        float span=abs(q.x)/wing;
        float dy=q.y-wing*span*(.55+.26*cos(3.*phase+id)-.51*span);
        float mark=max(abs(dy)-.0019*(1.-span),abs(q.x)-wing);
        c=mix(c,vec3(.054,.042,.046),1.-smoothstep(-.0009,.0011,mark));
    }
    return c;
}
float grain(vec3 p){
    float y=bed(p);
    return .54*valueNoise(vec3(p.x*9.,y*51.,p.z*10.))+.27*valueNoise(44.*p)+.19*valueNoise(98.*p);
}
vec3 rock(vec3 p,vec3 v){
    vec2 e=vec2(.004,0);
    vec3 n=normalize(vec3(coast(p+e.xyy)-coast(p-e.xyy),coast(p+e.yxy)-coast(p-e.yxy),coast(p+e.yyx)-coast(p-e.yyx)));
    float k=grain(p);
    vec3 g=vec3(grain(p+e.xyy),grain(p+e.yxy),grain(p+e.yyx))-k;
    vec3 b=normalize(n+1.6*(g-n*dot(g,n)));
    float y=bed(p);
    float clearance=sdPlane(p,up,-level);
    float wet=1.-smoothstep(.21,.44,p.y+.11*k);
    wet=max(wet,1.-smoothstep(.04,.14,clearance));
    float occ=clamp(.47*coast(p+.11*n)/.11+.53*coast(p+.45*n)/.45,.075,1.);
    vec3 l=normalize(vec3(-.85,.46,.24));
    float shadow=1.,s=.032;
    for(int i=0;i<23;i++){
        float d=coast(p+.018*n+s*l);
        shadow=min(shadow,6.*d/s);
        s+=max(.012,d*.61);
        if(s>3.||shadow<.01)break;
    }
    float seam=smoothstep(.35,.49,ledge(y));
    vec3 albedo=mix(vec3(.18,.096,.071),vec3(.55,.319,.171),valueNoise(vec2(4.*y,1.))+k-.5);
    albedo*=max(.15,.31+1.33*k-.35*seam)*(1.-.55*wet);
    vec3 ambient=vec3(.23,.43,.68)*(.33+.32*b.y)+vec3(.061,.028,.019);
    vec3 c=albedo*(occ*ambient+vec3(1.78,.79,.29)*max(0.,dot(b,l))*max(0.,shadow));
    c+=occ*vec3(.08,.129,.17)*wet*pow(max(0.,reflect(v,b).y),3.);
    float fog=.009+.154*smoothstep(1.,5.,-p.z);
    return mix(c,vec3(.75,.33,.19)*(.38+.7*exp(-6.*length(v-sun))),fog);
}
vec3 viewCoast(vec3 o,vec3 v,float t){
    if(t>90.)return sky(v,0.);
    return rock(o+t*v,v);
}
vec3 scene(vec2 uv){
    vec3 o=vec3(.0,1.22,7.85);
    vec3 v=normalize(vec3(uv.x,uv.y-.07,-2.02));
    float t=v.y<-.0001?-sdPlane(o,up,-level)/dot(v,up):10000.;
    float hit=traceCoast(o,v,min(16.,t));
    if(hit<90.||v.y>=0.)return viewCoast(o,v,hit);
    if(t>45.)return sky(reflect(v,up),smoothstep(.0,.023,-v.y));
    vec3 p=o+t*v;
    vec2 w=p.xz*vec2(1.65,4.1);
    vec2 flow=vec2(cos(phase),sin(phase));
    vec2 slope=.034*valueNoiseD(w+flow).yz+.021*valueNoiseD(2.61*w-flow).yz+.009*valueNoiseD(6.6*w+flow.yx).yz;
    slope.y+=.015*sin(11.*p.z+phase+4.*valueNoise(p.xz*1.4));
    slope*=1.-smoothstep(6.,23.,t);
    slope.y+=.018*sin(2.8*p.z+phase+1.1*sin(2.*p.x))*(1.-smoothstep(12.,35.,t));
    vec3 refl=reflect(v,normalize(vec3(slope.x*.55,1,slope.y)));
    float d=t<16.?max(0.,coast(p)):10.;
    float bounce=traceCoast(p,refl,max(0.,16.-t));
    vec3 c;
    if(bounce>90.)c=sky(refl,smoothstep(9.,29.,t));
    else c=rock(p+bounce*refl,refl);
    float fres=.045+.955*pow(1.+v.y,3.9);
    vec3 water=mix(vec3(.004,.013,.016),vec3(.007,.045,.052),smoothstep(.0,1.65,d));
    float foam=0.;
    if(d<.7){
        float lace=cloud(7.*p.xz+.39*flow);
        foam=(1.-smoothstep(.015,.079,d+.19*(lace-.5)))*(.15+.74*lace)
            +.32*smoothstep(.56,.78,lace)*(1.-smoothstep(.02,.46,d));
    }
    return mix(water,c,fres)+foam*vec3(1.,.86,.72);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.);
    level=rise*sin(phase);
    sun=normalize(vec3(-1.86,.46,-7.85));
    vec3 col=vec3(0);
    for(int i=0;i<AA;i++)for(int j=0;j<AA;j++){
        vec2 uv=(2.*(fragCoord+(vec2(i,j)+.5)/float(AA)-.5)-iResolution.xy)/iResolution.y;
        vec3 c=scene(uv)*max(.5,1.12-.109*dot(uv,uv));
        float glow=length(uv-(2.02*sun.xy/(-sun.z)+vec2(0,.07)));
        c+=vec3(1.,.41,.085)*(.46*exp(-6.8*glow)+.63*exp(-23.*glow));
        col+=c/(.84+c);
    }
    fragColor=vec4(pow(col/float(AA*AA),vec3(.505)),1);
}
