// Second light | A grazing conjunction in a crowded stellar nursery.
// @render time=0.22
const float STEP_ANGLE = 0.055;
const float SHELL = 14.0;
const float RADIUS = 2.58;
const float FIELD = 9.25;
const int SAMPLES = 4; // 2 or 4

vec3 pinpoints(vec2 uv, float scale, float keep) {
    vec2 p=uv*scale;
    vec3 id=hash32(floor(p));
    vec2 x=fract(p)-0.23-0.54*id.xy;
    float r2=dot(x,x);
    float power=smoothstep(keep,1.0,id.z);
    return mix(vec3(0.47,0.7,1.0),vec3(1.0,0.67,0.36),id.x)
        *power*power*(exp(-150.0*r2)+0.042*exp(-22.0*r2));
}

// Direction at null infinity. Project the back sky onto a tangent chart.
vec3 nursery(vec3 v) {
    vec2 uv=v.xy/max(0.5,-v.z);
    float dust=fbm(uv*7.0,6,2.12,0.58);
    float w=uv.y+0.54*uv.x-0.073+0.055*dust;
    float lane=exp(-abs(w)*18.0);
    float edge=abs(w+0.025*dust);
    float smoke=fbm(uv*45.0+2.4*dust,5,2.04,0.63);
    float gas=lane*exp(3.5*dust+1.9*smoke)*smoothstep(0.0,0.027,edge);
    vec3 clouds=vec3(0.002,0.004,0.008)*exp(1.9*dust)
             +mix(vec3(0.008,0.04,0.062),vec3(0.14,0.071,0.038),smoothstep(0.17,0.7,dust+0.25*smoke))*gas;
    vec3 stars=pinpoints(uv,96.0,0.94)*2.2+pinpoints(uv,255.0,0.82)*0.45;
    return vec3(0.0008,0.0015,0.003)+smoothstep(0.76,0.97,-v.z)
          *(clouds+stars*(0.29+lane));
}

// A bundle of magnetic loops anchored at two points on the limb.
float arch(vec2 q,vec2 pole,float span,float t) {
    vec2 x=vec2(dot(q,vec2(-pole.y,pole.x)),dot(q,pole)-0.94)/span;
    if(length(x)>2.1) return 0.0;
    x.x+=0.32*x.y*x.y;
    x.y*=0.83+0.08*cos(t);
    float a=atan(x.y,x.x+0.00001);
    float ripple=fbm(x*4.0+0.28*vec2(cos(t),sin(t)),4);
    float r=length(x)+0.113*ripple;
    float thread=valueNoise(vec2(23.0*r,1.7*a));
    float envelope=exp(-9.0*abs(r-0.92))+0.4*exp(-15.0*abs(r-0.64));
    return envelope*(0.09+thread*thread*2.7)*exp(0.8*sin(4.0*a-2.0*t)+ripple);
}

vec3 furnace(vec2 q,float t) {
    float r=length(q);
    vec2 dir=q/max(r,0.0001);
    vec2 cycle=vec2(cos(t),sin(t));
    float h=max(r-1.0,0.0);
    float wind=fbm(dir*5.0+0.45*cycle+h,5,2.1,0.67);
    float plume=fbm(dir*36.0+wind+cycle*0.5+h*3.0,4);
    float haze=exp(-4.6*h+1.9*wind+0.65*plume);
    float loops=arch(q,vec2(0.8,0.6),0.39,t)
               +0.6*arch(q,vec2(-0.6,-0.8),0.19,t+2.0);
    float fringe=exp(-40.0*h+1.4*plume);
    vec3 fire=vec3(1.0,0.116,0.012);
    vec3 color=fire*(0.18*haze+0.73*fringe+5.3*loops+0.029*exp(-1.4*h));
    if(r<1.0) {
        float mu=sqrt(1.0-r*r);
        vec2 u=q*(1.0+0.23*(1.0-mu))+mu*0.07*cycle;
        float eddy=fbm(u*4.5+cycle*0.13,5,2.1,0.63);
        vec2 flow=u+0.04*vec2(eddy,gradientNoise(u*7.0+cycle*0.2));
        float cells=voronoi(flow*27.0,0.95).x;
        float gas=fbm(flow*15.0,4,2.15,0.67);
        float spots=length(flow-vec2(0.17,0.12))+gas*0.064;
        spots=min(spots,length(flow-vec2(-0.05,0.21))*1.55+gas*0.08);
        float heat=exp(2.25*eddy+gas*1.18-1.30*cells);
        heat*=0.012+smoothstep(0.048,0.139,spots);
        // Faculae around the cooler magnetic complex.
        float plage=exp(-6.0*abs(spots-0.19))*smoothstep(-0.25,0.4,gas);
        float flux=(0.105+mu)*heat*(0.84+2.6*plage);
        color=vec3(5.8,0.82,0.045)*flux+vec3(1.4,0.99,0.53)*flux*flux
             +fire*(0.25+0.35*loops)*exp(-26.0*(1.0-r));
    }
    return color;
}

vec3 transit(vec2 p,float t,bool winding) {
    float b=max(length(p),0.0001);
    vec2 axis=p/b;
    vec2 s=vec2(0.0,1.0/b);
    vec3 glow=vec3(0.0);
    if(!winding && b<2.61) return glow;
    for(int i=0;i<254;i++) {
        vec2 n=nullOrbitStep(s,STEP_ANGLE);
        if(n.x>=1.0) break;
        // The source is on the outgoing branch of a finite spherical screen.
        if(n.x<1.0/SHELL && s.x>=1.0/SHELL) {
            float a=STEP_ANGLE*(float(i)+(s.x-1.0/SHELL)/(s.x-n.x));
            vec3 v=vec3(axis*sin(a),cos(a));
            vec2 pos=vec2(2.86+0.83*cos(t),1.53*sin(t)+0.55);
            vec3 center=normalize(vec3(pos,-SHELL));
            vec3 east=normalize(vec3(-center.z,0.0,center.x));
            vec2 q=vec2(dot(v,east),dot(v,cross(east,center)))*SHELL/RADIUS;
            if(dot(v,center)>0.7) {
                // Only the disk-averaged radiance survives at this scale.
                if(winding) {
                    float edge=1.0-smoothstep(0.90,1.10,length(q));
                    float mu=sqrt(max(0.0,1.0-dot(q,q)));
                    return vec3(4.9,1.18,0.26)*edge*(0.27+mu);
                }
                glow=furnace(q,t)*smoothstep(0.70,0.83,dot(v,center));
                if(length(q)<1.0) return glow;
            }
        }
        if(n.x<=0.0) {
            float a=STEP_ANGLE*(float(i)+s.x/(s.x-n.x));
            if(winding) return glow;
            return glow+nursery(vec3(axis*sin(a),cos(a)));
        }
        s=n;
    }
    return glow;
}
// The next image winds once more around the hole. Its width at this
// alignment is much smaller than a pixel. Integrate in impact parameter
// over the narrow band where the outgoing crossing is near 3*pi.
vec3 fineImage(vec2 p,float t) {
    float b=length(p);
    float sigma=0.65*2.0*FIELD/iResolution.y;
    if(abs(b-2.601)>4.0*sigma+0.003) return vec3(0.0);
    vec3 sum=vec3(0.0);
    const float db=0.004/24.0;
    for(int k=0;k<24;k++) {
        float r=2.5995+db*(float(k)+0.5);
        float x=(r-b)/sigma;
        sum+=transit(p*(r/max(b,0.0001)),t,true)*exp(-0.5*x*x);
    }
    return sum*(0.3989423*db/sigma);
}

void mainImage(out vec4 fragColor,in vec2 fragCoord) {
    float t=2.0*PI*mod(iTime,3.0)/3.0;
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec2 center=FIELD*uv-vec2(1.32,0.12);
    vec3 fine=fineImage(center,t);
    vec3 sum=vec3(0.0);
    const vec2 taps[4]=vec2[4](vec2(-0.375,0.125),vec2(0.375,-0.125),
                               vec2(0.125,0.375),vec2(-0.125,-0.375));
    for(int i=0;i<SAMPLES;i++) {
        vec2 p=center+2.0*FIELD*taps[i]/iResolution.y;
        vec3 c=transit(p,t,false)+fine;
        // Broad veiling glare on the side of the larger image.
        vec2 flare=p-vec2(6.0,1.1+2.6*sin(t));
        c+=vec3(0.036,0.007,0.001)*exp(-0.051*dot(flare,flare));
        sum+=tonemapAgX(c/(1.0+0.26*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(sum/float(SAMPLES))+ditherTPDF(fragCoord,0),1.0);
}
