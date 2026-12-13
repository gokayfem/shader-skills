// Matins | the forest in a drop
// @render time=0.12
const int SAMPLES = 256;
const float LENS = 0.098;
const vec3 gold = vec3(1.0,0.415,0.106);
const vec3 sun = vec3(-0.069,0.098,0.99279);

// A sawtooth crown, with broken branch tips and a narrow trunk.
float fir(vec2 p,float count,float offset) {
    float x=p.x*count, id=floor(x);
    vec2 h=hash22(vec2(id,offset)*vec2(1.0,871.0));
    float y=(p.y-offset)*count;
    float z=(2.0+4.5*h.x)-y;
    float w=abs(fract(x)-0.36-0.28*h.y);
    float branch=fract(1.75*z+h.y+0.12*sin(42.0*w));
    return step(0.0,z)*step(w,max(0.023,min(0.54,z*0.145)*(0.26+0.74*branch)));
}
vec3 grove(vec3 d) {
    vec2 p=vec2(atan(d.x,d.z+0.00001),d.y);
    float r=length(d-sun);
    float slope=0.048*sin(9.0*p.x+0.46)+0.021*cos(19.0*p.x);
    vec3 sky = mix(vec3(1.9,0.58,0.16),vec3(0.06,0.26,0.51),smoothstep(-0.04,0.32,p.y));
    sky+=gold*(0.027/(0.003+r*r)+70.0*(1.0-smoothstep(0.022,0.024,r)));
    for(int m=0;m<3;m++) {
        float k=float(m);
        vec2 q=vec2(p.x+0.72*k,p.y-slope-0.055*sin(p.x*(5.0+k)+k*2.1)+0.111*k);
        float tree=max(1.0-step(-0.035,q.y),fir(q,60.0-21.0*k,-0.035));
        vec3 mist = vec3(0.005,0.045,0.054)+gold*0.41*exp(-8.0*r);
        sky=mix(sky,mist*exp(-1.5*k),tree);
    }
    // Close crowns frame a clearing. Light slips through gaps between leaves.
    vec2 uv=p*vec2(6.0,4.0);
    float leaf=valueNoise(uv+3.0)*0.58+valueNoise(uv*3.8)*0.25+valueNoise(uv*11.0)*0.17;
    float cut=0.55+smoothstep(0.045,0.25,r)*0.11;
    vec3 shade=vec3(0.001,0.012,0.016)*(0.38+2.9*leaf)+gold*0.10*exp(-14.0*r);
    sky=mix(shade,sky,smoothstep(cut-0.014,cut+0.014,leaf+0.37*exp(-9.0*r)));
    // Shafts of warm light in the gaps of the near hedge.
    vec2 cell=p*18.0;
    vec2 id=floor(cell);
    vec2 gap=fract(cell)-0.5-0.64*(hash22(id)-0.5);
    float spark=1.0-smoothstep(0.052,0.10,length(gap));
    sky+=spark*step(0.72,hash12(id+71.0))*gold*3.2;
    return sky;
}

float ring(float i,float a);
const vec2 hub=vec2(-0.88,2.807);
vec3 water(vec3 ray, vec3 n,vec3 entry,mat3 basis,float radius) {
    vec3 inside=refract(ray,n,0.75);
    vec3 exitN=n-2.0*dot(n,inside)*inside;
    vec3 outRay=refract(inside,-exitN,1.0/0.75);
    vec3 reflected=reflect(ray,n);
    float f=0.0204+0.9796*pow(clamp(1.0+dot(n,ray),0.0,1.0),5.0);
    vec3 behind=grove(outRay);
    float ridge=outRay.y+0.12+0.041*sin(13.0*outRay.x);
    float pine=max(1.0-step(0.0,ridge),fir(vec2(outRay.x,ridge),24.0,0.0));
    behind=mix(behind+vec3(0.08,0.18,0.23)*smoothstep(0.0,0.44,ridge),vec3(0.002,0.009,0.012),pine);
    // The embedded filament is seen through the water's front interface.
    vec3 localRay=inside*basis;
    float along=-entry.z/max(0.001,localRay.z);
    if(radius>0.1 && along>0.0 && along<radius*length(exitN-n)) {
        vec2 hit=entry.xy+localRay.xy*along-hub;
        float dist=abs(length(hit)-ring(0.0,atan(hit.x,-hit.y)));
        behind=mix(behind,vec3(0.25,0.18,0.08),0.34*(1.0-smoothstep(0.0006,0.0028,dist)));
    }
    vec3 front=grove(reflected);
    // Broad skylight on the far side of the camera.
    front+=vec3(0.32,0.60,0.95)*smoothstep(0.33,0.52,reflected.y);
    front+=vec3(90.0,106.0,120.0)*smoothstep(0.992,0.999,dot(reflected,normalize(vec3(-0.51,0.64,-0.58))));
    front+=gold*640.0*pow(max(dot(sun,reflected),0.0),340.0);
    vec3 bounce=reflect(inside,exitN);
    vec3 third=exitN-2.0*dot(exitN,bounce)*bounce;
    vec3 internal=grove(refract(bounce,-third,1.0/0.75));
    return (behind+internal*f)*(1.0-f)*(1.0-f)+f*front;
}

float ring(float i,float a) {
    float u=fract(a/0.30+0.3);
    return 2.87+i*0.561+0.038*sin(i*5.4+a*11.0)+0.22*u*(1.0-u)+0.031*exp(-abs(i)*8.0-28.0*min(abs(a-0.065),abs(a-0.656)));
}
vec2 anchor(float i,float a) {
    return hub+vec2(sin(a),-cos(a))*ring(i,a);
}
void bead(vec3 o,vec3 d,vec2 xy,float radius,inout float best,inout vec3 normal) {
    vec3 v=o-vec3(xy-vec2(0.0,0.48*radius),0.0);
    float b=-dot(v,d);
    vec3 nearP=v+d*b;
    float h=radius*radius-dot(nearP,nearP);
    if(h>0.0 && b-sqrt(max(h,0.0))<best) {
        best=b-sqrt(h);
        normal=nearP-d*sqrt(h);
    }
}

vec3 scene(vec3 ro,vec3 rd,float t) {
    float tilt=0.50+0.018*sin(t);
    float c=cos(tilt),s=sin(tilt);
    mat3 basis=mat3(c,0.0,s,0.0,1.0,0.0,-s,0.0,c);
    vec3 o=(ro-vec3(0.0,0.024*sin(t),4.0))*basis;
    vec3 d=rd*basis;
    vec2 p=(o-d*o.z/d.z).xy-hub;
    float a=atan(p.x,-p.y), r=length(p);
    float i=floor((r-2.87)/0.561+0.5);
    float best=100.0;
    vec3 n=vec3(0.0);
    bead(o,d,anchor(0.0,0.065),0.267,best,n);
    bead(o,d,anchor(0.0,0.656),0.227,best,n);
    for(int neighbor=-1;neighbor<=1;neighbor++) {
        float j=float(neighbor)+floor(a*24.0+0.5);
        vec2 h=hash22(vec2(j,i)+17.0);
        float angle=(j+0.26*(h.x-0.5))/24.0;
        vec2 q=anchor(i,angle);
        float radius=0.004+0.033*pow(h.y,3.0);
        if(length(q-anchor(0.0,0.065))>0.33 && length(q-anchor(0.0,0.656))>0.27)
            bead(o,d,q,radius,best,n);
    }
    // Condensation along the radial load lines.
    float spokeA=(floor(a/0.30+0.8)-0.3)*0.30;
    float index=floor(r*16.0+0.5);
    vec2 dew=hash22(vec2(floor(spokeA*100.0+0.5),index));
    vec2 radial=hub+vec2(sin(spokeA),-cos(spokeA))*(index+0.38*(dew.x-0.5))/16.0;
    if(abs(length(radial-hub)-ring(i,spokeA))>0.085)
        bead(o,d,radial,0.002+0.012*pow(dew.y,2.0),best,n);
    if(best<99.0) return water(rd,normalize(basis*n),o+d*best,basis,length(n));
    float across=abs(r-ring(i,a));
    float spoke=abs(fract(a/0.30+0.8)-0.5)*0.30*r;
    float silk=min(across,spoke*0.63);
    float fuzz=valueNoise(vec2(a*580.0,i));
    silk*=1.26-0.56*fuzz;
    float glint=pow(max(0.0,cos(21.0*a+2.6*i+0.27*sin(t))),8.0);
    vec3 fiber=mix(vec3(0.24,0.24,0.20),gold*3.0,glint);
    return mix(grove(rd),fiber,1.0-smoothstep(0.0007,0.0023,silk));
}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    float t = TAU*fract(iTime/3.0);
    float focusDist = 3.77-0.416*cos(t);
    vec3 sum=vec3(0.0);
    vec2 seed=hash22(fragCoord);
    for(int k=0;k<SAMPLES;k++){
        float s=float(k);
        vec2 jitter=fract(seed.yx+s*vec2(0.75487767,0.56984029))-0.5;
        vec2 uv=(2.0*(fragCoord+jitter)-iResolution.xy)/iResolution.y;
        vec2 xi=vec2(fract(seed.x+s*0.61803399),(s+seed.y)/float(SAMPLES));
        vec3 ro=vec3(0.0),rd;
        thinLensRay(mat3(1.0),uv,4.0,LENS,focusDist,xi,ro,rd);
        sum+=tonemapAgX(1.62*scene(ro,rd,t));
    }
    fragColor=vec4(linearToSrgb(sum/float(SAMPLES)),1.0);
}
