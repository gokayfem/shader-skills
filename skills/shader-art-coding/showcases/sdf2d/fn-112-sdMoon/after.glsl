// The last valley | synthetic bracketed eclipse
// @render time=0.96
#define DEBUG_MODE 0
const float R = 0.575;
const float occultor = 0.633;
const float relief = 0.004;
const vec2 bearing = vec2(0.91,-0.41460825);

vec2 across(vec2 v){return vec2(-v.y,v.x);}
vec2 frameOf(vec2 p,vec2 v){return vec2(dot(p,v),dot(p,across(v)));}
float sqrE(float x){return exp(-x*x);}

// Superpose sheets at different depths. Large plumes bend slowly,
// while fine filaments share the direction of their parent sheet.
float streamer(vec2 n,float h,float phase,float seed){
    vec2 k=n+seed;
    float bend=gradientNoise(2.7*k)*0.46+0.035*sin(phase-h*3.0+seed);
    vec2 u=k+across(n)*bend*h/(1.0+h);
    float fan=gradientNoise(u*5.0);
    float jets=gradientNoise(u*16.0+h*0.7);
    float threads=gradientNoise(u*56.0+h)+0.65*gradientNoise(u*139.0+h*1.7);
    return exp(2.3*fan+1.35*jets+0.82*threads);
}

// A family of nested magnetic arches in a local tangent plane.
float arch(vec2 p,vec2 pole,float size,float t){
    vec2 a=frameOf(p,pole);
    vec2 u=vec2(a.y,a.x-R)/size;
    if(dot(u,u)>4.0)return 0.0;
    u.x+=u.y*(0.36+0.06*sin(t));
    u.y*=0.79+0.045*cos(t);
    float turbulenceA=fbm(u*5.0+0.11*vec2(sin(t),cos(t)),4);
    float s=length(u)+0.145*turbulenceA;
    float filament=gradientNoise(vec2(28.0*s,u.x*2.0));
    return (sqrE((s-0.78)*5.0)+0.3*sqrE((s-0.52)*8.0))*exp(1.75*filament+1.35*turbulenceA);
}

// Near-opposition earthshine. Equal-area radial projection compresses
// the basins toward the silhouette. Ejecta fade away from each rim.
float earthshine(vec2 m){
    float z=sqrt(max(0.0,1.0-dot(m,m)));
    vec2 u=m*sqrt(2.0/(1.0+z));
    float rock=fbm(u*6.2,6,2.12,0.69);
    float highland=smoothstep(-0.17,0.02,rock+0.19*gradientNoise(u*2.3)-0.12*u.y);
    float albedo=0.4+0.58*highland+0.33*rock+0.26*fbm(u*57.0,3);
    for(int i=0;i<3;i++){
        vec2 tile=u*(3.7*exp2(float(i)))+7.8*float(i);
        vec2 id=floor(tile);
        vec2 v=fract(tile)-0.31-0.38*hash22(id);
        float radius=0.027+0.119*pow(hash12(id+3.3),3.0);
        float x=length(v)/radius;
        float rays=gradientNoise(v/max(length(v),0.001)*6.0);
        albedo+=smoothstep(0.0,0.3,0.3-length(v))*
          (0.74*sqrE((x-1.0)*4.5)-0.24*sqrE(x)+
           (0.31+0.49*rays)*exp(-0.7*abs(x-1.0)));
    }
    return max(0.1,albedo)*(0.45+0.55*z);
}

vec3 plate(vec2 p,float t,float px){
    vec2 offset=bearing*(0.09+0.073*cos(t))+across(bearing)*0.07*sin(t);
    float d=length(offset);
    vec2 axis=offset/d;
    vec2 q=frameOf(p,axis);
    vec2 m=p-offset;
    vec2 nm=m/max(length(m),1e-6);
    float rb=occultor+relief*(fbm(nm*48.0,4)+0.4*gradientNoise(nm*163.0));
    float limb=length(m)-rb;
    float visible=smoothstep(-px,px,limb);
    float r=length(p);
    float h=max(r-R,0.0);
    vec2 n=p/max(r,1e-6);
    float gap=d+R-occultor;
    // Rotating coordinates places the moving occultor on local +X.
    // Clamp the helper at internal tangency when the crescent is empty.
    float f=sdMoon(q,max(d,rb-R),R,rb);
    // Below internal tangency no photosphere survives the cut.
    float disc=(1.0-smoothstep(-px,px,f))*smoothstep(-px,px,d+R-rb);
#if DEBUG_MODE == 1
    return vec3(disc);
#endif
    float bracket=1.0-0.8*smoothstep(0.0,0.095,gap);
    float plumes=streamer(n,h,t,0.0)+0.58*streamer(n,h,t,13.1);
    float equator=dot(n,normalize(vec2(1.0,0.26)));
    float falloff=exp(-h*(7.4-3.7*equator*equator));
    float k=(0.16+0.18*plumes)*falloff+0.48*exp(-21.0*h);
    vec3 sky=vec3(0.0005,0.001,0.003);
    vec2 starUV=p*8.0;
    vec2 id=floor(starUV);
    vec2 delta=fract(starUV)-0.15-0.7*hash22(id);
    sky+=vec3(0.8,0.9,1.0)*sqrE(length(delta)/max(px*10.0,0.018))*0.34*pow(hash12(id+17.0),14.0);
    vec3 corona=mix(vec3(1.0,0.94,0.92),vec3(0.38,0.62,1.0),smoothstep(0.0,0.31,h))*k;
    float spicules=exp(1.6*gradientNoise(n*100.0)+gradientNoise(n*35.0));
    float fire=arch(p,normalize(vec2(-0.76,0.65)),0.108,t)
              +arch(p,normalize(vec2(-0.88,0.475)),0.041,t+1.3)
              +arch(p,normalize(vec2(0.91,-0.41)),0.055,t+3.0);
    fire+=spicules*(exp(-h*95.0)+2.0*exp(-h*260.0));
    vec3 col=visible*(sky+corona*bracket+vec3(6.1,0.055,0.033)*fire);
    if(limb<px){
        col+=(1.0-visible)*vec3(0.005,0.0065,0.0085)*earthshine(m/occultor)*bracket;
    }
    float mu=sqrt(max(0.0,1.0-r*r/(R*R)));
    float cells=1.0+0.33*fbm(p*116.0,3);
    col+=disc*vec3(18.0,11.0,5.1)*(0.45+mu)*cells;

    // Integrate scattered light over a fixed arc on the solar limb.
    // Soft support across the horns keeps flare continuous at contact.
    float haze=0.0;
    for(int i=0;i<48;i++){
        float angle=(float(i)+0.5)*0.105-2.52;
        vec2 site=-R*(cos(angle)*bearing+sin(angle)*across(bearing));
        float aperture=smoothstep(0.0,0.057,length(site-offset)-occultor);
        vec2 deltaS=p-site;
        float kernel=1.0/(1.0+78.0*dot(deltaS,deltaS));
        haze+=aperture*kernel*kernel;
    }
    float x=max(0.0,f);
    col+=vec3(1.0,0.54,0.22)*haze*(0.19+0.29*exp(-36.0*x));
    vec2 b=p+axis*R;
    float burst=sqrE((gap-0.012)/0.018)*smoothstep(-0.002,0.005,gap);
    float l=length(b);
    float spike=sqrE(b.y/(0.002+0.009*l))*exp(-l*3.5);
    col+=vec3(1.0,0.72,0.42)*burst*(49.0*exp(-l*29.0)+0.75*exp(-l*5.5)+0.86*spike);
    return tonemapAgX(col);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float px=1.0/iResolution.y;
    vec2 p=(2.0*fragCoord-iResolution.xy)*px+vec2(0.14,0.0);
    vec3 c=vec3(0.0);
    for(int i=0;i<4;i++){
        vec2 sub=vec2(float(i%2),float(i/2))-0.5;
        c+=0.25*plate(p+sub*px,6.2831853*fract(iTime/3.0),px*0.66);
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.0);
}
