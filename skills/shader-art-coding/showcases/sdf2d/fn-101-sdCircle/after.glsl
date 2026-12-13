// Sunbreak • day gecko in the understory
// @render time=0.55
#define DEBUG_MODE 0 // 1 pupil field, 5 aperture mask
#define SAMPLES 12
const float IRIS=0.647;
const float RESPONSE=0.098;
const vec3 KEY=vec3(-0.64,0.60,0.48);
float bell(float x){return exp(-x*x);}
float g(vec2 p){return valueNoise(p)-0.5;}
float cloud(vec2 p){return g(p)+0.52*g(p*2.13)+0.27*g(p*4.46)+0.15*g(p*9.3);}

// Smooth the junctions between scales by weighting neighboring nuclei.
// The derivative of the nearest nucleus' weight rolls each lip down into its seam.
vec3 scales(vec2 p, float d, vec2 radial, float sun){
    vec2 warp=vec2(cloud(p*2.2),cloud(p*2.6+4.1));
    vec2 q=vec2(9.8,13.5)*(p+0.064*warp+0.2*radial*exp(-4.0*max(d,0.0)));
    q.y+=0.23*q.x;
    vec2 v=vec2(0),id=vec2(0),avg=vec2(0);
    float nearest=8.0,total=0.0;
    for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){
        vec2 k=floor(q)+vec2(i,j);
        vec2 f=q-k-0.5-0.69*(hash22(k)-0.5);
        float a=dot(f,f);
        float w=exp(-10.0*a);
        avg+=w*f; total+=w;
        if(a<nearest){nearest=a;v=f;id=k;}
    }
    float apex=exp(-10.0*nearest)/total;
    float seam=smoothstep(0.45,0.97,apex);
    float rnd=hash12(id+53.5);
    vec2 slope=0.67*v+5.5*(v-avg/total)*apex;
    vec3 pores=valueNoiseD(135.0*p+1.4*warp);
    slope+=0.15*pores.yz+0.14*valueNoiseD(p*49.0).yz;
    slope+=radial*(0.75*bell((d-0.22)*7.2)-0.38*bell((d-0.34)*9.0));
    slope+=vec2(0.14*p.x,0.45*p.y);
    vec3 n=normalize(vec3(slope,1.0));
    float mottling=cloud(id*0.112)+0.29*rnd+0.15*warp.y;
    vec3 pigment=mix(vec3(0.006,0.095,0.103),vec3(0.075,0.35,0.165),
        smoothstep(-0.28,0.35,mottling));
    pigment=mix(pigment,vec3(0.45,0.61,0.052),smoothstep(0.18,0.73,mottling+p.y*0.31));
    pigment=mix(pigment,vec3(0.56,0.28,0.065),smoothstep(0.4,0.65,cloud(id*0.21+13.2)));
    pigment*=0.45+0.83*rnd+0.3*pores.x+0.28*cloud(p*24.0);
    float diffuse=max(0.0,dot(n,KEY));
    float spec=max(0.0,dot(n,normalize(KEY+vec3(0,0,1))));
    vec3 col=pigment*(vec3(0.11,0.19,0.25)+sun*diffuse*vec3(1.15,0.91,0.53));
    col+=sun*(0.047*pow(spec,14.0)+0.38*pow(spec,95.0)*(0.2+pores.x));
    return col*(0.39+0.61*seam)*(0.22+0.78*smoothstep(0.115,0.245,d));
}

// A continuous scalloped fold of skin, with small overlapping radial plates.
vec3 socket(vec2 p, float d, vec2 ray, float sun, vec3 base){
    vec2 tangent=vec2(-ray.y,ray.x);
    float angle=atan(ray.y,ray.x);
    float a=angle*74.0/6.2831853+0.63*cloud(ray*8.0)+d*(2.6+5.0*g(ray*6.0))+0.092*cloud(p*36.0);
    float side=fract(a)-0.5;
    float split=bell(side*7.2)*(0.66+0.66*g(ray*25.0));
    float lip=d-0.008*split+0.01*g(ray*13.0);
    float width=1.0+0.20*cloud(ray*5.0)+0.14*ray.y;
    lip/=width;
    float h=(lip-0.078)*12.0;
    vec3 n=normalize(vec3(ray*h*1.8-tangent*(side*split*9.0+0.18*sin(25.13*a))
                +0.25*valueNoiseD(p*114.0).yz+0.16*valueNoiseD(p*41.0).yz,1.0));
    float shine=max(0.0,dot(n,normalize(KEY+vec3(0,0,1))));
    vec3 dye=mix(vec3(0.13,0.047,0.012),vec3(0.91,0.49,0.11),smoothstep(-0.06,0.46,cloud(ray*4.0)+0.25));
    dye=mix(dye,vec3(0.11,0.31,0.19),smoothstep(0.065,0.175,lip));
    vec3 col=dye*(0.55+0.38*cloud(p*53.0)+0.39*cloud(p*17.0))*(0.29+max(dot(n,KEY),0.0)*sun);
    col+=0.44*pow(shine,53.0)*sun;
    col*=(1.0-0.68*split)*smoothstep(-0.016,0.045,lip)*(1.0-0.84*smoothstep(0.11,0.165,lip));
    col+=vec3(0.12,0.14,0.13)*bell((lip-0.013)*180.0)*max(0.0,-dot(ray,KEY.xy));
    return mix(col,base,smoothstep(0.131,0.166,lip));
}

// Parameterize pigment in the stretching annulus, anchored at both rims.
vec3 stroma(vec2 p,vec2 ray,float pupil,float radius,float d,float sun){
    float u=clamp(pupil/(IRIS-radius),0.0,1.0);
    vec2 q=ray*(0.62+0.38*u);
    float loop=cloud(q*9.0);
    vec2 strand=ray+vec2(-ray.y,ray.x)*(0.034*loop+0.009*cloud(39.0*q));
    float fiber=cloud(strand*29.0+u*2.0)+0.39*g(strand*115.0+u*7.1);
    float folds=cloud(q*32.0)+0.37*cloud(q*81.0);
    float ridge=u-0.27-0.11*loop-0.14*fiber;
    float pigment=0.49+0.39*fiber+0.28*folds+0.13*loop-0.33*bell(ridge*16.0);
    vec3 c=mix(vec3(0.038,0.009,0.004),vec3(0.87,0.29,0.026),smoothstep(0.13,0.66,pigment));
    c=mix(c,vec3(1.21,0.85,0.34),smoothstep(0.55,1.03,pigment));
    c*=1.0+0.36*cloud(q*112.0);
    c*=0.047+0.953*smoothstep(0.0,0.056,pupil+0.016*folds);
    c*=0.035+0.965*smoothstep(0.034,0.177,-d+0.034*fiber);
    // The brow blocks the key on the upper side.
    float shade=smoothstep(-0.04,0.24,-sdCircle(p+KEY.xy*0.21,IRIS));
    return c*(vec3(0.14,0.17,0.21)+sun*shade*vec3(1.4,1.21,0.94));
}

vec3 cornea(vec2 p,float d,float t,float sun){
    vec3 n=vec3(p/0.82,sqrt(max(0.0,1.0-dot(p,p)/0.6724)));
    vec3 r=reflect(vec3(0,0,-1),n);
    vec2 q=r.xy+0.22*r.z+vec2(0.04*sin(t),0.024*cos(t));
    float canopy=cloud(q*4.7)+0.3*cloud(q*17.0);
    float sky=smoothstep(0.24,0.59,canopy+0.68*r.y);
    float bough=abs(q.y-0.72*q.x-0.39-0.11*g(q*3.0));
    sky*=smoothstep(0.025,0.082,bough);
    vec3 env=vec3(0.021,0.055,0.091)*(0.16+sky*2.6)*smoothstep(-0.42,0.54,r.y);
    float a=length(r-KEY);
    env+=(vec3(1.0,0.94,0.77)*sun)*(9.0*bell(14.0*a)+0.27*bell(4.7*a))*(0.15+sky);
    // Grazing reflection from the wet inner edge.
    float wet=bell((d+0.015+0.004*g(p*42.0))*280.0);
    env+=wet*vec3(0.31,0.43,0.53)*max(0.0,-dot(p,KEY.xy))*(1.0+cloud(p*18.0));
    return env*(1.0+19.0*pow(1.0-n.z,3.0))*smoothstep(0.0,0.036,-d);
}

vec3 study(vec2 p,float t,float px){
    float sun=0.51+0.38*sin(t);
    // Dappled edge of the moving gap in the canopy.
    sun*=0.48+0.62*smoothstep(-0.41,0.34,0.46+0.52*sin(t)+0.46*p.y
                  +0.62*cloud(p*1.62+vec2(0.16*cos(t),0.12*sin(t))));
    float radius=0.342-RESPONSE*sin(t-0.46);
    float d=sdCircle(p,IRIS);
    float pupil=sdCircle(p,radius);
    vec2 ray=p/max(0.0001,length(p));
    float rim=d+0.012*cloud(p*6.0)+0.029*p.y;
    vec3 c=vec3(0);
    if(rim>-px){
        float visibility=smoothstep(0.0,0.17,rim+0.16*dot(ray,KEY.xy)-0.09);
        c=scales(p,rim,ray,sun*visibility)*(0.51+0.49*visibility);
        if(rim<0.26)c=socket(p,rim,ray,sun,c);
    }
    if(rim<px){
        vec3 iris=stroma(p,ray,pupil,radius,d,sun);
        vec3 eye=mix(iris,vec3(0.001,0.0018,0.002),fillAA(pupil,px));
        eye+=cornea(p,rim,t,sun);
        c=mix(c,eye,fillAA(rim,px));
    }
#if DEBUG_MODE == 1
    return debugDistance(pupil);
#elif DEBUG_MODE == 5
    return vec3(fillAA(pupil,px));
#endif
    return c*exp(-0.64*dot(p,p));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float px=2.0/iResolution.y;
    float t=6.28318530718*fract(iTime/3.0);
    vec2 p=(fragCoord-0.5*iResolution.xy)*px-vec2(0.245,0.018);
    vec3 col=vec3(0);
    for(int i=0;i<SAMPLES;i++){
        vec2 j=aaOffset(i);
        vec2 s=p+j*(px+0.025*smoothstep(0.83,1.75,length(p)));
        col+=tonemapAgX(2.1*study(s,t,px));
    }
    fragColor=vec4(linearToSrgb(col/float(SAMPLES))+ditherTPDF(fragCoord,0),1.0);
}
