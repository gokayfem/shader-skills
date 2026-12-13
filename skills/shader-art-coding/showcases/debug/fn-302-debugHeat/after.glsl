// Inrush | a coiled tungsten emitter, false-color macro
// @render time=1.435
const float turns=13.0;
const float span=2.36;
const float wire=0.032;
const float radius=0.255;
float phase, powerLevel;
float bell(float x){return exp(-x*x);}
float heat(float u){
    float f=max(0.0,4.0*u*(1.0-u));
    return pow(f,0.68)*(0.575-0.425*cos(phase-0.55*f));
}
vec3 coil(float u){
    float a=TAU*turns*u;
    float s=sin(a), f=4.0*u*(1.0-u);
    float r=radius*(1.13-0.26*u+0.026*sin(u*19.0)+0.03*powerLevel*f);
    return vec3(span*(u-0.5)+0.148*s,
         r*cos(a)+0.125-f*(0.16+0.056*powerLevel+0.007*sin(phase*2.0-1.0)),
         r*s-0.55*u);
}
vec3 bench(vec2 p){
    vec3 c=vec3(0.001,0.002,0.004);
    float a=p.x+0.35*p.y+0.18*p.y*p.y;
    c+=vec3(0.09,0.24,0.31)*(bell((a+1.54)*6.0)+0.2*bell((a+1.4)*2.0))*bell((p.y-0.48)*1.9);
    c+=vec3(0.07,0.12,0.17)*bell((a-0.85)*5.0)*bell((p.y+0.77)*3.0);
    for(int i=0;i<26;i++){
        vec2 h=hash22(vec2(i,42));
        float r=0.035+0.135*h.y;
        vec2 q=p-(h-0.5)*vec2(4.3,2.55);
        float d=length(q)/r;
        c+=mix(vec3(0.11,0.48,0.63),vec3(1.0,0.35,0.08),h.x)*(0.012+0.17*h.y*h.y)
           *(1.0-smoothstep(0.65,1.25,d)+0.25*bell((d-0.9)*6.0))*smoothstep(0.35,0.85,abs(p.y));
    }
    // Defocused twin reflections in the lamp envelope.
    float edge=p.x+0.24*p.y-0.26*p.y*p.y;
    c+=vec3(0.26,0.52,0.66)*bell((p.y-0.44)*1.95)*
       (0.42*bell((edge+1.43)*21.0)+0.16*bell((edge+1.32)*34.0));
    float cap=p.y-1.23+0.24*(p.x-0.4)*(p.x-0.4);
    c+=vec3(0.25,0.42,0.53)*bell((p.x+0.93)*2.2)*(0.35*bell(cap*18.0)+0.15*bell((cap+0.09)*24.0));
    return c;
}
// Turned nickel lead and compressed brass ferrule, in the local frame of each weld
vec3 lead(vec2 p,vec3 bg,float px){

    vec2 q=vec2(abs(p.x)-span*0.5,p.y-coil(step(0.0,p.x)).y);
    q.x+=0.12*q.y;
    float y=q.y;
    float rim=smoothstep(-0.29,-0.27,y)*(1.0-smoothstep(0.043,0.082,y));
    float band=bell((y+0.237)*120.0)+bell((y+0.208)*120.0);
    float w=0.056+0.035*rim-0.004*band;
    float d=length(vec2(q.x,max(0.0,y-0.02)))-w;
    if(d>px) return bg;
    float x=q.x/w;
    float grain=valueNoise(vec2(x*7.0,y*235.0));
    float scuff=valueNoise(vec2(x*29.0,y*18.0));

    float tilt=x+0.055*(grain-0.5)+0.045*(scuff-0.5)+0.23*band+0.22*sin(120.0*y)*bell((y+0.28)*53.0);
    float key=0.03+0.23*bell((tilt-0.46)*3.0)+1.8*bell((tilt-0.58)*12.0)+0.9*bell((tilt-0.91)*24.0);
    vec3 tint=mix(vec3(0.51,0.74,0.94),vec3(0.97,0.54,0.21),rim);
    vec3 c=tint*key*(0.55+grain)*(1.0-0.64*band);
    c+=vec3(0.31,0.49,0.65)*bell((tilt+0.91)*19.0);
    vec3 bounce=debugHeat(heat(0.32));
    c+=bounce*bounce*(0.05+1.7*bell((tilt+0.68)*10.0))*bell((y+0.38)*2.4)*powerLevel;
    c*=0.18+0.82*smoothstep(-0.34,-0.28,y)+0.65*(1.0-smoothstep(-0.46,-0.34,y));
    c*=1.0-0.84*bell(length(q)*11.0);
    // Convex puddle of weld metal with a dark meniscus
    vec2 v=q/vec2(0.077,0.066);
    float l=length(v)+0.042*(scuff-0.5);
    vec3 n=vec3(v,sqrt(max(0.0,1.0-l*l)));
    vec3 weld=vec3(0.048,0.039,0.032)+vec3(1.3,1.55,1.72)*bell((n.x-0.45)*5.0)*smoothstep(0.0,0.6,n.y)
        +vec3(0.51,0.28,0.12)*bell((l-0.88)*15.0);
    c=mix(c,weld*(0.6+grain),1.0-smoothstep(0.93,1.04,l));
    return mix(bg,c,1.0-smoothstep(-px,px,d));
}
vec3 tungsten(float u,vec3 n,float depth,float px){
    float h=heat(u);
    vec3 ramp=debugHeat(h);
    float angle=1.4*n.y+0.8*n.x;
    float track=u*1035.0+0.32*sin(137.0*u)+0.24*sin(301.0*u);
    float ridge=sin(TAU*track+0.35*angle);
    float grain=valueNoise(vec2(track*2.5,angle*4.0));
    float groove=0.69+0.24*ridge*(1.0-smoothstep(0.003,0.011,px))+0.21*grain;
    vec3 key=normalize(vec3(-0.46,0.75,0.45));
    float light=max(dot(n,key),0.0);
    vec3 cold=vec3(0.37,0.56,0.72)*(0.022+0.31*light+1.6*pow(light,16.0)+0.32*bell((n.z-0.29)*9.0));
    cold+=vec3(0.8,0.43,0.18)*pow(max(0.0,dot(n,normalize(vec3(0.82,-0.43,0.32)))),10.0);
    vec3 emission=ramp*ramp*(0.055+3.85*h*h*h)*(0.34+0.66*n.z);
    emission+=vec3(3.2,1.4,0.55)*pow(h,9.0);
    return (cold+emission)*groove*(0.27+0.73*smoothstep(-0.19,0.14,depth));
}
vec3 photograph(vec2 p,float px){
    vec3 c=lead(p,bench(p),px);
    float local=floor((p.x/span+0.5)*turns);
    vec3 halo=vec3(0.0);
    // Back half-turns first, then near arcs. Both halves share the same endpoints.
    for(int face=0;face<2;face++){
        for(int j=-2;j<=2;j++){
            float k=local+float(j);
            if(k<0.0||k>=turns) continue;
            float start=(k+(face==0?0.5:0.0))/turns;
            float dist=10.0,u=start;
            vec3 a=coil(start);
            for(int i=1;i<=24;i++){
                vec3 b=coil(start+float(i)/(48.0*turns));
                vec2 v=b.xy-a.xy;
                float f=clamp(dot(p-a.xy,v)/dot(v,v),0.0,1.0);
                vec2 delta=p-a.xy-f*v;
                float l=dot(delta,delta);
                if(l<dist){dist=l;u=start+(float(i-1)+f)/(48.0*turns);}
                a=b;
            }
            dist=sqrt(dist);
            if(dist>0.35) continue;
            float h=heat(u);
            vec3 hot=debugHeat(h);
            halo+=hot*hot*h*h*(0.155*bell(dist*17.0)+0.042*bell(dist*6.3)*(1.0-smoothstep(0.24,0.35,dist)));
            vec3 b=coil(u);
            float blur=px+0.007*smoothstep(0.17,0.68,abs(b.z+0.03));
            if(dist>=wire+blur) continue;
            vec3 t=normalize(coil(u+0.0001)-coil(u-0.0001));
            vec3 radial=normalize(vec3(-t.y,t.x,0.0));
            float x=clamp(dot(p-b.xy,radial.xy)/wire,-1.0,1.0);
            vec3 n=x*radial+sqrt(max(0.0,1.0-x*x))*cross(t,radial);
            vec3 surface=tungsten(u,n,b.z+0.55*u,blur);
            c=mix(c,surface,1.0-smoothstep(wire-blur,wire+blur,dist));
        }
    }
    return c+halo;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=TAU*fract(iTime/3.0);
    powerLevel=0.5-0.5*cos(phase-0.6);
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    p=mat2(0.967,-0.255,0.255,0.967)*p;
    vec3 col=vec3(0.0);
    for(int i=0;i<4;i++){
        vec2 sub=vec2(0.25,0.75);
        if(i==1) sub=vec2(-0.75,0.25);
        if(i==2) sub=vec2(-0.25,-0.75);
        if(i==3) sub=vec2(0.75,-0.25);
        col+=0.25*photograph(p+sub/iResolution.y,0.81/iResolution.y);
    }
    fragColor=vec4(linearToSrgb(1.0-exp(-col)),1.0);
}
