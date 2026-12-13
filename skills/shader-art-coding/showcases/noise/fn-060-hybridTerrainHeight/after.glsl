// Firewater — low sun over a travertine vent
// @render time=0.5
#define DEBUG_MODE 0 // 1 elevation | 2 normals | 5 inundation
const int OCTAVES = 5;
const float SURGE = 0.003;
const float STEAM = 1.0;

// Distance through the mineral succession, from blue throat to dry crust.
float field(vec2 p) {
    vec2 q = p + 0.115*vec2(fbm(p*1.4,3),fbm(p*1.4+9.1,3));
    float h = hybridTerrainHeight(q*1.18+3.2,OCTAVES);
    float r = length(q*vec2(0.88,1.14));
    float spill = exp(-5.2*abs(q.y+0.19-0.25*sin(q.x*3.0)));
    float outlet = abs(q.x-0.64+0.16*sin(q.y*6.0)+0.23*q.y);
    spill += 1.5*exp(-4.3*outlet)*smoothstep(0.5,1.2,-q.y);
    return 0.76*(r-0.87) + (h-0.5)*0.94 - 0.31*spill;
}

// Round the risers and flatten the treads. Remaining pools collect on low shelves.
vec2 relief(vec2 p) {
    float h = field(p);
    float u = h*7.5;
    float stepH = floor(u)+smoothstep(0.35,0.91,fract(u));
    float crust = mix(u,stepH,0.73)*0.018;
    float z = min(h,0.0)*0.55 + 0.092*tanh(crust*9.0)
        + (0.011+0.029*smoothstep(0.27,0.84,h))*fbm(p*4.8,4);
    return vec2(z,h);
}

float waves(vec2 p,float t) {
    vec2 wind=vec2(cos(t),sin(t));
    float r=length(p-vec2(-0.21,0.08));
    float cap=fbm(p*vec2(11.0,36.0)+0.42*wind,3);
    float phase=61.0*r-4.0*t+0.85*cap;
    float packet=0.55+0.45*cos(0.5*phase+0.3*sin(t));
    float arc=sin(phase)*packet;
    return 0.00132*cap+0.00182*arc*exp(-2.6*r)*smoothstep(0.0,0.05,r);
}

vec3 photograph(vec2 fragCoord) {
    vec2 uv = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t = TAU*fract(iTime/3.0);
    vec3 eye = vec3(0.11,-2.84,1.77);
    vec3 f = normalize(vec3(0,2.84,-1.89));
    vec3 rd = normalize(f*2.54+vec3(uv.x,-f.z*uv.y,f.y*uv.y));
    vec3 sun = normalize(vec3(-0.23,0.92,0.43));
    // Fixed bottom keeps dry rock stationary during a surge.
    const float bottom = -0.009;
    vec2 base = eye.xy + rd.xy*((bottom-eye.z)/rd.z);
    float px = clamp(-eye.z/(rd.z*iResolution.y),0.002,0.018);
    vec2 ray = rd.xy/rd.z;
    // Intersect the height graph from above down to the water plane.
    float lo=0.0, hi=0.15;
    for(int i=1;i<=22;i++){
        float z=0.15*(1.0-float(i)/22.0);
        if(relief(base+ray*z).x>=bottom+z){lo=z;break;}
        hi=z;
    }
    for(int i=0;i<5;i++){
        float z=0.5*(lo+hi);
        if(relief(base+ray*z).x>=bottom+z) lo=z;
        else hi=z;
    }
    vec2 p=base+ray*lo;
    vec2 hit=relief(p);
    float h=hit.y;
    float sea = SURGE*sin(t);
    vec2 surface=base+ray*(sea-bottom);
    vec2 dx=vec2(px*0.66,0.0),dy=dx.yx;
    vec2 slope=vec2(relief(p+dx).x-relief(p-dx).x,relief(p+dy).x-relief(p-dy).x)/(2.0*dx.x);
    float shadow=1.0;
    float reach=0.009;
    for(int i=0;i<10;i++){
        float rise=relief(p+sun.xy*reach).x-max(sea,hit.x);
        shadow=min(shadow,smoothstep(-0.09,0.12,sun.z+(0.002-rise)/reach));
        reach*=1.58;
    }
    float grit=fbm(p*44.0,3);
    float vein=fbm(p*9.3,4);
    float wet=1.0-smoothstep(0.0,0.033,hit.x-sea);
    float age=h+0.11*vein+0.048*grit;
    vec3 mat=mix(vec3(0.94,0.50,0.028),vec3(0.47,0.074,0.009),smoothstep(0.0,0.21,age));
    mat=mix(mat,vec3(0.86,0.79,0.66),smoothstep(0.29,0.405,age));
    mat=mix(mat,vec3(0.037,0.031,0.029),smoothstep(0.44,0.77,age+vein*0.36));
    // Thin interleaved ochre precipitate and white sinter along level rims.
    float band=0.5+0.5*cos(119.0*h+2.4*vein);
    mat*=mix(vec3(1.0),vec3(0.74,0.55,0.35),band*(1.0-smoothstep(0.22,0.59,h)));
    mat*= (1.0+0.48*grit+0.35*vein)*(1.0-0.38*wet);
    vec3 n=normalize(vec3(-slope-(0.06+0.09*wet)*gradientNoiseD(p*51.0).yz,1.0));
    vec3 halfV=normalize(sun-rd);
    float spec=pow(max(dot(n,halfV),0.0),mix(15.0,95.0,wet));
    vec3 key=vec3(3.8,2.55,1.42);
    vec3 sky=vec3(0.135,0.21,0.31);
    vec3 land=mat*sky*(0.4+0.6*n.z)+key*shadow*
        (mat*max(dot(n,sun),0.0)+spec*(0.007+0.67*wet));

    vec2 grad=vec2(waves(surface+dx,t)-waves(surface-dx,t),waves(surface+dy,t)-waves(surface-dy,t))/(2.0*dx.x);
    vec3 wn=normalize(vec3(-grad,1.0));
    float depth=max(0.0,sea-relief(surface-grad*0.07).x);
    vec3 trans=exp(-depth*vec3(83.0,18.0,8.0));
    vec3 water=mix(vec3(0.001,0.012,0.072),vec3(0.72,0.82,0.32)*(0.84+0.28*grit),trans);
    water+=vec3(0.0,0.28,0.28)*exp(-depth*8.0);
    float fres=0.021+0.979*pow(clamp(1.0+dot(rd,wn),0.0,1.0),5.0);
    float glow=pow(max(dot(reflect(rd,wn),sun),0.0),23.0);
    water=water*(0.23+0.77*shadow)*(1.0-fres)+fres*(sky*0.72+key*glow*0.13*shadow);
    water+=key*shadow*pow(max(dot(wn,halfV),0.0),820.0)*2.2;
    float line=sea+waves(p,t)-hit.x;
    float cover=smoothstep(-0.001,0.001,line);
    vec3 color=mix(land,water,cover);
    // Backlit drifting condensate, integrated above the mouth.
    float mist=0.0;
    for(int i=0;i<9;i++){
        float z=0.025+float(i)*0.051;
        vec2 q=base+ray*z;
        vec2 v=q-vec2(1.15,0.21)*z;
        vec2 core=v-vec2(-0.21,0.08);
        float plume=exp(-14.0*dot(core,core))+0.42*exp(-7.5*dot(v-0.27,v-0.27));
        float vapor=fbm(v*vec2(3.1,5.0)+vec2(0.32*cos(t+z*3.0),0.24*sin(t+z*3.0))+z*1.8,4);
        mist+=plume*smoothstep(-0.19,0.53,vapor)*0.079*smoothstep(hit.x,hit.x+0.03,z);
    }
    color=mix(color,vec3(1.6,1.31,0.97),clamp(STEAM*mist,0.0,1.0));
    color=mix(color,vec3(0.72,0.62,0.55),smoothstep(0.95,5.8,base.y)*0.21);
    color*=1.0-min(0.65,0.122*dot(uv,uv));
#if DEBUG_MODE == 1
    color=vec3(0.5+hit.x*2.0);
#elif DEBUG_MODE == 2
    color=n*0.5+0.5;
#elif DEBUG_MODE == 5
    color=vec3(cover);
#else
    color=tonemapAgX(max(color,vec3(0.0))*1.16);
#endif
    return color;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec3 sum=vec3(0.0);
    for(int i=0;i<4;i++) {
        vec2 tap=vec2(0.375,0.125);
        if(i==1) tap=vec2(-0.125,0.375);
        if(i==2) tap=vec2(-0.375,-0.125);
        if(i==3) tap=vec2(0.125,-0.375);
        sum+=photograph(fragCoord+tap);
    }
    vec3 result=sum*0.25;
#if DEBUG_MODE == 0
    result=linearToSrgb(result);
#endif
    fragColor=vec4(result,1.0);
}
