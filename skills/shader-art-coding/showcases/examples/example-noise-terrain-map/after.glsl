// Melt season • a top-down relief map. Warped broad hills, ridged mountains
// and cellular breakup feed a separate contour network. Artistic hydrology.
// @render time=2.0
#define DEBUG_MODE 0 // 0 shaded biome map | 1 height | 2 normals | 5 river mask
const int OCTAVES = 5;
const float WORLD_SCALE = 5.0;
const float RIVER_WIDTH = 0.10;
const float CURRENT = 0.32;

// z is signed depth, xy are transverse and upstream coordinates, w is
// the tributary weight. Both the water and relief use this catchment.
struct Basin {
    vec4 stream;
    float height;
    float gravel;
};

Basin basin(vec2 p) {
    float y = p.y + 0.11*sin(p.x*1.3)+0.18*sin(p.x*0.43);
    float bedrock = hybridTerrainHeight(p*0.32+vec2(2.3,-1.2), OCTAVES);
    float folds = fbm(p*0.57,4);
    float talus = fbm(p*5.2,3);
    float massif = fbm(p*0.21+vec2(2.7,4.9),4);
    float spine = 1.94*sin(y*0.78)+0.42*sin(y*1.39+0.2);
    float tangent = 1.51*cos(y*0.78)+0.58*cos(y*1.39+0.2);
    float x = (p.x-spine-0.65*folds)*inversesqrt(1.0+0.34*tangent*tangent);
    float bend = 1.18*sin(y*0.78)+0.81*sin(y*1.39+0.2);
    // Point bars grow on the inside of bends. On exposed outside banks
    // the bedrock runs directly to the water and confines the channel.
    float inner = smoothstep(-0.52,0.47,-bend*x);
    float rock = bedrock-0.60;
    float bench = abs(x)-0.73*inner+1.65*massif+0.45*folds+0.57*rock;
    float width = RIVER_WIDTH*(4.6+2.1*inner-1.8*massif+1.25*folds);
    float uvBar = x+0.11*sin(2.4*y)+0.24*folds;
    float bar = fbm(vec2(uvBar*4.5,y*0.89),4);
    float depth = width-abs(x)+0.17*talus+0.23*bar
                - inner*max(0.0,bar+0.21)*0.88-0.13*rock;
    // Tributary thalwegs are minima of the same warped cross-section
    // that builds the spurs. Resistance diverts each creek around rock.
    float r = abs(p.x);
    float divide = 0.55*folds+0.27*rock+0.073*talus;
    float west = y-0.29*r-0.36*sin(1.69*r)+divide;
    float east = y-2.91-0.43*(r-1.08)+divide-0.26*sin(2.3*r);
    float w = length(vec2(west,max(0.0,p.x)));
    float a = length(vec2(east,max(0.0,1.01-p.x)));
    float side = min(w,a);
    float crossValley = w<a ? west : east;
    float reach = 1.0-smoothstep(3.5,6.9,r);
    float creek = RIVER_WIDTH*reach*(0.88-0.082*r)-side-0.07*(1.0-reach);
    float tributary = smoothstep(-0.04,0.08,creek-depth);
    depth = max(depth,creek);
    vec2 st = mix(vec2(x,y),vec2(crossValley,r),step(0.5,tributary));

    float spur = smoothstep(0.08,1.62,side+0.17*folds);
    float highland = smoothstep(0.13,5.3,abs(p.x)+massif*2.7+folds+0.14*y);
    float bluff = smoothstep(0.0,1.56,bench);
    float relief = clamp(0.60+1.49*rock+0.16*folds,0.07,0.96);
    float wall = (0.14*bluff+0.67*highland)*relief;

    float valley = mix(0.004*r*r,wall,spur);
    float bank = max(0.0,-depth);
    // The main channel has a continuous falling surface. Blend the
    // tributary floors down to this datum as they enter the floodplain.
    float h = 0.12+0.0028*y + min(wall,valley)
              * smoothstep(0.0,2.41,max(0.0,abs(x)-0.33+0.44*folds))
              * smoothstep(0.0,0.36,max(0.0,abs(x)-width-0.17*talus-0.23*bar+0.13*rock))
              + 0.009*smoothstep(0.0,0.23,bank);
    float gravel = inner*0.28+0.23*bar+0.18*talus+0.062*(1.0-spur)-0.23*highland;
    return Basin(vec4(st,depth,tributary),h,gravel);
}

vec2 terrainMapFields(Basin b,float e) {
    return vec2(b.height,smoothstep(-0.75*e,0.75*e,b.stream.z));
}

float sunlight(vec2 p,float h,vec2 sun) {
    float horizon = 0.0;
    float t = 0.037;
    for(int i=0;i<22;i++) {
        horizon = max(horizon,(basin(p+sun*t).height-h)/t);
        t *= 1.247;
    }
    return 1.0-smoothstep(0.092,0.198,horizon);
}

// Jittered crown footprint, lit cone and tapered projected shadow.
// Components are coverage, sun-facing needles and ground occlusion.
vec3 trees(vec2 p,vec2 sun,float density,float e) {
    vec2 q = p*14.5;
    vec3 result = vec3(0.0);
    float aa = min(0.48,7.25*e);
    for(int j=-1;j<=1;j++) for(int i=-1;i<=1;i++) {
        vec2 id = floor(q)+vec2(i,j);
        vec2 rnd = hash22(id);
        vec2 d = q-id-0.5-(rnd-0.5)*0.88;
        float size = hash12(id+5.8);
        float presence = smoothstep(size-0.13,size+0.13,density);
        float radius = 0.16+0.30*hash12(id-12.2);
        float crown = (1.0-smoothstep(radius-aa,radius+aa,length(d)))*presence;
        float lit = clamp(0.43+0.81*dot(d,sun)/radius,0.0,1.0);
        float t = clamp(-dot(d,sun),0.0,1.15*radius+0.35);
        float shadow = presence*(1.0-smoothstep(-aa,aa,length(d+sun*t)-radius+0.29*t));
        result.z = max(result.z,shadow);
        if(crown>result.x) result.xy = vec2(crown,lit*(0.71+0.54*rnd.y));
    }
    return result;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec2 p = mat2(0.91,0.415,-0.415,0.91)*uv*WORLD_SCALE*0.91+vec2(-0.12,0.41);
    float e = 1.82*WORLD_SCALE/iResolution.y;
    Basin b = basin(p);
    vec2 field = terrainMapFields(b,e);
    float h = field.x;
    vec2 dx = vec2(e,0.0), dy = dx.yx;
    vec2 east = vec2(basin(p+dx).height,basin(p-dx).height);
    vec2 north = vec2(basin(p+dy).height,basin(p-dy).height);
    vec2 slope = vec2(east.x-east.y,north.x-north.y)/(2.0*e);
    vec3 n = normalize(vec3(-slope.x,0.48,-slope.y));
    vec3 col;
#if DEBUG_MODE == 1
    col = vec3(h);
#elif DEBUG_MODE == 2
    col = n*0.5+0.5;
#elif DEBUG_MODE == 5
    col = vec3(field.y);
#else
    vec2 sun = normalize(vec2(-0.99,0.14));
    float shadow = sunlight(p,h,sun);
    float sky = fbm(p*0.34+vec2(3.5-iTime*0.093,0.05*iTime),5);
    float beam = shadow*(1.0-0.77*smoothstep(0.06,0.42,sky));
    float cavity = (east.x+east.y+north.x+north.y-4.0*h)/e;
    float ao = 1.0-0.36*smoothstep(0.0,0.6,cavity);
    float sunlit = max(dot(n,normalize(vec3(sun.x,0.31,sun.y))),0.0);
    vec3 direct = vec3(4.2,2.81,1.65)*beam;
    vec3 ambient = vec3(0.154,0.237,0.354)*(0.51+0.49*n.y);
    float grain = fbm(p*19.0,3);
    float clump = fbm(p*1.71,5);
    float d = b.stream.z;
    float gravel = (1.0-smoothstep(0.01,0.13,-d-b.gravel+0.34*clump+0.10*grain))
                 *smoothstep(0.72,0.98,n.y);
    float wet = 1.0-smoothstep(0.01,0.13,-d+0.085*grain);
    float crag = smoothstep(0.23,0.39,h+0.14*clump+0.23*(1.0-n.y));
    float snow = smoothstep(0.455,0.545,h+0.19*clump+0.047*grain
                           -0.043*sunlit+0.013*cavity);
    vec3 rock = srgbToLinear(vec3(0.39,0.37,0.34))*(1.0+0.42*grain);
    vec3 grass = srgbToLinear(vec3(0.63,0.41,0.17))*(1.0+0.61*clump+0.35*grain);
    vec3 soil = mix(grass,rock,crag);
    soil = mix(soil,srgbToLinear(vec3(0.86,0.93,1.0)),snow);
    vec3 shingle = srgbToLinear(vec3(0.74,0.69,0.61))*(1.0+0.61*grain-0.6*wet);
    soil = mix(soil,shingle,gravel);
    // Powder fills small crevices and returns diffuse skylight.
    ambient = mix(ambient,vec3(0.19,0.29,0.44),0.34*snow);
    ao = mix(ao,1.0,0.34*snow);
    float forest = smoothstep(0.04,0.41,-d-0.41*b.gravel+0.19*grain)
                 * (1.0-smoothstep(0.17,0.29,h+0.23*clump))*(1.0-gravel);
    vec3 pine = trees(p,sun,forest,e)*smoothstep(0.0,0.05,forest);
    float autumn = smoothstep(0.16,0.45,fbm(p*1.86+9.2,4)+0.47*grain);
    vec3 needles = mix(srgbToLinear(vec3(0.145,0.235,0.193)),
                       srgbToLinear(vec3(0.96,0.52,0.08)),autumn);
    soil = mix(soil,needles*0.53,forest);
    col = soil*(ambient+direct*sunlit*(1.0-0.86*pine.z))*ao;
    col = mix(col,needles*(ambient+direct*pine.y),pine.x);
    vec2 flow = b.stream.xy*vec2(9.0,3.1);
    flow.y += iTime*CURRENT*3.1;
    float streak = fbmLod(flow+0.63*gradientNoise(p*3.0),4,e*8.0);
    float ripple = fbmLod(flow*2.1+vec2(4.5,iTime*CURRENT),3,e*16.0);
    // At a confluence, attenuate both sets of moving streaks in the
    // mixing zone rather than sweeping the texture through the land.
    float mixing = 4.0*b.stream.w*(1.0-b.stream.w);
    streak *= 1.0-mixing;
    ripple *= 1.0-mixing;
    float deep = max(0.0,d*(1.0+1.6*b.stream.w)+0.11*streak);
    vec3 transmittance = exp(-vec3(13.0,5.5,4.7)*deep);
    vec3 water = mix(vec3(0.002,0.053,0.074),vec3(0.25,0.61,0.45),transmittance);
    water *= (0.25+0.83*beam)*(1.0+0.32*streak);
    float foam = smoothstep(0.18,0.47,streak+0.68*ripple+0.16*grain);
    water += (0.26+beam)*foam*(1.0-smoothstep(0.02,0.22,d));
    water += beam*smoothstep(0.33,0.62,ripple+0.22*grain)*vec3(0.32,0.41,0.46);
    water += vec3(0.021,0.041,0.067)*(0.63+0.44*ripple);
    col = mix(col,water,field.y);
    // A thin layer of blue air remains deepest over the valley floor.
    col += vec3(0.003,0.006,0.012)*exp(-4.0*max(0.0,h-0.12));
    col *= 1.0-0.32*smoothstep(0.25,4.5,dot(uv,uv));
    col = linearToSrgb(tonemapAgX(col*1.26));
#endif
    fragColor = vec4(col+ditherTPDF(fragCoord,iFrame),1.0);
}
