// Acer • September embers
// @render time=0.12
#define DEBUG_MODE 0
const float exposure=1.05;
const float floorRGB=0.;
float sq(float x){return x*x;}
float bell(float x){return exp(-x*x);}
float cover(float d,float w){return 1.-smoothstep(-w,w,d);}

vec3 grove(vec2 p){
    float n=valueNoise(p*1.75)+.4*valueNoise(p*4.2);
    float gap=bell((p.x+.94-.38*p.y)*1.4)*bell((p.y-.78)*1.53);
    vec3 c=vec3(.003,.008,.014)+vec3(.018,.062,.054)*n*n*n;
    c+=vec3(.98,.58,.21)*gap*gap;
    for(int i=0;i<64;i++){
        vec2 u=hash22(vec2(i,12))*vec2(4.,2.5)-vec2(2,1.25);
        float h=hash12(u*41.);
        float r=length(p-u)-.045-.2*h;
        c+=mix(vec3(.038,.086,.076),vec3(.9,.72,.31),gap)*h*h*
          (cover(r,.012+.065*h)+.16*bell(r*33.))*(.55+.35*u.y);
    }
    return c;
}

// The veins fan from the collar, forking toward the trailing margin.
vec3 membrane(vec2 m,float u,float s,float edge,float z,float twist,float side){
    m+=vec2(3.1,1.6)*side;
    float fleck=valueNoise(m*37.);
    float grain=valueNoise(m*184.);
    float stain=valueNoise(m*12.)+.31*fleck+.14*grain;
    // Keep the vascular paths running longitudinally through the rounded tip.
    float cap=.277*sqrt(max(0.,1.-sq((u-.55)/.45)))*(.23+1.23*u);
    float extension=(.25+.095*(u-.75)-cap)*smoothstep(.72,.93,u);
    float fiber=(s+extension+.012*(fleck-.5)+.004*(grain-.5))/(.2+u);
    float vein=0., fluting=0., fine=0.;
    for(int j=0;j<12;j++){
        float k=float(j);
        float h=hash12(vec2(k,side));
        float path=.017+(.030+.002*h)*k+.115*sq(u)*(k*.112+.3);
        float dy=(fiber-path)*(.2+u);
        float sigma=.0024+.003*(1.-u)+.002*h;
        vein=max(vein,bell(dy/sigma));
        fluting+=bell((dy+.008)/.013)-.62*bell((dy-.01)/.012);
        float start=.19+.42*h;
        float b=max(0.,u-start);
        fine=max(fine,bell((dy-.08*b-.19*b*b)/.003)*smoothstep(0.,.09,b));
    }
    float spar=bell((s-.021)/.026);
    float curl=.52*sin(u*7.+side)+.25*sin(19.*u+7.*s)+.9*s+.19*fluting;
    float nz=cos(twist+curl);
    float key=max(0.,.74*nz+.48*sin(twist+curl)*side);
    float other=max(0.,-.74*nz-.48*sin(twist+curl)*side);
    float blush=smoothstep(.45,.88,u+.24*stain-.83*s+.09*side);
    float density=.55+.6*stain+.48*vein+.26*fine+.92*spar+.21*fluting;
    float damage=smoothstep(1.05,1.25,stain+.14*grain);
    float threads=valueNoise(vec2(fiber*310.,u*28.));
    density+=.54*threads+.13*grain+.33*vein+.18*fine;
    density+=.65*bell(s/.058);
    vec3 pigment=mix(vec3(.54,.46,.066),vec3(.37,.059,.012),blush);
    vec3 tau=exp(-density*mix(vec3(.59,.98,3.6),vec3(.97,3.33,4.8),blush));
    vec3 front=vec3(.14,.19,.24)*pigment+2.95*(key*tau+other*.42*pigment);
    vec3 back=vec3(.19,.25,.28)*pigment+2.95*(other*tau+key*.46*pigment);
    vec3 rad=shThinLeafTransfer(front,back,z>0.,floorRGB);
    rad*=mix(.045,1.,smoothstep(.18,.46,u))*(1.-.75*damage)*(.68+.57*grain);
    rad+=vec3(1.,.59,.23)*bell(edge/.005)*(.18+1.25*key);
    rad*=1.-.55*bell((s-.022)*46.);
    rad+=vec3(.72,.55,.28)*bell((s-.008)*190.)*(.38+.6*key);
    rad+=vec3(.45,.59,.74)*bell((sin(twist+curl)-.65)*7.)*(.1+.14*grain);
#if DEBUG_MODE == 5
    rad=z>0.?vec3(.1,.8,.24):vec3(.2,.28,1.);
#endif
    return rad;
}

vec3 seed(vec3 c,vec2 p,float side,float t,float px){
    float a=.64+.114*side+.051*sin(t+side*.7);
    vec2 axis=vec2(side*cos(a),-sin(a));
    vec2 q=vec2(dot(p,axis),dot(p,vec2(sin(a)*side,cos(a))));
    float x=q.x;
    float u=x/(1.78-.048*side);
    float bend=.155*sin(3.9*u)+.045*sin(t-3.*u)*u;
    float twist=side>0.? .39+.43*sin(t-2.*u)+.2*u:2.89-.48*cos(t+u);
    float z=cos(twist);
    float y=(q.y-bend)/abs(z);
    vec2 m=vec2(x,y);
    float wav=.012*sin(19.*u+side)+.009*(valueNoise(m*39.+side*5.)-.5)+.004*(valueNoise(m*137.)-.5);
    float w=.277*sqrt(max(0.,1.-sq((u-.55)/.45)))*(.23+1.23*u);
    float s=w-y;
    float d=max(max(.1-u,u-1.),(abs(y)-w+wav)*abs(z));
    if(d<px*2.){
        vec3 blade=membrane(m,u,s,d,z,twist,side);
        c=mix(c,blade,cover(d,px));
    }
    // Asymmetric fluted pericarp, continuous with the wing.
    vec2 e=(q-vec2(.19,.049))/vec2(.23,.148);
    e.y+=.23*e.x*e.x-.12*e.x;
    float r=length(e);
    if(r<1.3){
        vec3 pores=valueNoiseD(q*129.+side*43.);
        float ridge=sin(13.*e.y+2.*e.x*e.x+1.5*valueNoise(q*13.+side)+side);
        r+=.012*ridge+.023*(pores.x-.5);
        float h=sqrt(max(0.,1.-r*r));
        vec3 N=normalize(vec3(e.x*.68,e.y,h)+vec3(.13*pores.y,.18*ridge+.16*pores.z,0.));
        float l=max(0.,dot(N,vec3(-.54*side,.8,-.22)));
        float rim=pow(clamp(1.-h,0.,1.),3.);
        vec3 nut=mix(vec3(.17,.048,.008),vec3(.39,.29,.043),smoothstep(-.7,.83,e.y+.18*ridge+.39*pores.x));
        nut*=vec3(.13,.2,.27)+vec3(2.3,1.78,.94)*l;
        nut+=vec3(.88,.41,.07)*rim*(.27+1.7*l);
        nut+=vec3(.32,.44,.57)*pow(max(0.,dot(N,normalize(vec3(-side*.54,.45,.7)))),24.)*.52;
        nut+=vec3(1.,.63,.23)*bell((r-.976)*75.)*(.3+l);
        nut*=.58+.66*pores.x;
        nut*=.35+.65*smoothstep(.0,.095,abs(p.x));
        c*=1.-.8*cover(r-1.,.32);
        c=mix(c,nut,cover(r-1.,px*6.));
    }
    return c;
}

// Hanging water lens. Map the inverted canopy, dark horizon and sky reflections
// through a convex cap with a tapered neck at the point of attachment.
vec3 dew(vec3 c,vec2 v,float px){
    if(abs(v.x)>1.2 || abs(v.y)>1.68)return c;
    v.x*=1.+.64*sq(max(0.,v.y));
    v.y*=.91-.145*max(0.,v.y);
    float r=length(v);
    if(r>1.+px)return c;
    float h=sqrt(max(0.,1.-r*r));
    vec2 ray=-v*(.96+.6*h);
    vec3 lens=grove(ray+vec2(-.3,.19))*.63;
    lens*=.22+.78*smoothstep(-.28,.06,ray.y+.3*ray.x);
    lens+=vec3(.26,.072,.009)*smoothstep(.18,.48,ray.y)*h;
    lens+=vec3(.22,.34,.31)*smoothstep(.16,.68,v.y)*(.36+.5*h);
    lens+=vec3(.35,.52,.61)*pow(1.-h,3.);
    lens+=vec3(2.6,1.76,.74)*bell((r-.79)*9.)*bell((v.x-.32)*2.4)*cover(v.y,.1);
    lens+=vec3(8.,7.,5.)*bell(length((v-vec2(-.46,.42))*vec2(7.,10.)));
    lens+=vec3(3.)*bell(length(v-vec2(-.18,.53))*17.);
    return mix(c,lens,cover(r-1.,px));
}
vec3 shot(vec2 p,float t,float px){
    vec3 c=grove(p);
    p-=vec2(.075*sin(t),.55+.015*cos(t));
    float stem=p.x-.34*p.y-.29*p.y*p.y+.13*p.y*sin(t);
    float R=.019+.03*bell(p.y*17.);
    float sh=stem/R;
    vec3 bark=mix(vec3(.032,.009,.003),vec3(.46,.21,.024),cover(sh+.32,.73));
    bark+=vec3(.95,.75,.29)*bell((sh+.86)*11.);
    c=mix(c,bark*(.6+.65*valueNoise(p*vec2(240,41))),cover(max(abs(stem)-R,-p.y-.065),px));
    c=seed(c,p,-1.,t,px);
    vec2 drop=p-vec2(.225+.008*sin(2.*t-.6),-.352-.009*sin(t+.7));
    c=dew(c,drop/.069,px/.069);
    c=seed(c,p,1.,t,px);
    return tonemapAgXPunchy(exposure*c*exp(-.22*dot(p,p)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float t=6.2831853*mod(iTime,3.)/3.;
    vec2 p=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float px=2./iResolution.y;
    vec3 c=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 off=vec2(i%2,i/2)*.5-.25;
        c+=.25*shot(p+off*px,t,px*.66);
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1);
}
