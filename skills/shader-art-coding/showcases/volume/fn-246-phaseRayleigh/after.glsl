// Typhoon at the terminator — night pass
// @render time=0.25
const float altitude=310.0;
const float arc=0.022; // solar elevation excursion in radians
const float R = 6371.0;
const vec3 beta = vec3(0.0058,0.0135,0.0331);
float field(vec2 p){
    float h=0.0, w=0.5;
    for(int i=0;i<8;i++){
        h+=w*(valueNoise(p)-0.5);
        p=mat2(1.71,1.09,-1.09,1.71)*p+21.5;
        w*=0.57;
    }
    return h;
}

// Spiral rain bands tighten into a raised eyewall. Distances in km.
float weather(vec2 p,float t){
    vec2 d=p-vec2(-109,534);
    float r=length(d);
    float vapor=field(p/24.0+16.2);
    float billow=field(p/9.1+4.0);
    float angle=2.38*log(1.0+r/55.0)+0.021*sin(t);
    d+=smoothstep(8.0,105.0,r)*vec2(vapor,field(p/39.0))*19.0;
    vec2 q=mat2(cos(angle),sin(angle),-sin(angle),cos(angle))*d;
    float folds=field(q/vec2(130,51)+35.0);

    float stream=field(q/vec2(80,22)+14.0);
    float ring=r+vapor*7.0+folds*8.0+billow*4.0;
    float wall=exp(-abs(ring-21.0)*0.086);
    float cover=0.77-0.004*r+1.14*folds+0.54*vapor+0.31*billow+0.58*stream;
    float deck=field(p/vec2(225,90)+1.0)*1.55+vapor*0.63+0.22*billow-0.135;
    float density=max(0.0,max(cover+wall*0.81,deck)*smoothstep(8.5,17.0,ring));
    return density/(1.0+0.19*density);
}
vec3 globe(vec2 p,float t,float px){
    float land=field(p/330.0+12.0)+0.055;
    land-=0.48*(1.0-smoothstep(95.0,245.0,length(p-vec2(-110,545))));
    float town=field(p/49.0+4.0);
    float hub=smoothstep(0.0,0.016,land)*exp(-13.0*abs(land-0.028))*smoothstep(-0.04,0.34,town);
    float streets=abs(field(p/14.0+1.0));
    float build=valueNoise(p*0.64);
    float lights=hub*(0.043+1.55*pow(build,5.0)+0.38*exp(-46.0*streets));
    lights=mix(lights,hub*0.164,smoothstep(1.5,6.0,px));
    vec3 night=mix(vec3(0.001,0.005,0.013),vec3(0.003,0.006,0.01),smoothstep(-0.01,0.01,land));
    night+=lights*vec3(3.4,1.05,0.22)+hub*hub*vec3(0.11,0.032,0.012);
    vec2 c=p*0.974+vec2(1.3*cos(t),0.65*sin(t));
    float h=weather(c,t);
    vec2 key=vec2(0.56,0.83);
    float slope=h-weather(c+key*2.1,t);
    float shadow=weather(c+key*10.0,t);
    float bright=clamp(0.27+1.9*slope+0.86*(h-shadow),0.03,1.68);
    vec3 cloud=vec3(0.01,0.022,0.053)+vec3(0.21,0.31,0.49)*bright*(0.35+h);
    // A longer, softer penumbra from the neighbouring cloud bank.
    float bank=weather(c+key*23.0,t);
    cloud*=exp(-0.78*max(0.0,bank-h));
    cloud+=vec3(0.097,0.063,0.041)*bright*bright*smoothstep(0.35,1.28,h);
    cloud+=vec3(0.20,0.066,0.016)*hub*exp(-2.5*h);
    return mix(night*exp(-shadow),cloud,1.0-exp(-3.8*h));
}
vec3 stars(vec2 uv){
    vec2 cell=uv*49.0;
    vec2 id=floor(cell);
    float r=length(fract(cell)-0.2-0.6*hash22(id))*11.0;
    float power=pow(hash12(id+7.1),29.0);
    return vec3(0.71,0.82,1.0)*power*(0.065*exp(-r*r*1.9)+0.009*exp(-r*r*0.26));
}
vec3 orbit(vec2 uv,float t){
    float pitch=0.426;
    vec3 up=vec3(0.0,cos(pitch),sin(pitch));
    vec3 forward=vec3(0.0,-sin(pitch),cos(pitch));
    vec3 rd=normalize(forward*1.38+up*uv.y+vec3(uv.x,0,0));
    vec3 ro=vec3(0,R+altitude,0);
    float sx=0.257+0.011*cos(t);
    float dep=acos(R/ro.y)-0.012-arc*sin(t);
    vec3 sun=vec3(sin(sx)*cos(dep),-sin(dep),cos(sx)*cos(dep));
    float b=-dot(ro,rd), disc=b*b-(ro.y-R)*(ro.y+R);
    float span=sqrt(max(0.0,disc+2.0*R*90.0+8100.0));
    float start=b-span, end=b+span;
    vec3 back=vec3(0.0004,0.0008,0.002)+stars(uv);
    float a=length(rd-sun);
    if(disc>0.0){
        end=b-sqrt(disc);
        back=globe((ro+rd*end).xz+vec2(4.0*sin(t),2.0*cos(t)),t,end*R/(1.38*iResolution.y*sqrt(disc)));
    }else{
        back+=vec3(1.0,0.89,0.68)*(1.0-smoothstep(0.004,0.005,a))*300.0;
    }
    vec3 tr=vec3(1), air=vec3(0);
    float ds=(end-start)/32.0;
    // Angle is constant along the camera ray. Integrate both optical paths.
    float phase=phaseRayleigh(dot(rd,sun));
    for(int i=0;i<32;i++){
        vec3 x=ro+rd*(start+(float(i)+0.5)*ds);
        float h=length(x)-R;
        float depth=ds*exp(-max(h,0.0)/8.0);
        float below=max(-dot(x,sun),0.0);
        float clearance=length(x+below*sun)-R;
        float vis=smoothstep(-0.005*below,0.005*below+0.01,clearance);
        vec3 light=vec3(0);
        for(int j=0;j<12;j++){
            float z=length(x+sun*(float(j)+0.5)*45.0)-R;
            light+=beta*45.0*exp(-max(z,-20.0)/8.0);
        }
        vec3 trans=exp(-beta*depth);
        air+=tr*(1.0-trans)*vis*exp(-light)*phase*27.0*vec3(0.59,0.92,1.6);
        tr*=trans;
    }

    float rise=acos(R/ro.y)-dep;
    float flash=smoothstep(-0.004,0.019,rise);
    vec2 delta=vec2(rd.x-sun.x,rd.y-sun.y);
    vec3 rel=rd/dot(rd,forward)-sun/dot(sun,forward);
    float dy=dot(rel,up)*0.968-0.251*rel.x;
    float streak=exp(-abs(dy)*525.0-abs(delta.x)*9.0);
    float spikes=pow(abs(cos(6.0*atan(dy,abs(dot(rel,vec3(0.968,0,0))+0.251*dot(rel,up))+0.00001))),14.0);
    float glare=spikes*1.18*exp(-a*44.0)+0.00066/(a*a+0.000018)+streak*0.27;
    vec3 bloom=mix(vec3(1,0.19,0.025),vec3(1,0.60,0.24),flash);
    return air+tr*back+bloom*glare*flash;
}
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 uv=(fragCoord-0.5*iResolution.xy)/iResolution.y;
    uv=mat2(0.968,0.251,-0.251,0.968)*uv;
    vec3 c=vec3(0);
    for(int j=0;j<4;j++){
        vec2 offset=vec2(0.125,0.375);
        if(j==1) offset=vec2(-0.375,0.125);
        if(j==2) offset=vec2(-0.125,-0.375);
        if(j==3) offset=vec2(0.375,-0.125);
        c+=0.25*tonemapAgX(orbit(uv+offset/iResolution.y,2.0*PI*fract(iTime/3.0)));
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1);
}
