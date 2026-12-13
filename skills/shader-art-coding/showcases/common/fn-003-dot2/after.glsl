// Tokay | a break in the canopy
// @render time=1.2
#define DEBUG_MODE 0
#define AA 4
const float OPEN = 0.35;
const float CLOSED = 0.043;
const float LIMBUS = 0.706;
float bell(float x){return exp(-x*x);}


// The orbital rim is compressed under the brow. The same aperture
// clips the cornea and anchors the rolled edge and its shadow.
float orbit(vec2 p){
    return sqrt(dot2(p*vec2(0.965,1.045)))+0.037*p.x*p.y
        +0.061*max(p.y,0.0)*p.y+0.015*fbm(p*4.0,3);
}

// Height, interstitial occlusion and pigmentation. Blend distances
// near three-way junctions to round the corners of each tubercle.
vec3 relief(vec2 p,float r){
    vec2 dir=p/max(length(p),0.001);
    vec2 st=p*vec2(9.0,10.8)+dir*(0.95*exp(-3.8*abs(r-0.73)));
    vec2 uv=st+0.48*vec2(gradientNoise(p*5.0),gradientNoise(p*5.0+47.0));
    uv+=0.048*vec2(gradientNoise(p*28.0),gradientNoise(p*28.0+21.0));
    float weights=0.0, energy=0.0, tint=0.0, radial=0.0;
    for(int i=-2;i<=2;i++)for(int j=-2;j<=2;j++){
        vec2 id=floor(uv)+vec2(i,j);
        vec2 q=uv-id-0.5-0.83*(hash22(id)-0.5);
        float d=dot2(q);
        float w=exp(-14.0*d);
        weights+=w;
        energy+=w*w;
        tint+=w*hash12(id+42.0);
        radial+=w*d;
    }
    float id=tint/max(1e-12,weights);
    float a=radial/max(1e-12,weights);
    float pad=smoothstep(0.38,1.0,energy/max(1e-24,weights*weights));
    float h=pad*0.006+(0.014+0.019*id*id)*exp(-4.6*a);
    float rim=bell((r-0.77)/0.069);
    float scallop=gradientNoise(dir*24.0);
    h=mix(h,0.008*scallop+0.003*gradientNoise(dir*53.0),rim);
    h+=0.051*rim+0.012*bell((r-0.721)/0.014)-0.019*bell((r-0.876)/0.032);
    h+=0.0015*gradientNoise(uv*3.2)+0.00092*gradientNoise(p*85.0);
    return vec3(h,mix(pad,0.8+0.35*scallop,rim),mix(0.5,id,pad));
}

vec3 hide(vec2 p,float r,vec3 light,float sun){
    float e=0.003;
    vec2 dx=vec2(e,0),dy=dx.yx;
    vec3 m=relief(p,r);
    vec2 slope=(m.xx-vec2(relief(p+dx,orbit(p+dx)).x,relief(p+dy,orbit(p+dy)).x))/e;
    vec3 n=normalize(vec3(slope+0.63*p,1.0));
    float rim=bell((r-0.758)/0.068);
    float spot=smoothstep(0.13,0.26,fbm(p*3.2,4)+0.24*(m.z-0.5));
    vec3 c=mix(vec3(0.056,0.21,0.23),vec3(0.85,0.13,0.016),spot);
    c=mix(c,vec3(0.40,0.21,0.084),rim);
    c*=0.34+1.05*m.z+0.36*fbm(p*58.0,3);
    float ao=(0.29+0.71*m.y)*(1.0-0.67*bell((r-0.879)/0.049));
    float shade=smoothstep(-0.4,0.55,dot(light.xy,p)+0.27+0.8*(r-0.9));
    float diffuse=max(0.0,dot(n,light)*0.85+0.15);
    float spec=max(dot(n,normalize(light+vec3(0,0,1))),0.0);
    vec3 key=vec3(1.5,1.27,0.92)*(0.54+sun)*shade;
    vec3 fill=vec3(0.09,0.19,0.28)*(0.7-0.5*n.x);
    vec3 result=c*(fill+key*diffuse)+key*(0.14*pow(spec,14.0)+0.64*pow(spec,77.0));
    result+=vec3(0.12,0.26,0.37)*pow(max(0.0,dot(n,normalize(vec3(0.8,-0.3,0.75)))),34.0);
    return result*ao*smoothstep(0.697,0.731,r);
}

// Sky seen through leaves, with a fork cutting across the sun.
vec3 canopy(vec3 v,float t,float sun){
    vec2 s=v.xy+0.012*vec2(sin(t),cos(t));
    float leaves=fbm(s*7.0,5)+0.21*gradientNoise(s*74.0);
    float sky=smoothstep(-0.06,0.12,leaves+0.17);
    float trunk=abs(s.x+0.42*s.y+0.12+0.035*gradientNoise(s*4.0));
    sky*=smoothstep(0.008,0.026,trunk);
    sky*=smoothstep(0.007,0.021,abs(s.x-0.59*s.y+0.67+leaves*0.027));
    float window=smoothstep(0.04,0.55,v.y)*smoothstep(-0.25,0.38,v.z);
    float d=dot2((s-vec2(-0.52,0.53))*vec2(1.0,1.45));
    return window*(vec3(0.25,0.47,0.66)*(0.04+sky*0.54)*(0.44+sun)
        +vec3(1.0,0.93,0.73)*(14.0*exp(-d*550.0)*(0.12+sky)+0.82*exp(-d*68.0))*sun);
}

vec3 shot(vec2 p,float t){
    float sun=0.5-0.5*cos(t);
    float aperture=mix(OPEN,CLOSED,smoothstep(0.12,0.89,0.5-0.5*cos(t-0.45)));
    vec3 light=normalize(vec3(-0.69,0.84,0.46));
    float r=orbit(p);
    if(r>LIMBUS)return hide(p,r,light,sun);
    vec2 u=p/0.776;
    float rr=dot2(u);
    vec2 gaze=vec2(0.073,-0.031)*(smoothstep(-0.35,0.26,sin(t-0.5))-0.5);
    vec2 q=u*(1.0+0.155*rr)-gaze;
    float radius=sqrt(dot2(q));
    vec2 dir=q/max(0.0001,radius);
    float tooth=0.5+0.5*cos(17.6*q.y+0.14*sin(q.y*8.0));
    vec2 slit=q/vec2(aperture+0.064*tooth,0.754);
    float pupil=dot2(slit);
    // First-order distance from the implicit margin in iris coordinates.
    vec2 grad=slit/vec2(aperture+0.064*tooth,0.754);
    float dist=(pupil-1.0)/max(0.001,2.0*length(grad));
    // Fibres stretch from the contracting margin to the limbus.
    float f=clamp(dist/max(0.08,1.0-radius+dist),0.0,1.0);
    vec2 tissue=q+dir*(0.25*(OPEN-aperture)*(1.0-smoothstep(0.0,0.92,radius))*abs(dir.x));
    vec2 warp=vec2(fbm(tissue*7.0,4),fbm(tissue*9.0+17.0,3));
    vec2 strand=dir+warp*0.068+0.035*f*dir.yx;
    float fibers=fbm(strand*44.0,3);
    float band=fbm(strand*8.0+radius*2.0,4);
    float grain=fbm(tissue*42.0,3);
    float lace=abs(gradientNoise(tissue*11.0+warp+dir*4.0));
    float pigment=smoothstep(-0.46,0.53,0.52*fibers+grain*0.53+band+warp.x*0.48);
    vec3 iris=mix(vec3(0.037,0.009,0.003),vec3(1.27,0.67,0.18),pigment*pigment);
    iris*=1.0-0.85*bell(lace*11.0)*smoothstep(-0.23,0.25,warp.y);
    iris*=mix(vec3(1.6,0.83,0.37),vec3(0.75,1.12,1.42),smoothstep(0.1,0.78,f+0.36*warp.x));
    iris+=vec3(0.69,0.36,0.115)*bell((dist-0.031+0.016*grain)*81.0);
    iris*=smoothstep(0.0,0.024,dist+0.008*grain);
    float depth=LIMBUS-r;
    float shadow=smoothstep(0.022,0.21+0.14*u.y,depth+0.021*warp.y);
    vec3 c=iris*(0.13+sun*1.37)*(1.0-0.61*u.y+0.28*u.x)*shadow;
    c+=vec3(0.003,0.005,0.006);
    vec3 n=normalize(vec3(u+0.08*gaze,sqrt(max(0.001,1.0-rr))));
    vec3 ref=reflect(vec3(0,0,-1),n);
    c+=canopy(ref,t,sun)*(0.52+10.0*pow(1.0-n.z,5.0));
    c+=vec3(0.22,0.43,0.5)*bell((depth-0.009)*195.0)*max(0.0,-u.y+0.29*warp.x);
#if DEBUG_MODE == 5
    return vec3(step(pupil,1.0),rr,0);
#endif
    return c*smoothstep(-0.004,0.008,depth);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 color=vec3(0);
    for(int i=0;i<AA;i++)for(int j=0;j<AA;j++){
        vec2 xy=fragCoord+(vec2(i,j)+0.5)/float(AA)-0.5;
        vec2 p=(2.0*xy-iResolution.xy)/iResolution.y;
        p=rot2(-0.24)*(p-vec2(-0.19,0.03))*0.90;
        // Finite aperture over the curved temple. Keep the limbus in focus.
        float blur=0.013*smoothstep(0.79,1.63,length(p));
        float k=float(i*AA+j)+0.5;
        float phi=k*2.4+6.2831853*hash12(floor(fragCoord));
        p+=blur*sqrt(k/float(AA*AA))*vec2(cos(phi),sin(phi));
        vec3 c=shot(p,6.2831853*fract(iTime/3.0));
        color+=tonemapAgX(c*1.42*exp(-0.48*dot2(p)));
    }
    fragColor=vec4(linearToSrgb(color/float(AA*AA))+ditherTPDF(fragCoord,0),1);
}
