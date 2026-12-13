// Trousseau | hand laid gold and step-cut tourmaline
// @render time=0.35
#define SAMPLES 32
const float span=1.65;
const float row=1.24;
const float lift=.314;
const float pi=3.14159265;
const vec3 alloy=vec3(1.,.55,.185);
float px;
vec3 V,L;
float edge(float d){return 1.-smoothstep(-px,px,d);}
float sat1(float v){return clamp(v,0.,1.);}
float gaussian(float x){return exp(-x*x);}
vec2 unit2(vec2 a){return a*inversesqrt(max(1.e-10,dot(a,a)));}
vec2 perp2(vec2 a){return vec2(-a.y,a.x);}

// Reflected strips of the studio and a large, cool window.
vec3 room(vec3 R,float blur){
    float band=R.x+.32*R.y;
    float window=smoothstep(.23-blur,.23+blur,R.z)*smoothstep(.29-blur,.29+blur,-band);
    float rim=gaussian((band-.69)/(.048+blur))*sat1(2.*R.z+.6);
    float top=gaussian((R.y-.84)/(.032+blur));
    return vec3(.033,.023,.018)+vec3(.16,.11,.08)*sat1(-R.y)
          +vec3(.85,.94,1.15)*window*(2.9+2.*R.y)
          +vec3(5.,3.7,2.8)*rim+vec3(2.8,3.,3.5)*top;
}
vec3 metal(vec3 n,float seed,float rough){
    vec3 R=reflect(-V,n);
    float k=max(0.,dot(n,L));
    vec3 f=mix(alloy,vec3(1.),pow(1.-sat1(dot(n,V)),5.));
    return f*(room(R,rough)+.24*k+5.*pow(max(dot(R,L),0.),28.))*(.53+.72*seed);
}

// A round bundle wound with a finer, oblique, corrugated strip.
vec3 wire(vec3 bg,float d,float radius,vec2 T,float turns,float seed,float altitude){
    float gap=abs(d)-radius;
    float castGap=abs(d+dot(perp2(T),L.xy)*altitude)-radius;
    bg*= (1.-.72*exp(-max(0.,gap)*111.))*(1.-.78*exp(-max(0.,castGap)*42.));
    if(gap>px)return bg;
    float a=clamp(d/radius,-.995,.995);
    float phase=turns+.42*asin(a);
    float c=cos(2.*pi*phase);
    float s=sin(2.*pi*phase);
    float z=sqrt(1.-a*a);
    vec3 N=vec3(perp2(T)*a,z);
    vec3 across=vec3(perp2(T)*z,-a);
    N=normalize(N+(.38*s-.09*s*c)*(vec3(T,0.)+.58*across)+.16*(seed-.5)*across);
    vec3 gold=metal(N,seed,.145)*(.66+.34*c)*(.45+.55*z);
    return mix(bg,gold,edge(gap));
}
float cut8(vec2 p){
    p=abs(p);
    return max(max(p.x,p.y),.7353*(p.x+p.y));
}
vec2 facet(vec2 p){
    vec2 a=abs(p);
    if(.7353*(a.x+a.y)>max(a.x,a.y))return sign(p)*.707107;
    return a.x>a.y?vec2(sign(p.x),0.):vec2(0.,sign(p.y));
}
vec3 jewel(vec3 bg,vec2 p,float seed,float id){
    vec2 size=vec2(.222,.143);
    vec2 b=p/size;
    float r=cut8(b);
    // Offset each supporting plane in physical units for even rim width.
    vec2 straight=abs(p)-size;
    vec2 diag=vec2(.7353)/size;
    float bevel=(dot(diag,abs(p))-1.)/length(diag);
    float dist=max(bevel,max(straight.x,straight.y));
    vec2 F=sign(p)*(dist==bevel?unit2(diag):
        (straight.x>straight.y?vec2(1,0):vec2(0,1)));
    bg*=1.-.92*exp(-max(0.,cut8((p+.043*L.xy)/size)-1.28)*5.);
    if(r>1.55)return bg;
    // Rolled bezel with darkened solder line and granulated outer edge.
    float a=clamp((dist-.009)/.016,-.99,.99);
    vec3 rim=metal(vec3(a*F,sqrt(1.-a*a)),seed,.09);
    bg=mix(bg,alloy*(.085+.095*seed),edge(dist-.042));
    bg=mix(bg,rim,edge(dist-.026));
    vec2 oct=facet(b);
    vec2 tangent=perp2(oct);
    float len=abs(oct.x*oct.y)>.1?.278:.36;
    float u=dot(b,tangent);
    float stepLen=2.*len/(abs(oct.y)>.95?6.:4.);
    vec2 bead=vec2((fract(u/stepLen)-.5)*stepLen*length(tangent*size),dist-.032);
    float m=length(bead)/.010;
    vec2 beadAxis=unit2(oct/size);
    vec3 nb=vec3(unit2(bead.x*perp2(beadAxis)+bead.y*beadAxis)*min(m,1.),sqrt(max(0.,1.-m*m)));
    bg=mix(bg,metal(nb,seed,.11),edge((m-1.)*.010));
    if(dist>px)return bg;
    // Three crown steps, a broad table, and nested virtual pavilion facets.
    float slope=r<.61?0.:(r<.77?.29:(r<.91?.55:.88));
    vec3 N=normalize(vec3(unit2(facet(b)/size)*slope,1.));
    vec3 R=reflect(-V,N);
    vec3 ray=refract(-V,N,.612);
    vec2 inner=b+ray.xy*vec2(.56,.9);
    vec2 face=facet(inner);
    float depth=cut8(inner);
    float stair=floor(depth*5.);
    float channel=dot(perp2(face),inner);
    float split=step(.0,channel+.16*(fract(depth*5.)-.5));
    vec3 bounce=normalize(vec3(face*(.43+.145*stair)+perp2(face)*(.31*split-.15),1.));
    vec3 path=reflect(ray,bounce);
    float glow=.08+.74*gaussian((path.x+.23)*3.)+2.2*gaussian((path.y-.71)*6.);
    float veil=valueNoise(35.*p+id);
    float flaw=valueNoise(p*vec2(38.,245.)+veil*3.);
    vec3 body=vec3(.004,.41,.285)*glow*(.52+.67*veil)
             *(.46+.54*fract(depth*5.))*(.73+.29*split);
    body+=vec3(.08,.25,.16)*smoothstep(.76,.94,flaw);
    vec3 crystal=body+.067*room(R,.025)+vec3(4.)*pow(max(0.,dot(R,L)),160.);
    crystal*=.36+.64*smoothstep(0.,.055,1.-r);
    return mix(bg,crystal,edge(dist));
}

// Satin-stitch fans in the negative spaces above and below the crossings.
// Each thread follows its own ray from the base to a scalloped edge.
vec3 fan(vec3 bg,vec2 p,float seed){
    if(p.y<.07 || p.y>.458 || abs(p.x)>.36)return bg;
    float angle=atan(p.x,p.y-.064);
    float a=floor(angle*21.+.5)/21.;
    vec2 axis=vec2(sin(a),cos(a));
    float u=dot(p-vec2(0,.064),axis);
    float d=dot(p-vec2(0,.064),perp2(axis));
    float l=.358-.13*abs(a)-.042*(1.-cos(13.*a));
    float mask=max(max(.089-u,u-l),abs(d)-u*.0235);
    float h=d/max(.001,u*.024);
    float sheen=gaussian((dot(axis,L.xy)-.12+1.15*(u-.21)) * 4.);
    float rib=.18+.82*sqrt(max(0.,1.-h*h));
    vec3 thread=mix(vec3(.009,.048,.064),vec3(.028,.32,.325),sheen);
    thread*=rib*(.52+seed)*(.5+.5*smoothstep(.1,.3,u));
    thread*=1.-.68*smoothstep(l-.017,l,u);
    return mix(bg,thread,edge(mask));
}

vec3 embroidery(vec2 p,float time){
    float fold=2.7*p.y+1.85*p.x-time;
    float bend=cos(fold);
    float center=floor(p.x)+.5;
    float lock=1.-smoothstep(.26,.48,abs(p.x-center));
    float roll=.044*sin(fold)+.009*sin(6.*p.x+time);
    p.y+=mix(roll,.044*sin(1.85*center-time)+.009*sin(6.*center+time),lock*(1.-smoothstep(.24,.48,abs(p.y))));
    float nap=valueNoise(p*9.);
    p+=.003*vec2(nap,valueNoise(p*17.));
    float tilt=mix(bend,cos(1.85*center-time),lock*(1.-smoothstep(.19,.28,abs(p.y))));
    V=normalize(vec3(.08+.21*tilt,-.26+.19*tilt,1.));
    L=normalize(vec3(-.64+.18*sin(time),.64+.18*bend,.69+.34*bend));
    float seed=valueNoise(p*211.);
    vec2 loom=p*vec2(136.,164.);
    float weft=sin(2.*pi*loom.y+1.2*sin(pi*loom.x)+1.6*nap);
    float warp=cos(2.*pi*loom.x+sin(pi*loom.y));
    vec3 col=vec3(.005,.026,.045)*(.72+.29*weft+.22*warp+.68*seed)*(.48+nap);
    vec2 q=domRepeatMirror(p,vec2(1.,row));
    float parity=1.-2.*mod(floor(p.y/row+.5),2.);
    float y=q.y*parity;
    vec2 e=vec2(fract(p.x)-.5,y);
    col=fan(col,vec2(p.x-floor(p.x+.5),abs(y)),seed);
    col=jewel(col,e,seed,floor(p.x)*17.);
    float crest=lift*sin(pi*q.x)*parity;
    float grad=lift*pi*cos(pi*p.x)*parity;
    // Alternate over and under at successive crossings. The order
    // changes midway between crossings, where the bundles are disjoint.
    for(int i=0;i<2;i++){
        float side=(i==0?-1.:1.)*sign(cos(pi*p.x));
        float k=side*grad;
        vec2 T=unit2(vec2(1.,k));
        float d=(y-side*crest)*T.x;
        float arc=p.x+.032*sin(2.*pi*p.x)+d*T.y;
        float u=arc*47.+.12*nap;
        float height=.037+(i==1?.062*gaussian(d/.13)*gaussian(crest/.13):0.);
        col=wire(col,d,.034,T,u,seed,height);
        col=wire(col,d-.053,.015,T,-arc*62.,seed,height*.66);
        col=wire(col,d+.053,.015,T,-arc*62.,seed,height*.66);
        // Paired couching stitches, offset from the high point.
        float seam=abs(fract(p.x+.5)-.5)-.275;
        float local=seam+sign(p.x-floor(p.x+.5))*d*T.y;
        float tie=abs(abs(local)-.007)-.0047;
        float crossD=max(tie,abs(d)-.073);
        float a=clamp(d/.074,-.998,.998);
        vec3 N=vec3(perp2(T)*a,sqrt(1.-a*a));
        vec3 thread=vec3(.47,.155,.037)*(.29+seed)*(.38+.72*max(0.,dot(N,L)));
        thread+=alloy*1.6*gaussian((a+.27)*4.);
        col*=1.-.68*exp(-max(0.,crossD)*226.);
        col=mix(col,thread,edge(crossD));
    }
    float hem=abs(y)-.516;
    col=wire(col,hem,.023,vec2(1,0),p.x*44.,seed,.029);
    col=wire(col,hem+.05,.012,vec2(1,0),-p.x*54.,seed,.015);
    float pool=gaussian((p.x-.51+.26*sin(time))*.97);
    return col*(.66+.45*bend)*(.64+.54*nap)*(.34+1.17*pool);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(fragCoord-.5*iResolution.xy)/iResolution.y;
    float t=2.*pi*fract(iTime/3.);
    px=.36*span/iResolution.y;
    vec3 sum=vec3(0.);
    float blur=.65/iResolution.y+.008*pow(abs(uv.y+.16*uv.x)*1.65,2.);
    for(int j=0;j<SAMPLES;j++){
        float a=2.39996*float(j);
        vec2 lens=vec2(cos(a),sin(a))*sqrt((float(j)+.5)/float(SAMPLES));
        vec2 st=uv+blur*lens;
        vec2 p=mat2(.975,-.222,.222,.975)*vec2(st.x,1.16*st.y)*span/(1.-.23*st.y)
              +vec2(.5+.037*cos(t),.027*sin(t));
        vec3 c=embroidery(p,t);
        sum+=tonemapAgXPunchy(c*1.85*(1.-.45*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(sum/float(SAMPLES))+ditherTPDF(fragCoord,0),1.);
}
