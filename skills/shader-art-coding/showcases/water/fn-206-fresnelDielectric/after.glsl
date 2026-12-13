// Morpho | First light
// @render time=0.25
const float waterIndex=1.333;
const int samples=32;
float phase;
vec3 sun;
const vec3 amber=vec3(1.,.49,.145);
const vec3 hero=vec3(-.235,0.,.566);
const float radius=.628;

// Distant black-eyed Susan, imaged upside down through the water.
vec3 bloom(vec3 d,vec3 bg){
    if(d.y<.15)return bg;
    vec2 p=d.xz/d.y-vec2(-.04+.075*sin(phase),-.183+.018*cos(phase));
    float stem=abs(p.x+.13*p.y+.14*p.y*p.y);
    if(p.y<0.)bg=mix(bg,vec3(.021,.083,.014),1.-smoothstep(.009,.019,stem));
    p.y*=1.18;
    float r=length(p);
    if(r>.54)return bg;
    float a=atan(p.y,p.x+1e-7);
    for(int i=0;i<2;i++){
        float u=a*2.228169+.5*float(i)+.13*sin(5.*a);
        float h=hash12(vec2(mod(floor(u+.5),14.),float(i)));
        float f=fract(u+.5)-.5;
        float t=r/(.337+.146*h-.046*float(i));
        float w=f*(.87+.24*h);
        float edge=length(vec2((t-.49)*2.,w*2.37))+.04*sin(f*18.);
        float folds=(.61+.23*cos(10.*f+2.*t)+.09*sin(29.*f+h)+.07*cos(f*53.))*(1.-.56*smoothstep(.24,.42,abs(f)));
        vec3 petal=mix(vec3(.45,.051,.001),vec3(5.6,1.67,.015),smoothstep(.18,.9,t))*folds*(.36+.64*float(i));
        bg=mix(bg,petal,1.-smoothstep(.95,1.015,edge));
    }
    // Spiral rows of pollen-bearing florets
    vec2 florets=vec2(13.*a+180.*r,21.*a-150.*r)/6.283185;
    vec2 seed=floor(florets);
    float pollen=1.-smoothstep(.07,.44,length(fract(florets)-.5));
    vec3 disc=vec3(.027,.006,.002)+vec3(2.4,.74,.02)*pollen*(.14+hash12(seed))*smoothstep(.012,.09,r);
    return mix(disc,bg,smoothstep(.096,.104,r+.009*sin(36.*a)));
}
vec3 dawn(vec3 d){
    float l=max(dot(d,sun),0.);
    float v=valueNoise(d*5.+vec3(.12*sin(phase),0.,0.));
    float a=v+.46*valueNoise(13.*d)+.24*valueNoise(32.*d);
    vec3 col=mix(vec3(.001,.009,.013),vec3(.065,.22,.19),v*v);
    col+=vec3(.31,.48,.66)*smoothstep(.93,1.25,a);
    col+=amber*(.08+4.*pow(l,9.))*smoothstep(.8,1.16,a);
    col+=amber*(1.3*pow(l,32.)+38.*pow(l,390.)+3100.*pow(l,4200.));
    return col*mix(.18,1.,smoothstep(-.17,.17,d.z));
}
// Far hedgerow seen beyond the scalloped margin.
vec3 hedge(vec2 p){
    vec3 col=vec3(.002,.012,.016);
    float glow=exp(-2.*length(p-vec2(-1.22,.87)));
    col+=glow*vec3(1.26,.43,.055);
    col*=.43+.64*valueNoise(p*3.+.05*sin(phase))+.26*valueNoise(p*7.);
    col+=vec3(.004,.026,.023)*valueNoise(p*5.);
    for(int i=0;i<38;i++){
        vec2 seed=hash22(vec2(float(i),32.));
        vec2 pos=vec2(4.*seed.x-2.,.15+seed.y);
        float r=.032+.174*hash12(seed*48.);
        float d=length(pos-p)/r;
        vec3 tint=mix(vec3(.05,.19,.22),amber,exp(-abs(pos.x+1.23)*1.8));
        col+=tint*(1.-smoothstep(.86,1.12,d))*(.014+pow(seed.y,4.)*.55)*(.73+.4*d*d);
    }
    return col;
}
// Two adjacent courses overlap. Each scale has a fluted face and toothed lip.
vec3 wing(vec2 p,vec3 view){
    float x=p.x+.47*p.y;
    float y=p.y-.29*p.x+.11*sin(2.3*x)+.13*valueNoise(p*2.);
    vec2 q=vec2(x*12.,y*10.);
    float lane=floor(q.x);
    vec3 col=vec3(0.);
    float hue=sin(y*5.+1.2*x+2.*view.x+0.31*sin(phase))*.5+.5;
    float flash=pow(max(0.,cos(2.4*y+.7*x+view.y*2.+.34*sin(phase))),6.);
    float vein=min(abs(y+.69),min(abs(y-.54),abs(y-.54-max(0.,x-.39)*.56)));
    float band=abs(x-.78+.22*sin(3.*y)+.22*valueNoise(5.*p));
    for(int k=0;k<2;k++){
        float i=lane+1.-float(k);
        float row=q.y+.45*sin(i*1.7)+.2*sin(q.x*1.3);
        vec2 id=vec2(i,floor(row));
        vec2 h=hash22(id);
        vec2 f=vec2(q.x-i,fract(row)-.5);
        f.y+=.08*(h.x-.5)+.09*f.x*(h.y-.5);
        float tip=f.x-.29-.37*h.y+1.31*f.y*f.y+.052*cos(f.y*24.+h.x);
        float edge=max(tip,abs(f.y)-.48);
        float rib=.5+.5*cos(32.*f.y+1.8*h.y);
        float relief=(.35+.65*smoothstep(-.92,-.25,f.x))*(.48+.48*cos(3.2*f.y)+.15*rib);
        vec3 pigment=mix(vec3(.009,.035,.28),vec3(.002,.37,.48),hue);
        pigment=mix(pigment,vec3(.96,.34,.032),1.-smoothstep(.105,.17,band+.1*h.x));
        pigment=mix(vec3(.008,.005,.017),pigment,smoothstep(.018,.086,vein-.026*h.y));
        vec3 face=pigment*(.33+h.x*h.x*1.42)*(.29+1.9*flash)*relief;
        face+=vec3(.27,.6,.86)*(.17+.95*flash)*smoothstep(-.103,0.,tip)*h.y;
        float lip=smoothstep(-.14,0.,tip);
        float blaze=pow(max(0.,cos(f.y*3.+h.x*3.+view.x*3.)),14.);
        face+=amber*(.22*pow(h.x,14.)*rib+1.7*lip*blaze*h.y*h.y);
        face*=.77+.23*cos(f.y*23.+h.x);
        col=mix(col,face,1.-smoothstep(-.04,.018,edge));
    }
    return col;
}
float shade(vec2 p,vec3 c,float r){
    vec2 v=(p-c.xy)/r;
    float contact=length(v)-sqrt(1.-c.z*c.z/(r*r));
    vec3 u=vec3(v,-c.z/r);
    float shadow=length(cross(u,sun));
    // Concentrated light along the downstream edge of the footprint.
    vec2 delta=v+1.09*sun.xy;
    float focus=length(delta*vec2(1.,1.65));
    return (.055+.945*smoothstep(.0,.53,abs(contact)))*(.18+.82*smoothstep(.68,1.34,shadow)+8.6*exp(-12.*focus*focus));
}
const vec3 smallDrop=vec3(.76,-.41,.171);
const vec3 bead=vec3(1.243,-.67,.057);
vec3 ground(vec2 p,vec3 v){
    return wing(p,v)*shade(p,hero,radius)*shade(p,smallDrop,.192)*shade(p,bead,.078);
}
vec3 outside(vec3 o,vec3 d){
    if(d.z<-.001){
        vec2 p=o.xy-o.z*d.xy/d.z;
        float edge=1.23+.13*sin(p.x*4.)+.06*p.x-p.y;
        if(edge>0.){
            // Filter the distant margin in the secondary image.
            float clarity=smoothstep(.0,.32,edge);
            return mix(bloom(d,dawn(d)),ground(p,-d),clarity);
        }
    }
    return bloom(d,dawn(d));
}
bool dew(vec3 o,vec3 ray,vec3 c,float r,out vec3 color){
    vec3 p=o-c;
    float b=dot(p,ray);
    float disc=b*b-dot(p,p)+r*r;
    if(disc<=0.)return false;
    vec3 h=o-ray*(b+sqrt(disc));
    if(h.z<=0.)return false;
    vec3 n=(h-c)/r;
    float F=fresnelDielectric(max(-dot(ray,n),0.),1.,waterIndex);
    color=F*outside(h,reflect(ray,n));
    vec3 t=refract(ray,n,1./waterIndex);
    float weight=1.-F;
    for(int j=0;j<4;j++){
        vec3 hit=h-2.*dot(h-c,t)*t;
        if(hit.z<=0.){
            color+=weight*ground(h.xy-t.xy*h.z/t.z,-t);
            break;
        }
        vec3 m=(hit-c)/r;
        float G=fresnelDielectric(max(dot(m,t),0.),waterIndex,1.);
        if(G<1.)color+=weight*(1.-G)*outside(hit,refract(t,-m,waterIndex));
        weight*=G;
        if(weight<.001)break;
        t=reflect(t,m);
        h=hit;
    }
    return true;
}
vec3 photo(vec2 uv,vec2 lens){
    float c=.242+.025*sin(phase);
    float s=sqrt(1.-c*c);
    float yaw=.098*cos(phase);
    vec3 right=vec3(cos(yaw),sin(yaw),0.);
    vec3 dir=vec3(-s*right.y,s*right.x,-c);
    vec3 up=cross(right,dir);
    vec3 o=right*uv.x+up*(uv.y+.45)+dir*(-.27);
    vec3 ray=normalize(dir+.006*(lens.x*right+lens.y*up));
    vec3 col;
    if(dew(o,ray,hero,radius,col))return col;
    if(dew(o,ray,smallDrop,.192,col))return col;
    if(dew(o,ray,bead,.078,col))return col;
    vec2 p=o.xy-ray.xy*o.z/ray.z;
    if(p.y>1.23+.13*sin(p.x*4.)+.06*p.x)return hedge(uv);
    return ground(p,-ray);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.);
    sun=normalize(vec3(-.68+.12*sin(phase),.78,1.14));
    vec3 col=vec3(0.);
    for(int j=0;j<samples;j++){
        float f=float(j)+.5;
        vec2 lens=sqrt(f/float(samples))*vec2(cos(2.4*f),sin(2.4*f));
        vec2 off=fract(f*vec2(.754877,.56984))-.5;
        vec2 uv=(2.*(fragCoord+off)-iResolution.xy)/iResolution.y;
        col+=tonemapAgX(photo(uv,lens)*1.39/(1.+.21*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(col/float(samples))+ditherTPDF(fragCoord,0),1.);
}
