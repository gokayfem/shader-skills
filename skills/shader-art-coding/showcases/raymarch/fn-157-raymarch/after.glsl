// Cinder • a spent splint in a cross-draft
// @render time=1.2
#define DEBUG_MODE 0 // 2 normals | 3 material | 4 cost
#define AA 3
const vec2 anchor=vec2(-.67,-.38);
const float scaleStep=.60;
const float wind=.52;
const float exposure=1.12;

vec3 localPoint(vec3 p){
    p.xy=rot2(.0575)*(p.xy-anchor);
    p.yz=rot2(-.53)*p.yz;
    return p;
}
vec2 map(vec3 p){
    vec3 q=localPoint(p);
    float wood=sdRoundBox(q-vec3(1.09,0.,0.),vec3(1.09,.118,.118),.009);
    float h=length(q*vec3(.65,1.,1.))-.266+.045*q.x;
    if(h<.12){
        float crust=.036*(valueNoise(12.*q)-.5)+.009*(valueNoise(35.*q)-.5);
        h+=crust*(1.-smoothstep(.05,.12,h));
    }
    float table=(p.y+.655+.24*p.z)*.97;
    if(table<min(h,wood))return vec2(table,3.);
    return h<wood?vec2(h,1.):vec2(wood,2.);
}
// Distance gap between adjacent ash flakes, plus a persistent flake id.
vec2 fracture(vec3 q){
    vec3 p=q*vec3(11.,15.,14.)+.22*(valueNoise(q*51.)-.5);
    float f1=5.,f2=5.,id=0.;
    for(int z=-1;z<=1;z++) for(int y=-1;y<=1;y++) for(int x=-1;x<=1;x++){
        vec3 b=floor(p)+vec3(x,y,z);
        vec3 v=b+.15+.7*hash33(b)-p;
        float d=dot(v,v);
        if(d<f1){f2=f1;f1=d;id=hash13(b);}
        else f2=min(f2,d);
    }
    return vec2(sqrt(f2)-sqrt(f1),id);
}
float flutter(float a){return .11*sin(3.*a)+.065*sin(5.*a+.8)+.032*sin(9.*a);}
vec3 surface(vec3 p,vec3 n,float a,float id){
    vec3 q=localPoint(p);
    float heat=flutter(a);
    vec3 light=vec3(anchor,.13)+vec3(.18+.11*sin(a),.55+heat*.4,0.)-p;
    vec3 l=normalize(light);
    float sh=softShadow(p+n*.004,l,.012,length(light),3.);
    float ao=calcAO(p,n,.18);
    vec3 alb,emit=vec3(0.);
    if(id>2.5){
        vec2 st=p.xz;
        float flake=fbm(st*vec2(10.,18.),4);
        vec3 grit=valueNoiseD(st*vec2(90.,68.));
        vec3 m=normalize(n+vec3(grit.y,.0,grit.z)*.081);
        vec3 h=normalize(l+vec3(0.,0.,1.));
        float spec=pow(max(0.,dot(m,h)),18.);
        vec3 slate=vec3(.058,.065,.074)*(.56+.75*flake+.57*grit.x);
        float b=exp(-3.8*length(st-vec2(anchor.x,0.)));
        vec3 lamp=vec3(5.,1.51,.33)*(1.+heat)*sh*(max(0.,dot(l,m))*slate+.055*spec)/dot(light,light);
        return ao*(lamp+slate*vec3(.16,.28,.47)+vec3(.68,.056,.003)*b);
    }
    if(id<1.5){
        vec2 plate=fracture(q);
        float soot=valueNoise(9.*q);
        float dust=valueNoise(q*125.);
        float fissure=1.-smoothstep(.006,.115,plate.x);
        float hot=smoothstep(-.45,.46,p.y-anchor.y-.35*q.x+.46*(soot-.5)+.08*sin(4.*a+q.x*13.));
        float fire=hot*(.01+.41*fissure+.33*dust+.28*plate.y+.11*soot);
        fire*=.69+.45*valueNoise(q*38.);
        emit=vec3(13.,2.5,.22)*pow(vec3(fire),vec3(3.,5.,8.));
        alb=mix(vec3(.011,.007,.006),vec3(.65,.61,.58),smoothstep(.31,.91,.53*plate.y+.25*soot+.32*dust));
        alb*=.2+.8*smoothstep(.0,.14,plate.x);
        n=normalize(n+.33*(hash33(floor(q*140.))-.5));
    }else{
        vec2 crosscut=q.yz+vec2(.007,.012)*sin(q.x*3.+q.yz*7.);
        float pore=valueNoise(vec3(q.x*9.,crosscut*108.));
        float fibre=valueNoise(vec3(q.x*3.,crosscut*45.));
        float sap=valueNoise(vec3(q.x*23.,crosscut*185.));
        float split=valueNoise(vec3(q.x*5.,crosscut*183.));
        float pits=smoothstep(.64,.91,split)*smoothstep(.18,.75,sap);
        float scorch=q.x+.16*fibre+.07*pore+.017*sap;
        alb=mix(vec3(.44,.19,.061),vec3(.98,.76,.46),fibre)*(.33+.58*pore+.57*sap)*(1.-.78*pits);
        alb=mix(vec3(.024,.012,.009)*(.38+pore),alb,smoothstep(.64,1.24,scorch));
        emit=vec3(1.8,.1,.002)*smoothstep(.72,.94,pore)*sap*sap* (1.-smoothstep(.55,.84,scorch));
        n=normalize(n+vec3(.02*(sap-.5),.32*(pore-.5)+.38*(split-.5),.04*(fibre-.5)));
    }
    vec3 key=vec3(4.2,1.52,.38)*(1.+heat)*sh*max(0.,dot(n,l))/dot(light,light);
    float rim=max(0.,dot(n,normalize(vec3(-.7,.3,-.54))));
    vec3 fill=vec3(.25,.38,.56)*(.68+.32*n.y+3.8*rim);
    float glint=pow(max(dot(n,normalize(l+vec3(0.,0.,1.))),0.),18.);
    return emit+ao*(alb*(max(fill,vec3(.02))+key)+.036*key*glint);
}
// Integrate each circular cross section only as far as the first solid.
float chord(float r,float x,float depth){
    float z=sqrt(max(0.,r*r-x*x));
    return clamp(z-depth,0.,2.*z);
}
float drift(float t,float a){
    return wind*t*t+t*(.15*sin(6.*t-2.*a)+.095*sin(3.*t-a)+.04*sin(13.*t-4.*a));
}
vec3 fire(vec2 p,float depth,float a){
    float t=clamp((p.y+.13)/(1.32+.59*flutter(a)),0.,1.);
    float x=p.x-drift(t,a)-.016*t*sin(28.*t-6.*a);
    float r=.452*sqrt(max(0.,1.-pow(abs(1.53*t-.47),2.)))*(1.-t);
    r*=1.+.048*sin(19.*t-5.*a)+.043*sin(9.*t-3.*a);
    float fade=smoothstep(-.13,.14,p.y)*(1.-smoothstep(.85,1.,t));
    float d=chord(r,x,depth);
    float fringe=exp(-abs(abs(x)-r)*41.)*smoothstep(.16,.42,t);
    // Lean hollow reaction zone. The hot wall flickers before the cooler tip.
    float h=t+.083*sin(9.*x-4.*t+a)+.043*sin(21.*x+12.*t-2.*a);
    float hollow=1.-smoothstep(.23,.74,h);
    float inner=chord(.94*r*hollow,x+.044*sin(12.*t-3.*a)*hollow,depth);
    float lip=d-chord(.964*r,x,depth);
    float gold=max(0.,d-inner)*smoothstep(.13,.47,h);
    float wisp=chord(.65*r,x+.26*r*sin(16.*t-4.*a),depth);
    vec3 c=vec3(49.,17.,2.8)*gold*(.8+.2*sin(14.*t-3.*a))
           +vec3(6.,.94,.018)*lip+vec3(12.,4.,.18)*wisp*smoothstep(.34,.7,t);
    c+=vec3(.011,.39,2.4)*(lip*3.6+.035*d)*(1.-smoothstep(.26,.51,h));
    float bloom=exp(-4.*length(vec2(p.x-.21,p.y-.58)));
    return (c+vec3(.43,.075,.005)*fringe)*fade+vec3(.29,.055,.006)*bloom+vec3(.07,.008,.001)*exp(-6.*length(p));
}
// Specks entrained in the updraft, extinguished before phase wrap.
vec3 sparks(vec2 p,float a){
    float sum=0.;
    for(int i=0;i<14;i++){
        vec3 b=hash33(vec3(27,i,72));
        float u=fract(a/6.2831853+b.x);
        float side=b.y>.5?1.:-1.;
        vec2 pos=vec2(side*(.22+.24*b.z*u)+.41*u*u+.062*sin(7.*u+17.*b.z),.09+1.29*u);
        vec2 d=p-pos;
        d.x-=d.y*(.63*u+.18*side+.34*cos(7.*u+17.*b.z));
        d.y*=.21+.56*b.y;
        float r=length(d)/(.0017+.003*b.z);
        sum+=smoothstep(.01,.2,u)*(1.-smoothstep(.32,.87,u))*(exp(-r*r)+.026*exp(-.23*r));
    }
    return sum*vec3(5.,.93,.059);
}
vec3 night(vec2 uv){
    vec3 c=vec3(.006,.016,.028)*(.8+fbm(uv*1.5,4));
    for(int i=0;i<22;i++){
        vec3 b=hash33(vec3(i,12,9));
        vec2 d=uv-(b.xy-.5)*vec2(4.,2.4);
        float r=.038+.17*b.z;
        c+=vec3(.026,.071,.098)*b.z*b.z*b.z*(1.-smoothstep(.49,1.43,length(d)/r));
    }
    return c;
}
vec3 render(vec2 uv,float a){
    vec3 ro=vec3(uv,3.),rd=vec3(0.,0.,-1.);
    // Conservative stride through the displaced match head. The slate recedes to the far cut.
    vec3 hit=raymarch(ro,rd,.7,6.,scaleStep);
#if DEBUG_MODE == 4
    return debugHeat(hit.z/64.);
#endif
    vec3 c=night(uv);
    if(hit.x>=0.){
        vec3 p=ro+hit.x*rd;
        vec3 n=calcNormal(p,.003);
#if DEBUG_MODE == 2
        return debugNormal(n);
#elif DEBUG_MODE == 3
        return debugIdColor(hit.y);
#endif
        c=mix(surface(p,n,a,hit.y),c,smoothstep(.4,2.4,-p.z));
    }
    c+=sparks(uv-anchor,a);
    c+=fire(uv-anchor,hit.x<0.?-1.:3.-hit.x,a);
    return tonemapAgXPunchy(c*exposure*vignette(uv,2.8));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 sum=vec3(0.);
    for(int i=0;i<AA;i++){
        vec2 uv=(2.*(fragCoord+aaOffset(i))-iResolution.xy)/iResolution.y;
        sum+=render(uv,6.2831853*fract(iTime/3.));
    }
    fragColor=vec4(linearToSrgb(sum/float(AA))+ditherTPDF(fragCoord,0),1.);
}
