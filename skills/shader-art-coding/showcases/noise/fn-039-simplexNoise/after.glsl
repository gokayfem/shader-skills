// The Skerries | vertical aerial, one incoming swell per loop
// @render time=1.2
const float SUN_SLOPE=0.38;
const float SPACING=0.615;
const vec2 SUN=vec2(-0.8,0.6);

float swell(vec2 p,int count,float falloff){
    float n=0.0,w=0.54;
    for(int i=0;i<7;i++){
        if(i>=count) break;
        n+=w*simplexNoise(p);
        p=mat2(1.6,1.25,-1.25,1.6)*p+3.4;
        w*=falloff;
    }
    return n;
}
float stack(vec2 p,vec2 center,vec2 scale){
    vec2 b=abs(p-center)/scale;
    return (1.0-max(max(b.x,b.y),0.71*(b.x+b.y)))*scale.y;
}
// A long fault and three shorter broken ridges. Height zero is still water.
float geology(vec2 p,out vec3 info){
    vec2 r=mat2(0.8,-0.6,0.6,0.8)*p;
    float h=stack(r,vec2(-0.18,0.205),vec2(0.226,0.121));
    h=max(h,stack(r,vec2(-0.02,0.021),vec2(0.127,0.046)));
    h=max(h,stack(r,vec2(0.112,-0.24),vec2(0.173,0.087)));
    h=max(h,stack(r,vec2(0.22,-0.42),vec2(0.08,0.032)));
    float erosion=swell(p*6.4,5,0.52);
    vec2 u=r*vec2(7.5,16.0)+0.28*erosion;
    vec4 block=voronoi(u,0.85);
    float crack=block.y-block.x;
    float grain=hash12(block.zw);
    float lip=smoothstep(0.0,0.115,crack);
    info=vec3(grain,lip,erosion);
    return 0.56*h+0.054*erosion+0.028*(grain-0.52)*lip
         -0.014*(1.0-lip)-0.012*block.x+0.003*simplexNoise(r*vec2(39,126));
}
float relief(vec2 p){
    vec3 unused;
    return geology(p,unused);
}
float visibility(vec2 p,float z){
    float shade=1.0;
    float t=0.004;
    for(int i=0;i<11;i++){
        float clearance=z+t*SUN_SLOPE-relief(p+t*SUN);
        shade=min(shade,smoothstep(-0.16,0.16,clearance/t));
        t*=1.5;
    }
    return shade;
}
vec3 basalt(vec2 p,vec3 data,float z,float sun,float px){
    vec2 e=vec2(px,0);
    vec2 grad=vec2(relief(p+e)-relief(p-e),relief(p+e.yx)-relief(p-e.yx))/(2.0*px);
    vec3 N=normalize(vec3(-grad,1.0));
    vec3 L=normalize(vec3(SUN,SUN_SLOPE));
    float lambert=max(0.0,dot(N,L));
    float wet=1.0-smoothstep(0.0,0.033,z);
    vec2 r=mat2(0.8,-0.6,0.6,0.8)*p;
    float bands=swell(r*vec2(24,155)+data.z*2.0,2,0.45);
    float rust=smoothstep(0.20,0.57,bands+0.45*data.x+0.5*data.z);
    vec3 stone=mix(vec3(0.095,0.101,0.106),vec3(0.32,0.154,0.065),rust);
    stone*= (0.62+0.73*data.x+0.41*bands)*(0.41+0.59*data.y)*(1.0-0.68*wet);
    float spec=pow(max(0.0,dot(N,normalize(L+vec3(0,0,1)))),mix(13.0,55.0,wet));
    return stone*(vec3(0.23,0.33,0.46)*N.z+vec3(2.3,1.78,1.14)*lambert*sun)
          +sun*spec*(0.075+0.57*wet);
}
vec3 exposureSample(vec2 fragCoord){
    vec2 p=(fragCoord-0.5*iResolution.xy)/iResolution.y*0.87;
    float px=1.0/iResolution.y*0.87;
    float a=TAU*fract(iTime/3.0);
    vec2 orbit=vec2(cos(a),sin(a));
    vec3 data;
    float z=geology(p,data);
    // Bend the swell on the broad shelf, ignoring individual fissures.
    float shoal=exp(-3.4*length((p+vec2(0.24,-0.07))*vec2(0.85,1.4)))
              +0.8*exp(-4.8*length(p-vec2(0.24,-0.15)));
    vec2 dir=normalize(vec2(0.39,1.0));
    float offshore=dot(p,dir);
    vec2 q=p+0.009*orbit;
    float current=swell(q*4.5,5,0.48);
    float phase=TAU*(offshore+0.075*current-0.19*shoal)/SPACING+a;
    float tide=0.003+0.008*cos(phase)+0.002*current;
    float sun=visibility(p,max(z,tide));
    vec3 rock=basalt(p,data,z-tide,sun,max(px,0.0019));
    // Orbital water displacement and smaller cross-wind ripples
    vec2 flow=p-0.022*sin(phase)*dir+0.009*orbit.yx;
    vec2 eddy=vec2(swell(flow*9.0,4,0.52),swell(flow*9.0+31.0,4,0.52));
    vec2 uv=flow+0.020*eddy;
    float churn=swell(uv*18.0,4,0.57);
    float fines=0.68*swell(uv*60.0,3,0.53)
              +0.45*simplexNoise(143.0*(p-0.006*sin(phase)*dir)+0.16*orbit);
    float depth=max(0.0,tide-z);
    float bank=clamp(0.47-offshore+0.24*current+0.16*eddy.y,0.0,1.0);
    vec3 sea=mix(vec3(0.002,0.025,0.052),vec3(0.013,0.315,0.265),bank*bank);
    sea*=1.0+0.25*churn+0.26*eddy.x;
    sea=mix(sea,rock*vec3(0.38,0.9,0.84),exp(-depth*48.0));
    float breaker=phase+0.57*eddy.x+0.30*churn;
    float crest=exp(-11.0*(1.0-cos(breaker)));
    float wake=exp(-2.4*(1.0-cos(breaker-0.87)));
    float impact=exp(-depth*43.0)*(0.62+0.38*cos(phase-0.9));
    float energy=(0.83*crest+0.36*wake)*smoothstep(-0.9,0.16,0.21-offshore+current*0.63)+impact;
    sea+=vec3(0.01,0.19,0.16)*(0.43*wake+crest+impact);
    // Lacy streaks open into holes as the water drains.
    float lace=exp(-9.0*abs(churn+0.29*eddy.y));
    float foam=smoothstep(0.32,0.84,energy+0.46*churn+0.41*fines+0.24*lace);
    foam*=smoothstep(0.0,0.21,energy);
    vec3 froth=mix(vec3(0.21,0.44,0.53),vec3(1.85,1.86,1.76),
        smoothstep(0.25,1.43,energy+0.66*churn-0.58*fines));
    // Sheltered face below the curling lip, aerated spray above it.
    float trough=exp(-17.0*(1.0-cos(breaker+0.47)));
    sea*=1.0-0.45*trough*smoothstep(0.09,0.45,energy);
    froth*=1.0+0.27*fines+0.17*sin(breaker+0.65);
    sea=mix(sea,froth,foam);
    sea*=mix(vec3(0.19,0.33,0.44),vec3(1),sun);
    // Analytic ripple normals keep highlights independent of fragment quads.
    vec2 wind=vec2(p.x,p.y*1.75)+0.008*orbit;
    vec2 slope=0.038*simplexNoiseD(15.0*wind).yz
             +0.024*simplexNoiseD(33.0*wind-0.29*orbit.yx).yz
             +0.016*simplexNoiseD(68.0*wind+0.21*orbit).yz;
    slope.y*=1.32;
    slope+=0.085*sin(phase)*dir+0.12*eddy;
    vec2 glint=slope-0.78*(p-vec2(-0.47,0.38));
    float g2=dot(glint,glint);
    float width=0.007+px*4.0;
    sea+=sun*(1.0-foam)*vec3(1.0,0.82,0.58)*(0.006/width*exp(-g2/width)+0.041*exp(-14.0*g2));
    vec3 col=mix(sea,rock,smoothstep(-px,px,z-tide));
    col*=1.0-0.55*dot(p,p);
    return col*(1.0+0.19*col)/(1.0+col);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 col=vec3(0);
    vec2 offset=vec2(0.125,0.375);
    for(int i=0;i<4;i++){
        col+=0.25*exposureSample(fragCoord+offset);
        offset=vec2(-offset.y,offset.x);
    }
    fragColor=vec4(linearToSrgb(col),1);
}
