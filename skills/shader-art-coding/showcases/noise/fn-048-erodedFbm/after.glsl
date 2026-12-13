// Skerries | flood tide on a volcanic headland
// @render time=1.2
#define DEBUG_MODE 0 // 1 bed elevation | 2 normal | 3 foam | 5 shadow
const float RELIEF = 0.22;
const float SURGE = 0.026;
const vec3 SUN = normalize(vec3(0.58,0.72,0.58));
const vec3 EYE = vec3(0.0,-0.6,0.8);

float shore(vec2 p) {
    float mainland=p.x+0.91-0.36*p.y+0.2*sin(4.7*p.y);
    vec2 q=p-vec2(0.23,-0.04);
    q.x-=0.34*q.y;
    float needle=length(q*vec2(1.22,0.85))-0.405;
    float reef=length((p-vec2(0.74,-0.61))*vec2(1.0,1.36))-0.18;
    return min(mainland,min(needle,reef));
}

// Cut a shelf into the softer beds. The same rock extends below the surge.
float bed(vec2 p) {
    float d=shore(p);
    float r=erodedFbm(p*3.3+3.45,7);
    float face=d-0.32*r;
    return RELIEF*r - 0.31*max(-0.60,d)+0.23*smoothstep(0.01,0.21,-face)
         -0.124*smoothstep(0.095,0.45,face);
}
float visibility(vec3 p,float offset) {
    float v=1.0;
    float s=0.005+0.009*offset;
    for(int i=0;i<128;i++){
        vec3 q=p+s*SUN;
        v=min(v,smoothstep(-0.13,0.14,(q.z-bed(q.xy)+0.004)/s));
        if(v<0.001 || q.z>0.73) break;
        s+=0.009;
    }
    return v;
}
float wave(vec2 p,float t) {
    return 12.0*dot(p,vec2(1.0,0.28))+t+1.25*gradientNoise(p*2.4)+3.0*shore(p);
}
float seaLevel(vec2 p,float t) {
    float a=wave(p,t);
    return SURGE*(sin(a)-0.21*cos(2.0*a)+0.26*sin(22.0*p.x-8.0*p.y+2.0*t));
}
vec3 cliff(vec3 p,vec3 n,float shade){
    vec2 uv=vec2(p.x+0.57*p.y,p.z-0.18*p.x+0.09*p.y);
    float joint=fbm(uv*vec2(38,7),3);
    uv.y+=0.012*joint+0.008*gradientNoise(uv*31.0);
    float layer=0.82*fbm(uv*vec2(7,59),3)+0.42*joint;
    float crack=1.0-smoothstep(0.01,0.095,abs(gradientNoise(uv*vec2(17,4)+joint*0.25)));
    float grit=fbm(p.xy*83.0+32.0*p.z,3);
    float wet=1.0-smoothstep(0.02,0.12,p.z+grit*0.045);
    vec3 basalt=mix(vec3(0.042,0.039,0.04),vec3(0.29,0.22,0.17),
        smoothstep(-0.28,0.55,layer+0.58*grit-0.24*crack));
    float moss=smoothstep(0.24,0.35,p.z+0.1*grit)*smoothstep(0.49,0.86,n.z);
    vec3 turf=mix(vec3(0.064,0.081,0.014),vec3(0.42,0.226,0.037),
        smoothstep(-0.3,0.32,fbm(p.xy*9.0,4)+grit));
    vec3 base=mix(basalt,turf,moss)*(1.0-0.65*wet);
    float spec=pow(max(dot(n,normalize(SUN+EYE)),0.0),35.0);
    vec3 key=vec3(3.8,2.94,1.94)*shade;
    // Occlusion under ledges and cool light returned by the surf.
    vec2 side=n.xy*0.054;
    float openSky=0.46+0.54*smoothstep(-0.045,0.035,p.z-bed(p.xy+side));
    vec3 bounce=vec3(0.038,0.123,0.132)*(1.0-n.z)*exp(-6.0*p.z);
    return base*(bounce+key*max(dot(n,SUN),0.0)+vec3(0.22,0.31,0.42)*openSky*(0.56+0.44*n.z))
         +key*spec*(0.05+0.52*wet);
}
vec3 sea(vec2 p,float z,float shade,float t){
    float a=wave(p,t);
    vec2 orbit=vec2(cos(a),sin(a));
    vec2 q=p+0.014*orbit;
    vec2 warp=vec2(fbm(q*5.0,4),fbm(q*6.0+17.0,4));
    q+=0.047*warp;
    vec2 slope=gradientNoiseD(q*vec2(17,9)).yz*0.112
              +gradientNoiseD(q*vec2(49,21)+orbit*0.12).yz*0.067
              +gradientNoiseD(q*vec2(94,58)).yz*0.042;
    slope+=vec2(0.081,0.025)*(cos(a)+0.4*sin(2.0*a));
    vec3 n=normalize(vec3(-slope,1));
    float h=bed(p+0.012*slope);
    float depth=max(z-h,0.0);
    float turbulence=fbm(14.0*q,5);
    float fine=fbm(65.0*q,3);
    // Strand widths decay into thin filaments of spent foam.
    float curl=abs(gradientNoise(q*23.0+warp*0.42));
    float veil=1.0-smoothstep(0.0,0.14,curl+0.24*fine);
    float foamDepth=depth+0.12*turbulence+0.081*fine-0.041*sin(a);
    float foam=1.0-smoothstep(-0.026,0.081,foamDepth);
    foam+= (1.0-foam)*(0.18+0.65*veil)*(1.0-smoothstep(0.012,0.182,foamDepth));
    foam=mix(foam,0.89,0.79*(1.0-smoothstep(0.0,0.023,depth)));
    vec3 blue=mix(vec3(0.006,0.245,0.21),vec3(0.001,0.017,0.032),
        smoothstep(0.014,0.40,depth+0.1*turbulence));
    vec3 refl=reflect(-EYE,n);
    float fresnel=0.022+0.978*pow(clamp(1.0-dot(n,EYE),0.0,1.0),5.0);
    vec3 water=blue*(0.18+0.91*shade)*(1.0+0.56*warp.x+0.37*turbulence);
    water+=fresnel*vec3(0.53,0.8,1.05)*(0.46+2.0*max(0.0,1.0-refl.z));
    water+=vec3(1.7,1.4,1.1)*shade*pow(max(0.0,dot(refl,SUN)),65.0);
    vec3 white=(vec3(0.13,0.21,0.3)+shade*vec3(1.5,1.31,1.12))
        *(0.77+0.63*fine+0.43*turbulence+0.46*n.x);
#if DEBUG_MODE == 3
    return vec3(foam);
#endif
    return mix(water,white,foam);
}
vec3 coastView(vec2 uv,float t,float offset){
    vec2 base=uv*vec2(1.0,1.25);
    float level=seaLevel(base,t);
    for(int i=0;i<3;i++) level=seaLevel(base+vec2(0,-0.75*level),t);
    // Descend from the rock envelope along the orthographic sightline.
    float z=0.73;
    float hi=z;
    for(int i=0;i<112;i++){
        float gap=z-bed(base-vec2(0,0.75*z));
        if(gap<0.0 || z<=level)break;
        hi=z;
        z=max(level,z-max(0.0025,0.21*gap));
    }
    bool dry=z>level;
    if(dry){
        for(int i=0;i<6;i++){
            float mid=(z+hi)*0.5;
            if(mid>bed(base-vec2(0,0.75*mid)))hi=mid;
            else z=mid;
        }
    }
    vec3 p=vec3(base-vec2(0,0.75*z),z);
    float shade=visibility(p,offset);
#if DEBUG_MODE == 1
    return vec3(bed(base)+0.42);
#elif DEBUG_MODE == 5
    return vec3(shade);
#endif
    if(!dry)return sea(p.xy,z,shade,t);
    vec2 e=vec2(0.003,0);
    vec3 n=normalize(vec3(bed(p.xy-e.xy)-bed(p.xy+e.xy),
                          bed(p.xy-e.yx)-bed(p.xy+e.yx),2.0*e.x));
#if DEBUG_MODE == 2
    return 0.5+0.5*n;
#endif
    return cliff(p,n,shade);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t=6.2831853*fract(iTime/3.0);
    vec3 c=vec3(0);
    for(int i=0;i<4;i++){
        vec2 ofs=vec2(0.25,0.75);
        if(i==1)ofs=vec2(-0.75,0.25);
        if(i==2)ofs=vec2(-0.25,-0.75);
        if(i==3)ofs=vec2(0.75,-0.25);
        c+=0.25*tonemapAgX(coastView(uv+ofs/iResolution.y,t,0.25*float(i))*(1.42-0.11*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.0);
}
