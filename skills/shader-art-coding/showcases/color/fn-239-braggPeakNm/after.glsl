// ARGUS | train feather, drifting in window light
// @render time=0.04
const float INDEX=1.48;
const float SWAY=0.186;
const float DENSITY=47.0;

float bell(float x){return exp(-x*x);}
float below(float x,float s){return 1.0-smoothstep(-s,s,x);}
vec3 spectral(float nm){
    vec3 v=(nm-vec3(612,536,458))/vec3(40,33,29);
    return exp(-0.5*v*v);
}
// Soft defocused plumage behind the train
vec3 covert(vec2 u,float t){
    vec2 p=rot2(0.35)*(u+vec2(0.02*sin(t),0.0));
    float b=p.y-0.31*p.x+0.39*p.x*p.x;
    float f=gradientNoise(vec2(p.x*1.7,b*16.0));
    float g=gradientNoise(vec2(p.x*0.7,b*3.5));
    vec3 c=mix(vec3(0.002,0.007,0.012),vec3(0.039,0.054,0.024),smoothstep(-0.2,0.72,g));
    return c*(0.52+0.33*f)*smoothstep(0.65,1.9,length(u));
}
vec3 feather(vec2 uv,float t){
    vec2 p=rot2(1.21)*(uv-vec2(0.31,0.065))*1.075;
    p.x+=0.025*sin(2.3*p.y-t)+0.054*p.y*p.y;
    p.y+=0.014*cos(t);
    float x=abs(p.x), y=p.y;
    float side=sign(p.x);
    float z=max(y+0.24,0.0);
    float arch=length(vec2(x,0.92*z));
    float b=arch-0.44*y;
    // Continuous crown coordinate with the split hidden under the shaft
    float s=side*((b-0.1056)*1.55*atan(x,0.92*z+0.00001)-min(y+0.24,0.0)*2.08);
    float drift=gradientNoise(vec2(3.6*p.x,4.8*y));
    float fringe=smoothstep(0.68,1.1,b);
    float split=gradientNoise(vec2(b*14.0,1.6*y+p.x*2.0));
    float row=b*DENSITY+split*(0.58+0.84*fringe)+0.075*sin(13.0*s+9.0*b)+0.41*drift+0.039*gradientNoise(vec2(17.0*s,b*13.0));
    float id=floor(row);
    vec3 h=hash32(vec2(id,7.0));
    float v=fract(row)-0.5;
    float tip=smoothstep(0.76,1.21,b+0.23*h.y+0.13*split);
    float width=0.482-0.29*tip-0.074*h.x+0.056*gradientNoise(vec2(16.0*s,id));
    float f=v/width;
    float strand=below(abs(v)-width,0.082);
    // Hooklets grow diagonally from both sides of each ramus
    float growth=gradientNoise(vec2(s*25.0,id+3.0));
    float along=s*(66.0+16.0*h.x)+(0.76+0.36*growth)*abs(f)+0.42*growth+0.25*drift;
    float tooth=0.5+0.5*cos(TAU*along);
    float barb=gradientNoise(vec2(along,id*6.0));
    float patchiness=gradientNoise(vec2(s*12.0,id*6.0));
    float cut=0.056*patchiness+0.038*(h.x-0.5)+0.022*barb;
    float r=length(vec2(p.x*(1.12-0.17*y),y))+cut;
    float heart=length(vec2(p.x*1.04,y+0.028-0.158*bell(10.0*x)))+cut*0.42;
    float eye=below(heart-0.27,0.023);
    float blue=below(r-0.44,0.012);
    float jade=below(r-0.525,0.015);
    float gold=below(r-0.73,0.022);
    float border=bell((r-0.781)/0.036);
    // Local effective stack spacing in nm, from mantle to eye
    float period=mix(180.0,205.0,border);
    period=mix(period,211.0,gold);
    period=mix(period,184.0,jade);
    period=mix(period,171.0,blue);
    period=mix(period,157.0,eye);
    float bend=SWAY*sin(t-0.78*y)+0.31*p.x+0.115*sin(5.0*y+3.0*p.x)+0.14*drift;
    float incidence=0.48+bend+0.24*(h.y-0.5)+0.1*patchiness+0.033*f;
    // Incidence measured in air against the flexing local stack normal
    float peak=braggPeakNm(period+3.5*barb+2.3*patchiness,INDEX,cos(incidence));
    float softbox=bell((incidence-0.48)/0.28);
    float glint=bell((incidence-0.49+0.21*barb+0.064*f)/0.058);
    float dif=0.09+1.22*bell((uv.x-0.52*uv.y-0.14)/0.84);
    vec3 pigment=mix(vec3(0.021,0.019,0.012),vec3(0.22,0.106,0.029),gold-jade);
    vec3 col=pigment+spectral(peak)*(0.022+0.24*softbox+2.4*glint);
    col*=mix(0.44,1.17,blue+0.45*(1.0-gold));
    col*=1.0-0.984*eye;
    col*=1.0-0.81*bell((r-0.525)/0.018)-0.85*bell((r-0.735)/0.023);
    col*=0.92+0.65*barb+0.38*patchiness-0.48*tooth;
    col*=0.26+0.74*below(abs(f)-0.79,0.39);
    // Narrow warm reflection along the convex central rib
    col=mix(col,vec3(0.044,0.019,0.006)*(0.14+h.z),bell(f*6.5)*0.70);
    col+=vec3(1.0,0.76,0.42)*bell((f+0.11)*10.0)*(0.009+0.31*glint)*h.z;
    // Glints confined to individual barbule facets, suppressed in the melanin core
    float facet=bell((barb+0.35*patchiness+1.8*(incidence-0.44))*9.0);
    col+=vec3(0.84,0.91,1.0)*facet*glint*tooth*tooth*0.43*(1.0-eye);
    col*=dif*(0.52+0.90*h.z)*(1.0-0.87*eye);
    col+=vec3(0.001,0.002,0.008)*eye;
    col*=1.0-0.8*bell((y+0.24)*11.0)*bell(10.0*x);
    col=max(col,vec3(0));
    vec3 bg=covert(uv,t);
    float cover=below(b-1.05-0.19*split-0.22*h.x,0.065);
    vec3 c=mix(bg,col,cover*strand);
    float shaft=0.017*max(0.0,-y-0.24);
    c*=1.0-0.8*below(abs(p.x-0.48*shaft)-shaft-0.007,0.021)*below(y+0.21,0.06);
    float w=p.x/max(0.001,shaft);
    vec3 stem=vec3(0.18,0.082,0.027)*(0.18+0.81*bell((w+0.32)*1.8)+1.4*bell((w+0.51)*7.0));
    stem*=dif*(0.85+0.35*gradientNoise(vec2(w*6.0,7.0*y))+0.23*gradientNoise(vec2(w*17.0,33.0*y)));
    return mix(c,stem,below(x-shaft,0.002)*below(y+0.24,0.03));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 rgb=vec3(0);
    for(int i=0;i<24;i++){
        vec2 screen=(2.0*fragCoord-iResolution.xy)/iResolution.y;
        float coc=1.0+3.1*smoothstep(0.57,1.68,abs(screen.x-0.24+screen.y*0.59));
        vec2 offset=(fract(vec2(0.75487767,0.56984029)*(float(i)+0.5))-0.5)*coc;
        vec2 p=(2.0*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        rgb+=tonemapAgX(feather(p,TAU*fract(iTime/3.0))*1.95)/24.0;
    }
    fragColor=vec4(linearToSrgb(rgb)+ditherTPDF(fragCoord,0),1.0);
}
