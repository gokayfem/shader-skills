// INRUSH • macro study of a tungsten lamp during a current pulse
// @render time=0.8
#define EXPOSURE 1.0
#define DEBUG_MODE 0 // 2 surface normals | 6 emission
const float tauF=6.28318530718;
const float span=.91, radius=.235, winds=10.5, gauge=.023;
float phase,heat,power;
float sq(float x){return x*x;}
float g(float x){return exp(-x*x);}
float satF(float x){return clamp(x,0.0,1.0);}
float sag(float x){
    float bow=1.0-sq(clamp(x/span,-1.0,1.0));
    return .177-bow*(.174+.057*heat+.009*sin(2.0*phase-.85)*x);
}
vec3 knot(float u){
    float x=span*(2.0*u/winds-1.0);
    float a=tauF*(u+.5)+.075*sin(u*1.7)*sin(u*tauF);
    float rad=radius*(1.0+.025*sin(u*2.3)*sin(u*3.14159265/winds));
    return vec3(x+.115*cos(a),sag(x)+rad*sin(a),rad*cos(a));
}
// Upper intersection with the swept ball. On steep sections the front
// surface lies further along the segment than its screen projection.
void wire(vec2 p,vec3 a,vec3 b,float u,float du,inout vec4 hit,inout float halo){
    vec3 v=b-a;
    float l=dot(v.xy,v.xy);
    float f=dot(p-a.xy,v.xy)/l;
    vec2 off=p-a.xy-clamp(f,0.0,1.0)*v.xy;
    float dist=dot(off,off);
    // Integrate a narrow lens scatter kernel over projected arc length.
    vec2 mid=p-.5*(a.xy+b.xy);
    halo+=sqrt(l)*exp(-dot(mid,mid)*360.0);
    if(dist>gauge*gauge) return;
    vec2 e=p-a.xy-f*v.xy;
    float t=clamp(f+v.z*sqrt(max(0.0,gauge*gauge-dot(e,e))/(l*dot(v,v))),0.0,1.0);
    vec3 c=a+t*v;
    vec2 n=(p-c.xy)/gauge;
    float z=c.z+gauge*sqrt(max(0.0,1.0-dot(n,n)));
    if(z>hit.x) hit=vec4(z,n,u+du*t);
}
vec3 furnace(float h){
    float w=satF(h);
    return vec3(1.0,.045+.38*w*w,.006+.115*w*w*w)*exp2(8.5*w-4.0)*w;
}
// Defocused reflections of the studio windows and a second lamp in the envelope.
vec3 envelope(vec2 p){
    vec2 v=p+vec2(.42,.07);
    float r=length(v*vec2(.68,1.0));
    vec3 blue=vec3(.24,.61,1.0);
    vec3 c=blue*(.003+.035*g((p.x+1.25)*2.2)*g(p.y-.35));
    c+=blue*(.065*g((r-.97)*13.0)+.016*g((r-.86)*35.0))*smoothstep(-.3,.66,p.y);
    c+=vec3(.38,.76,.89)*.16*g((p.x+.55+p.y*.85)*5.0)*g((p.y-.73)*4.0);
    for(int j=0;j<21;j++){
        vec2 h=hash22(vec2(float(j),3.0));
        vec2 center=(h-.5)*vec2(3.8,2.12);
        float size=.023+.155*hash12(vec2(9.0,float(j)));
        float d=length(p-center)/size;
        c+=mix(blue,vec3(1,.52,.17),step(.48,h.x))*(.008+.063*h.y*h.y)
           *(1.0-smoothstep(.59,1.25,d)+.34*g((d-.89)*6.0));
    }
    // Soft, inverted virtual filament on the curved lower wall.
    float band=p.y+.48+.24*p.x+.18*p.x*p.x;
    float wave=cos(48.0*p.x+7.0*p.x*p.x);
    c+=power*vec3(.006,.0015,.0003)*g((band+.039*wave)*16.0)*g((p.x-.29)*1.87);
    c+=power*vec3(.007,.0018,.0004)*g(band*11.0)*g((p.x-.38)*1.75);
    return c;
}
// Swaged lead with a rounded weld, a rolled ferrule and drawn shaft.
float profile(float y){
    float tip=.093*sqrt(max(0.0,1.0-sq(max(y,0.0)/.093)));
    float base=.061+.008*smoothstep(.21,.45,-y);
    float neck=mix(tip,base,smoothstep(.028,.082,-y));
    float band=smoothstep(.097,.115,-y)*(1.0-smoothstep(.306,.327,-y));
    return mix(neck,.115,band)-.006*g((y+.145)*130.0)-.004*g((y+.277)*160.0);
}
vec3 lead(vec2 q,float side,out float z){
    z=-5.0;
    float y=q.y;
    float x=q.x+side*.12*y;
    float w=profile(y);
    if(abs(x)>=w) return vec3(0);
    float a=asin(x/w);
    float depth=sqrt(max(0.0,w*w-x*x));
    z=side*radius-.045+depth;
    float slope=(profile(y+.001)-profile(y-.001))*500.0;
    float cuff=smoothstep(.094,.11,-y)*(1.0-smoothstep(.31,.33,-y));
    vec2 st=vec2(a*.1+side*1.3,y);
    vec2 grain=mix(vec2(275,20),vec2(16,312),cuff);
    float brush=valueNoise(st*grain);
    float pit=valueNoise(st*151.0);
    float scale=valueNoise(st*46.0);
    float rough=.35*brush+.32*scale+.33*pit;
    a+=.13*(rough-.5);
    vec3 n=normalize(vec3(sin(a),-slope+side*.12*sin(a)+.26*(brush-.5),cos(a)));
    if(DEBUG_MODE==2) return n*.5+.5;
    vec3 r=reflect(vec3(0,0,-1),n);
    float shadow=.21+.79*smoothstep(.004,.054,abs(y+.086));
    shadow*=1.0-.59*g((y+.34)*37.0);
    vec3 metal=mix(vec3(.44,.57,.72),vec3(.85,.44,.185),cuff);
    float key=.022+.2*g((r.x+.48)*2.8)+1.78*g((r.x+.67)*12.0)+.56*g((r.x-.91)*14.0);
    key*=.19+.81*smoothstep(-.39,.1,r.y);
    key+=2.1*g((r.y-.86)*6.0);
    vec3 c=metal*vec3(.63,.82,1)*key*shadow;
    float facing=max(0.0,-side*n.x);
    float source=.09*facing+.47*g((r.x+side*.88)*6.0)*smoothstep(-.5,.2,r.y);
    c+=vec3(1,.29,.055)*power*source*g((y+.14)*2.85);
    // Dark weld footprint with a bright meniscus at the fused junction.
    float fillet=length(vec2((q.x+side*.076)*.9,y));
    c*=1.0-.86*g(fillet*25.0);
    c+=vec3(.44,.54,.66)*g((fillet-.032)*225.0)*smoothstep(-.02,.03,y);
    c*=(.26+1.65*rough)*(.42+.58*smoothstep(.075,.18,pit));
    return c;
}
vec3 photograph(vec2 p){
    float side=p.x<0.0?-1.0:1.0;
    vec2 q=vec2(abs(p.x)-1.23,p.y-.279);
    q.x*=side;
    vec3 c=envelope(p);
    float z;
    vec3 post=lead(q,side,z);
    if(z>-4.0)c=post;
    vec4 hit=vec4(z,0,0,-1);
    float halo=0.0;
    if(abs(p.y)<.59){
        float k=floor((p.x/span+1.0)*winds*.5);
        const int steps=56;
        for(int j=-2;j<=2;j++){
            float i=k+float(j);
            if(i<0.0 || i>=winds || abs(p.x-span*(2.0*(i+.5)/winds-1.0))>.38)continue;
            vec3 a=knot(i);
            for(int l=0;l<steps;l++){
                float u=i+float(l)/float(steps);
                if(u>=winds)break;
                vec3 b=knot(u+1.0/float(steps));
                wire(p,a,b,u,1.0/float(steps),hit,halo);
                a=b;
            }
        }
        float endU=side<0.0?0.0:winds;
        vec3 start=knot(endU), elbow=start+vec3(0,.102,0);
        vec3 end=vec3(side*1.23,.279,side*radius);
        vec3 last=start;
        for(int m=1;m<=18;m++){
            float f=float(m)/18.0;
            vec3 next=mix(mix(start,elbow,f),mix(elbow,end,f),f);
            wire(p,last,next,endU,0.0,hit,halo);
            last=next;
        }
    }
    float temp=(.33+.67*heat)*(1.0-.98*pow(min(1.0,abs(p.x)/1.06),4.0));
    if(hit.w>=0.0){
        vec3 n=vec3(hit.yz,sqrt(max(0.0,1.0-dot(hit.yz,hit.yz))));
        // Interpolate the spine tangent across capsule joins.
        if(hit.w>0.0 && hit.w<winds){
            vec3 t=normalize(knot(hit.w+.001)-knot(hit.w-.001));
            n=normalize(n-t*dot(t,n));
        }
        if(DEBUG_MODE==2)return n*.5+.5;
        vec3 r=reflect(vec3(0,0,-1),n);
        float u=hit.w;
        float x=span*(2.0*u/winds-1.0);
        float h=(.33+.67*heat)*(1.0-.99*pow(min(1.0,abs(x/span)),4.0));
        h+=.014*sin(4.65*u)*sin(3.14159265*u/winds);
        float grain=valueNoise(vec2(u*68.0,5.0*n.z));
        float fres=.22+.78*sqrt(n.z);
        c=furnace(h)*fres*(.89+.22*grain)*(.74+1.4*hit.x);
        c+=vec3(.32,.58,.88)*(.029+.24*g((r.y-.71)*5.0)+.085*g((r.x+.8)*4.0)+.12*g((r.y+.91)*7.0))*(.44+.82*grain);
        c+=vec3(1,.24,.034)*power*.022*g((r.z+.68)*4.0)*g(x*1.7);
        c+=vec3(.46,.19,.055)*power*.063*g((r.y-.36)*4.0)*g((abs(p.x)-1.06)*7.0);
        c*=.39+.61*smoothstep(.07,.134,length(q));
    }
    float d=p.y-sag(p.x);
    vec3 glow=furnace(temp)*(.32*halo+.010*g(d*3.35)+.002*g(d*1.74));
    if(DEBUG_MODE==6)return glow;
    return c+glow;
}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    phase=tauF*fract(iTime/3.0);
    heat=.5-.5*cos(phase+.45);
    power=exp2(5.0*heat-2.0);
    vec3 sum=vec3(0.0);
    for(int j=0;j<4;j++) {
        vec2 offset=(vec2(j%2,j/2)-.5)*.5;
        vec2 p=(2.0*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        p=mat2(.987,-.16,.16,.987)*p*.895-vec2(0,.11);
        sum+=tonemapAgX(EXPOSURE*photograph(p));
    }
    fragColor=vec4(linearToSrgb(sum*.25)+ditherTPDF(fragCoord,0),1.0);
}
