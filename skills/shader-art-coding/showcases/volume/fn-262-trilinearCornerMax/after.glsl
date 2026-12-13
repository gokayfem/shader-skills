// The winter sound
// @render time=1.2
#define DEBUG_MODE 0 // 5 shows occupied cells along each sky ray
const float EXPOSURE = 1.16;
const float WATERLINE = .345;
const float BEACON_X = .71;
float bell(float x){return exp(-x*x);}
float rock(vec2 p){
    float n=0.,a=.5;
    for(int i=0;i<7;i++){
        n+=a*valueNoise(p);
        p=mat2(1.8,1.,-1.,1.8)*p+5.;
        a*=.53;
    }
    return n;
}
// Each column follows a magnetic field line. x varies fastest.
// The grid is in projected coordinates, with z increasing away from us.
vec4 layer(vec2 k,float z,float t){
    vec4 x=k.x+vec4(0,1,0,1)/400.;
    vec4 y=k.y+vec4(0,0,1,1)/120.;
    vec4 u=x+.17*sin(4.*x+z*8.+.2*sin(t))+.07*sin(x*9.-z*12.+.17*cos(t));
    vec4 base=.12+.155*sin(2.65*u+z*4.1-1.)+.87*z+.025*sin(u*12.+t);
    vec4 h=y-base;
    vec4 curtain=z-.54-.23*sin(2.5*u+.22*sin(t))-.13*sin(8.*u-.23*cos(t));
    vec4 ray=.68+.17*sin(80.*u+2.*t)+.15*sin(171.*u+t);
    vec4 fold=z-.28-.19*sin(u*3.2+.25*cos(t))- .08*sin(11.*u+z*5.+.3*sin(t));
    vec4 weight=max(vec4(0),1.-abs(curtain)*16.)+.32*max(vec4(0),1.-abs(fold)*19.);
    return weight*smoothstep(-.06,.025,h)*exp(-max(h,0.)*6.)*ray;
}
vec3 sky(vec2 p,float t){
    float mist=rock(p*vec2(2.,5.)+8.);
    vec3 col=mix(vec3(.095,.155,.23),vec3(.001,.003,.018),smoothstep(-.18,1.+.24*mist,p.y));
    col+=vec3(.34,.108,.038)*bell((p.x-.27)*1.55)*bell((p.y-.15)*4.);
    // Low wind-sheared haze catches the last light below the aurora.
    float cloud=rock(vec2(p.x*2.8,p.y*32.+.38*sin(p.x*4.))+vec2(11.+.06*sin(t),2.));
    col*=1.+.38*(cloud-.52)*bell((p.y-.31)*5.);
    vec2 s=p*50.;
    vec3 r=hash32(floor(s));
    float star=length(fract(s)-.15-.7*r.xy);
    col+=pow(r.z,42.)*(.77*bell(star*13.)+.036*bell(star*4.))*smoothstep(.2,.82,p.y);
    vec2 q=vec2((p.x-.43*p.y)/(1.+.28*p.y),p.y)*vec2(400,120);
    vec2 f=fract(q),k=floor(q)/vec2(400,120);
    vec4 w=vec4(1.-f.x,f.x,1.-f.x,f.x)*vec4(1.-f.y,1.-f.y,f.y,f.y);
    float occupied=0.;
    vec4 a=layer(k,0.,t);
    for(int i=1;i<=64;i++){
        float z=float(i)/64.;
        vec4 b=layer(k,z,t);
        float bound=trilinearCornerMax(a.x,a.y,a.z,a.w,b.x,b.y,b.z,b.w);
        if(bound>0.){
            // The integral in normalized depth equals the midpoint
            // because the ray holds both lateral weights fixed.
            occupied+=1.;
            float rho=dot(w,.5*(a+b));
            vec3 spectrum=mix(vec3(.008,.64,.285),vec3(.51,.058,.57),smoothstep(.24,.65,p.y-.82*z));
            col+=rho*spectrum*(.71+.29*sin(z*17.+t));
        }
        a=b;
    }
    if(DEBUG_MODE==5) return vec3(occupied/64.);
    return col;
}
float ridge(float x, float l){
    float h=.135-.095*l+(.42+.034*l)*bell((x+1.36-.47*l)*(2.7+.39*l))
           +(.335-.11*l)*bell((x-1.46-.26*l)*2.6);
    return h+.45*(rock(vec2(x*3.+15.*l,l*7.))-.42);
}
float relief(vec2 p,float l){
    vec2 q=p+vec2(l*14.,2.);
    q.x+=.077*sin(p.x*5.+l)*p.y+.025*valueNoise(q*9.)+.32*p.y*sin(4.*p.x+l);
    float v=0.,a=.115;
    q*=vec2(4.,1.8);
    for(int i=0;i<6;i++){
        v+=a*abs(valueNoise(q)-.5);
        q=mat2(1.97,.6,-.6,1.97)*q+2.;
        a*=.46;
    }
    return v;
}
vec3 massif(vec2 p,float l,float d){
    vec2 e=vec2(.0025,0.);
    float v=relief(p,l);
    vec2 slope=vec2(relief(p+e,l)-relief(p-e,l),relief(p+e.yx,l)-relief(p-e.yx,l))/.005;
    vec3 n=normalize(vec3(-slope+vec2(0.,.48+.35*exp(-d*18.)),1.));
    float light=max(0.,dot(n,normalize(vec3(-.82,.55,.19))));
    float shadow=1.;
    for(int i=1;i<=5;i++){
        float r=.006*float(i*i);
        shadow=min(shadow,smoothstep(-.55,.24,(v-relief(p+vec2(-.82,.55)*r,l))/r+.19));
    }
    float snow=smoothstep(.23,.68,n.y+.38*p.y+.25*exp(-d*14.)-.14);
    vec3 albedo=mix(vec3(.034,.048,.067),vec3(.52,.73,.94),snow);
    vec3 col=albedo*(vec3(.043,.076,.14)+light*shadow*vec3(.22,.32,.42));
    float fog=exp(-2.3*l)*(.26+.7*exp(-p.y*8.));
    return col+fog*vec3(.105,.151,.22);
}
vec3 viewSound(vec2 p,float t){
    vec3 col=vec3(0);
    bool terrain=false;
    for(int i=0;i<3;i++){
        float l=float(i);
        float d=ridge(p.x,l)-p.y;
        if(d>0.){col=massif(p,l,d); terrain=true;}
    }
    if(!terrain) col=sky(p,t);
    // Schist headland, descending toward the channel.
    float bank=.112*bell((p.x-.81)*3.)+.043*bell((p.x-1.4)*3.)+.082*(rock(vec2(p.x*6.,33.))-.45);
    float b=bank-p.y;
    if(b>0.){
        float stone=rock(vec2(p.x*44.,(p.y-.31*p.x)*68.));
        col=vec3(.011,.021,.032)*(.12+stone*stone);
        col+=vec3(.08,.12,.18)*smoothstep(.42,.72,stone)*exp(-24.*b);
    }
    for(int i=0;i<28;i++){
        vec3 r=hash33(vec3(i,6,4));
        vec2 a=vec2(.63+r.x*.98,.012+.021*r.y);
        vec2 hut=p-a;
        float k=length(hut);
        if(abs(hut.x)<.012 && hut.y>-.012 && hut.y<.015-.67*abs(hut.x))
            col=hut.y>.006 ? vec3(.068,.103,.157) : vec3(.018,.01,.009);
        col+=vec3(1.,.35,.052)*r.z*(2.1*bell(k*350.)+.072*bell(k*78.)+.009*bell(k*14.));
    }
    // A tapered, whitewashed beacon with gallery, cap and a ruby daymark.
    vec2 u=p-vec2(BEACON_X,.313);
    float x=abs(u.x);
    float radius=.023-.065*u.y;
    if(u.y<-.022 && x<radius && b<.008){
        float side=u.x/radius;
        float face=.18+.64*max(0.,.48*sqrt(max(0.,1.-side*side))-.84*side);
        col=vec3(.29,.4,.54)*face*smoothstep(-.01,.024,-b);
        if(abs(u.y+.067)<.021) col*=vec3(.68,.104,.066);
        col+=vec3(.4,.15,.036)*exp(28.*u.y);
        if(abs(u.x+.009)<.004 && abs(u.y+.114)<.009) col=vec3(.013,.017,.028);
    }
    if((x<.035 && abs(u.y+.023)<.005) || (x<.021 && abs(u.y)<.019)
        || (u.y>.015 && u.y<.039-abs(u.x)*.87) || (x<.002 && abs(u.y-.04)<.014))
        col=vec3(.003,.006,.013);
    if(x<.034 && u.y>-.021 && u.y<-.008 &&
       (abs(u.y+.01)<.0013 || fract(x*94.)<.17)) col=vec3(.005,.009,.012);
    if(x<.018 && abs(u.y)<.012 && abs(x-.009)>.0018) col=vec3(7.,3.6,.95);
    float range=length(u);
    vec3 lamp=vec3(1.,.43,.105);
    col+=lamp*(1.75*bell(range*48.)+.32*bell(range*17.)+.072*bell(range*6.));
    col+=lamp*.19*bell((u.y-.025*u.x)/(.006+.052*x))*exp(-x*4.)*smoothstep(.0,.07,-u.x);
    return col;
}
vec3 photograph(vec2 p,float t){
    if(p.y>=0.)return viewSound(p,t);
    float h=-p.y;
    vec2 st=p*vec2(11.,132.)/(h+.6);
    float w=.52*sin(5.2*st.y+.7*st.x-2.*t+5.*valueNoise(st*.54))
           +.28*sin(8.*st.y-.9*st.x-3.*t+6.*valueNoise(st))
           +.2*sin(12.*st.y+1.7*st.x-4.*t+4.*valueNoise(st*1.47));
    // Fade short waves toward the distant shore and at preview resolution.
    float resolved=smoothstep(.0,.29,h)*smoothstep(180.,560.,iResolution.y);
    float swell=valueNoise(st*.89+vec2(.43*sin(t),.72*cos(t)))-.5;
    w=w*(.11+.25*resolved)+.67*swell;
    return viewSound(vec2(p.x+w*.033,abs(h+w*(.008+.24*h))),t)*(.53-.48*h+.13*w);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 sum=vec3(0);
    for(int i=0;i<4;i++){
        vec2 p=(2.*(fragCoord+fract((float(i)+.5)*vec2(.25,.75))-.5)-iResolution.xy)/iResolution.y;
        p.y+=WATERLINE;
        vec3 col=photograph(p,TAU*fract(iTime/3.));
        float vignette=1.-.36*dot(p*vec2(.45,.66),p*vec2(.45,.66));
        sum+=tonemapAgX(col*EXPOSURE*max(.38,vignette));
    }
    fragColor=vec4(linearToSrgb(.25*sum),1.);
}
