// Forest aperture | Coccinella on star moss
// @render time=0.45
const float cycle=6.283185307;
const float gust=0.069;
const float exposure=1.35;
mat2 turn(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}
float sq(float x){return x*x;}
float fade(float x,float w){return 1.0-smoothstep(-w,w,x);}
float seg(vec2 p,vec2 a,vec2 b){
    vec2 v=b-a;
    return length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.0,1.0));
}
// Reconstruct a prior impulse per root. Exact damped response from rest.
vec2 sway(vec2 root,float t){
    float k=t-2.8*root.x+1.2*root.y;
    vec2 v=vec2(sin(k),0.56*cos(k)+0.3*sin(2.0*k));
    float state=foliagePackVelocity(v,1.0);
    float dt=0.2;
    return foliageUnpackVelocity(state,1.0)*dt*exp(-5.0*dt)*(gust/0.073576);
}
// Convex water cap. The lower arc concentrates transmitted skylight.
vec3 water(vec3 c,vec2 q,float width){
    float d=length(q);
    vec3 wet=c*(0.34+0.95*smoothstep(-0.45,0.95,-q.y));
    wet+=vec3(0.58,0.78,0.94)*(0.14+0.19*q.y)*smoothstep(0.22,0.92,d);
    wet+=vec3(0.82,1.0,0.47)*exp(-sq((d-0.76)/0.15))*max(0.0,-q.y+0.36*q.x);
    wet+=vec3(7.0)*exp(-sq(length(q-vec2(-0.32,0.49))/0.21));
    wet+=vec3(1.4)*exp(-sq(length(q-vec2(0.06,0.64))/0.105));
    c*=1.0-0.7*fade(length(q+vec2(-0.16,0.23))-1.0,width+0.22);
    return mix(c,wet,fade(d-1.0,width));
}
vec3 moss(vec2 p,float t,float aa,vec2 lens){
    vec3 c=vec3(0.003,0.009,0.005);
    for(int layer=0;layer<3;layer++){
        float z=float(layer);
        float s=4.3+z*0.7;
        vec2 u=(p+lens*(0.009-0.004*z+0.003*sq(p.x-0.15)))*s+13.0*z;
        for(int j=-2;j<=2;j++)for(int i=-2;i<=2;i++){
            vec2 id=floor(u)+vec2(i,j);
            vec2 r=hash22(id);
            vec2 center=id+0.10+0.8*r;
            vec2 root=(center-13.0*z)/s;
            vec2 q=u-center-s*sway(root,t)*(0.4+0.3*z);
            float d=length(q);
            if(d>1.18)continue;
            float count=6.0+floor(5.0*r.y);
            float a=atan(q.y,q.x+1e-7)+r.x*9.0+d*(r.y-0.5);
            float f=fract(a*count/cycle)-0.5;
            float seed=sin(floor(a*count/cycle)*cycle/count*3.0+18.0*r.x);
            float len=0.42+0.45*r.x+0.18*seed;
            float h=d/len;
            float w=abs(f)*2.0;
            float shape=max(w-0.89+0.89*h*h,h-1.0);
            float edge=aa*s*2.4;
            float light=clamp(0.5+q.y*0.75-q.x*0.55+0.42*seed,0.04,1.0);
            vec3 leaf=mix(vec3(0.012,0.092,0.041),vec3(0.36,0.49,0.036),sq(r.y));
            leaf*=0.17+1.75*h*h;
            leaf*=0.38+light+0.35*sin(f*6.0);
            leaf+=vec3(0.31,0.43,0.13)*h*(0.45*exp(-15.0*w)+0.75*exp(-sq(shape/0.13)))*light;
            leaf+=vec3(0.55,0.76,0.66)*pow(light,5.0)*exp(-sq((f-0.17*seed)/0.095))*h;
            c*=1.0-0.68*fade(shape-0.22,0.35);
            c=mix(c,leaf*(0.16+0.39*z),fade(shape,edge));
            if(layer==2 && r.x>0.84 && d<0.5){
                c=water(c,q/(0.085+0.16*r.y),aa*s*5.0);
            }
        }
    }
    return c;
}
// Sky openings and dark branches in the convex cuticle
vec3 canopy(vec3 n,float rough){
    vec3 r=reflect(vec3(0,0,-1),n);
    vec2 u=r.xy/(1.4+r.z);
    float sky=smoothstep(0.13,0.45,r.y+0.22*r.z);
    float branches=valueNoise(u*6.0+8.2)+0.38*valueNoise(u*17.0);
    vec3 env=vec3(0.43,0.76,1.1)*sky*(0.22+1.8*smoothstep(0.57-rough,0.63+rough,branches));
    vec2 box=turn(0.35)*(u-vec2(-0.16,0.36));
    float win=length(box*vec2(3.4,8.5));
    env+=vec3(5.8,6.1,5.8)*fade(win-1.0,rough+0.12)*(0.25+smoothstep(0.45,0.74,branches));
    env+=vec3(15,12,7)*exp(-sq(length(u-vec2(-0.31,0.31))/0.045));
    env+=vec3(0.26,0.38,0.09)*max(-r.y,0.0)*branches;
    return env;
}
vec3 lacquer(vec3 n,vec3 base,float rough){
    float l=dot(n,normalize(vec3(-0.45,0.74,0.48)));
    float fres=0.064+0.62*pow(clamp(1.0-n.z,0.0,1.0),4.0);
    return base*(0.085+1.48*max(0.0,l)+0.13*n.z)+canopy(n,rough)*fres;
}
vec3 dome(vec2 q){return vec3(q,sqrt(max(0.0,1.0-dot(q,q))));}
void limb(inout vec3 c,vec2 p,vec2 a,vec2 b,float rad,float aa){
    vec2 v=b-a;
    float h=clamp(dot(p-a,v)/dot(v,v),0.0,1.0);
    vec2 d=p-a-v*h;
    float w=rad*(0.72+0.28*sin(h*3.14)+0.19*smoothstep(0.8,1.0,h));
    float shine=exp(-sq(length(d/w-vec2(-0.24,0.53))/0.32));
    c*=1.0-0.74*fade(seg(p+vec2(-0.018,0.024),a,b)-w,0.048);
    c=mix(c,vec3(0.019,0.011,0.006)+vec3(0.37,0.43,0.45)*shine+vec3(0.08,0.11,0.09)*smoothstep(0.59,0.97,length(d)/w),fade(length(d)-w,aa));
}
vec3 beetle(vec3 c,vec2 b,float t,float aa){
    vec2 m=vec2(b.x,abs(b.y));
    float side=sign(b.y);
    for(int i=-1;i<=1;i++){
        float k=float(i);
        vec2 knee=vec2(0.07+k*0.44,0.51-0.12*k*k);
        vec2 foot=knee+vec2(0.19*k-0.12,0.17+0.038*sin(t+k*2.0+side));
        // Couple the tarsus to the nearby tuft instead of translating it rigidly.
        mat2 pose=turn(0.31+0.043*sin(t));
        vec2 localDrift=transpose(pose)*(sway(pose*(foot*vec2(1,side)),t)-sway(vec2(0),t));
        foot+=0.57*localDrift*vec2(1,side);
        vec2 toe=foot+vec2(0.095*k+0.035,0.064);
        limb(c,b,foot*vec2(1,side),toe*vec2(1,side),0.014,aa);
        limb(c,b,knee*vec2(1,side),foot*vec2(1,side),0.024,aa);
        limb(c,b,vec2(0.04+k*0.29,0.22*side),knee*vec2(1,side),0.037,aa);
    }
    vec2 feeler=vec2(0.88,0.15+0.054*sin(2.0*t+side));
    vec2 end=feeler+vec2(0.087,0.074+0.043*sin(2.0*t+side-0.5));
    limb(c,m,vec2(0.69,0.09),feeler,0.009,aa);
    limb(c,m,feeler,end,0.014,aa);
    vec2 face=(b-vec2(0.63,0))/vec2(0.16,0.192);
    if(length(face)<1.1){
        vec3 base=mix(vec3(0.012),vec3(0.94,0.8,0.54),fade(length(vec2(face.x,abs(face.y))-vec2(0.67,0.31))-0.19,0.045));
        c=mix(c,lacquer(dome(face),base,0.19),fade(length(face)-1.0,aa*6.0));
    }
    vec2 eye=(m-vec2(0.697,0.148))/vec2(0.055,0.034);
    if(length(eye)<1.3)c=mix(c,lacquer(dome(eye*vec2(1,side)),vec3(0.018),0.32),fade(length(eye)-1.0,aa*25.0));
    vec2 head=(b-vec2(0.435,0))/vec2(0.238,0.337);
    head.y*=1.0+0.23*head.x;
    if(length(head)<1.1){
        float ivory=length((vec2(head.x,abs(head.y))-vec2(0.57,0.78))*vec2(0.77,1.0))-0.405;
        vec3 base=mix(vec3(0.011),vec3(0.94,0.79,0.51),fade(ivory+0.009*simplexNoise(head*12.0),0.026));
        c=mix(c,lacquer(dome(head),base,0.13),fade(length(head)-1.0,aa*4.0));
    }
    vec2 q=(b+vec2(0.06,0))/vec2(0.58,0.49);
    q.y*=1.0+0.078*q.x;
    float d=max(length(q),q.x+0.135*q.y*q.y+0.144);
    c*=1.0-0.83*fade(d-1.025,0.056);
    if(d<1.04){
        vec3 n=dome(q);
        vec2 h=vec2(q.x,abs(q.y));
        float spot=min(min(length((h-vec2(-0.56,0.35))*vec2(1.04,1.0))-0.155,length((h-vec2(-0.05,0.745))*vec2(0.86,1.28))-0.166),min(length(h-vec2(0.316,0.396))-0.167,length(h-vec2(0.724,0))-0.175));
        float mottling=simplexNoise(q*23.0);
        spot+=0.003*mottling+0.001*simplexNoise(q*79.0);
        vec3 red=mix(vec3(0.55,0.009,0.002),vec3(1.18,0.084,0.006),0.52+0.055*mottling-0.31*q.x);
        vec3 shell=mix(vec3(0.008,0.005,0.004),red,smoothstep(-0.014,0.014,spot));
        shell*=smoothstep(0.0,0.018,h.y)*fade(d-0.989,0.012);
        n.xy+=0.006*vec2(simplexNoise(q*13.0),simplexNoise(q*17.0));
        n.y-=side*0.24*exp(-h.y*41.0);
        n.x+=0.42*smoothstep(0.952,1.0,d)*smoothstep(0.70,0.84,q.x);
        // Elongated punctures in the wing cases, foreshortened at the rim.
        vec2 grid=(q*(1.0+0.18*dot(q,q)))*vec2(13.0,18.0);
        grid+=0.23*vec2(sin(grid.y*2.4),cos(grid.x*2.1));
        vec2 pore=(fract(grid)-0.5-0.54*(hash22(grid)-0.5))*vec2(0.85,1.0);
        float pit=exp(-dot(pore,pore)*63.0)*fade(d-0.9,0.08);
        n.xy-=pore*pit*0.54;
        vec3 color=lacquer(normalize(n),shell,0.082)*(1.0-0.33*pit);
        color+=vec3(0.072,0.051,0.032)*pit*smoothstep(-0.06,0.08,-pore.y);
        color+=red*0.115*exp(-sq((d-0.963)/0.019))*smoothstep(0.0,0.03,spot);
        c=mix(c,color,fade(d-1.0,aa*2.0));
    }
    return c;
}
vec3 scene(vec2 p,float t,float aa,vec2 lens){
    vec3 c=moss(p,t,aa,lens);
    vec2 b=turn(-0.31-0.043*sin(t))*(p+vec2(0.14,0.02)-sway(vec2(0),t));
    c*=0.19+0.81*smoothstep(0.41,0.93,length((b+vec2(-0.09,0.17))*vec2(0.78,1)));
    c*=0.38+0.96*smoothstep(-1.0,1.0,p.y-p.x*0.54+0.45*simplexNoise(p*1.65));
    return beetle(c,b,t,aa)*exp(-0.35*dot(p,p));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0);
    for(int i=0;i<16;i++){
        vec2 lens=turn(float(i)*2.4)*vec2(sqrt((float(i)+0.5)/16.0),0);
        vec2 p=(2.0*fragCoord+lens-iResolution.xy)/iResolution.y;
        c+=tonemapAgXPunchy(exposure*scene(p,cycle*fract(iTime/3.0),0.93/iResolution.y,lens));
    }
    fragColor=vec4(linearToSrgb(c/16.0)+ditherTPDF(fragCoord,0),1.0);
}
