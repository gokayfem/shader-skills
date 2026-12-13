// Backlit agate cross-section: iron-oxide rind, chalcedony growth bands and a faceted quartz pocket.
// @render time=2.5
// @variant DEBUG_MODE=3
#define DEBUG_MODE 0   // 0 final | 3 quartz, chalcedony and rind masks

const float BAND_COUNT = 27.0;
const float BACKLIGHT = 1.25;
const float DRIFT = 0.035;

// Long axis lies across the cut. Height units are in half the short diameter.
const float TILT = 0.742;
const float THICK = 0.315;
const float ANGLE = -0.31;
const float SCALE = 1.145;

float host(vec2 p) {
    vec2 a = p;
    a.y += 0.095*sin(p.x*2.9+0.7)-0.045*p.x;
    a.x *= 0.647+0.051*p.y;
    float d = length(a)+0.035*sin(3.7*p.x+1.5*p.y);
    return d + 0.084*gradientNoise(1.66*p+vec2(3.2,0.8))
             + 0.038*abs(gradientNoise(3.2*p+1.7));
}

// A second set of fronts grows off local protrusions. As they overtake
// the wall bands they meet in sharp cusps. A level deposit fills one end.
float zone(vec2 p, float wall, float cloud) {
    vec2 q = p+0.035*vec2(cloud,gradientNoise(4.0*p));
    float f = 0.82*wall+0.18*length((q+vec2(0.18,0.03))*vec2(0.75,1.0));
    float bud = max(1.08-length(q-vec2(0.96,0.63)),
                    1.16-length(q-vec2(1.29,0.09)));
    bud = max(bud,1.26-length(q-vec2(-0.96,-0.86)));
    bud = max(bud,1.06-length(q-vec2(-0.78,0.78)));
    bud = max(bud,1.19-length(q-vec2(0.55,-0.95)));
    f = max(f,bud);
    float pool = -1.21*p.y+0.045+0.056*p.x;
    return mix(max(f,pool),wall,smoothstep(0.61,1.01,wall));
}

// Laminae share one coordinate. Count controls fine periodic structure,
// while the large changes of mineral content have independent boundaries.
vec3 chalcedony(float f, float fw, float cloud, float silk, float ox, float lamp) {
    float phase = BAND_COUNT*(f+0.026*sin(21.0*f)+0.0058*sin(63.0*f+0.4));
    float width = fw*BAND_COUNT*max(0.15,1.0+0.546*cos(21.0*f)+0.3654*cos(63.0*f+0.4));
    float stripes = filteredStripes(phase, width+0.16);
    float sub = filteredStripes(phase*3.8,width*3.8+0.06);
    float lace = filteredStripes(phase+0.095,width+0.035)-filteredStripes(phase,width+0.035);
    float u = f+cloud*0.016;
    float rust = smoothstep(0.685,0.719,u)-smoothstep(0.757,0.769,u)
               + smoothstep(0.85,0.945,u);
    float milk = smoothstep(0.398,0.449,u)-smoothstep(0.46,0.499,u)
               + smoothstep(0.622,0.631,u)-smoothstep(0.635,0.66,u)
               + smoothstep(0.778,0.828,u)-smoothstep(0.834,0.846,u);
    float density = 0.53+0.21*sin(phase*1.28+0.6)+0.12*sin(phase*3.23)
                  + 0.17*stripes+0.08*sub+0.18*cloud+0.082*silk;
    vec3 clear = mix(vec3(0.012,0.044,0.061),vec3(0.023,0.202,0.222),
                     smoothstep(0.45,0.55,u)-smoothstep(0.553,0.69,u));
    clear = mix(clear,vec3(0.36,0.206,0.102),smoothstep(0.765,0.782,u));
    vec3 body = mix(clear,vec3(0.29,0.051,0.012),rust);
    // Absorption grows with the optical path. Scattering in white
    // chalcedony obscures the light and picks up a warm reflected key.
    float path = clamp(1.53-density+0.32*ox,0.35,1.9);
    vec3 transmission = pow(body,vec3(path));
    float scatter = clamp(milk*0.68 + 0.49*max(lace,0.0)
                  + 0.18*smoothstep(0.67,0.93,density)+0.085*sub,0.0,1.0);
    vec3 silica = mix(vec3(0.51,0.71,0.74),vec3(0.97,0.81,0.58),smoothstep(0.56,0.76,u));
    vec3 color = transmission*(0.29+BACKLIGHT*lamp)*(1.0+0.42*min(lace,0.0));
    color = mix(color,silica*(0.44+0.36*lamp),scatter*scatter);
    return mix(color,vec3(0.084,0.023,0.005),ox);
}

// Shoot a vertical ray through the union of tilted hexagonal points.
// Six cap planes and six steeper prism planes bound each tip. Keeping
// the two closest planes gives a narrow polished bevel at their meeting.
vec3 quartz(vec2 q, float px, vec3 L, float depth, float lamp) {
    vec2 grid = floor(q);
    float top = -8.0, lower = -9.0, seed = 0.0, seam = 0.0;
    vec3 N = vec3(0,0,1);
    vec2 local = vec2(0.0);
    float size = 0.0;
    for(int j=-1;j<=1;j++)
    for(int i=-1;i<=1;i++) {
        vec2 id = grid+vec2(float(i),float(j));
        vec2 jitter = hash22(id);
        float h = hash12(id);
        vec2 r = q-id-0.12-0.76*jitter;
        float radius = 0.31+0.32*hash12(id+17.0);
        float apex = 0.5*h+radius*0.93;
        vec2 tilt = (hash22(id+9.0)-0.5)*0.93+vec2(0.0,0.22);
        vec2 axis = rot2(6.283*h)[0];
        float roof = 10.0, second = 11.0;
        vec3 norm = vec3(0,0,1);
        for(int k=0;k<6;k++) {
            float m = dot(r,axis);
            float grade = 0.72+0.37*float(k%2)+0.46*jitter.x;
            float cap = apex-grade*m;
            float side = apex-radius*grade-5.0*(m-radius);
            float z = min(cap,side)-dot(tilt,r);
            if(z<roof) {
                second = roof;
                roof = z;
                norm = vec3(axis*(side<cap ? 5.0 : grade)+tilt,1.0);
            } else second = min(second,z);
            axis = mat2(0.5,0.8660254,-0.8660254,0.5)*axis;
        }
        if(roof>top) {
            lower = top;
            top = roof;
            N = normalize(norm);
            local = r;
            seed = h;
            seam = second-roof;
            size = radius;
        } else lower = max(lower,roof);
    }
    float ambient = 0.18+0.82*smoothstep(-0.35,0.53,top);
    float contact = 0.42+0.58*smoothstep(0.0,0.27,top-lower);
    float edge = 1.0-smoothstep(0.0,px+0.018,seam);
    vec3 ray = refract(vec3(0,0,-1),N,0.65);
    vec2 inside = (local+ray.xy*(top+0.42))/size;
    float veil = fbmLod(inside*2.5+seed*73.0,4,px*2.5/size);
    float split = abs(dot(inside,vec2(0.6,0.8))+0.34-0.7*seed+veil*0.22);
    float inclusion = (1.0-smoothstep(0.0,0.015+px/size,split))*smoothstep(0.32,0.77,seed);
    float facing = max(0.0,dot(N,L));
    float flash = max(0.0,dot(N,normalize(L+vec3(0.34,-0.12,0.77))));
    float bounce = max(0.0,dot(N,normalize(vec3(0.78,-0.42,0.68))));
    float basin = exp(-8.0*depth);
    vec3 body = mix(vec3(0.017,0.034,0.049),vec3(0.42,0.63,0.67),
                    clamp(seed*0.48+veil*0.55+inclusion*0.56+0.1,0.0,1.0));
    body *= (0.28+0.92*facing+0.72*bounce*bounce+0.41*edge);
    body *= (0.45+basin*1.35)*(0.44+lamp*0.55)*ambient*contact;
    vec3 spec = vec3(1.0,0.92,0.81)*(pow(flash,22.0)*0.63+pow(flash,128.0)*6.0)
              + vec3(0.42,0.73,0.91)*pow(bounce,41.0);
    return body+ambient*contact*(spec+vec3(0.17,0.21,0.25)*edge*facing);
}

// Follow the exposed side down to the table. The rough boundary recedes
// at the bottom. A short bisection resolves the first visible chip.
float crust(vec2 p, float z) {
    vec3 q = vec3(p,z);
    return host(p)+0.049*gradientNoise(6.0*q)+0.018*gradientNoise(22.0*q)
         + 0.006*gradientNoise(59.0*q)+0.079*smoothstep(0.48,1.0,z/THICK)-0.021*smoothstep(0.0,0.033,z)-1.075;
}

vec3 study(vec2 uv, float pixel, float t) {
    mat2 spin = rot2(ANGLE);
    vec2 p = spin*((uv-vec2(0.0,0.101))*SCALE*vec2(1.0,1.0/cos(TILT)));
    vec2 down = spin*vec2(0.0,tan(TILT));
    float px = pixel*SCALE;
    float wall = host(p);
    float cloud = fbmLod(6.5*p+0.71,6,6.5*px);
    float grit = fbmLod(37.0*p,4,37.0*px);
    float fine = gradientNoise(p*133.0);
    float d = crust(p,0.0);
    float w = max(0.51*fwidth(d),0.53*px);
    float outline = 1.0-smoothstep(-w,w,d);
    float dc = wall+0.046*cloud+0.023*grit-0.997;
    float rind = smoothstep(-w,w,dc);
    float f = zone(p,wall,cloud)+0.018*cloud+0.003*grit;
    float fw = max(0.74*fwidth(f),px*0.36);
    float pocket = f+0.034*cloud+0.025*grit+0.013*fine-0.432;
    float cw = max(px,0.56*fwidth(pocket));
    float core = 1.0-smoothstep(-cw,cw,pocket);
    vec2 radial = p/max(length(p),0.15);
    float silk = gradientNoise(136.0*radial+6.0*p+cloud);
    float ox = smoothstep(0.18,0.47,cloud+0.49*grit+0.19*fine)
             * smoothstep(0.55,0.96,f);
    vec2 source = vec2(-0.68+1.04*sin(t),0.51*cos(1.37*t));
    vec3 L = normalize(vec3(-1.15+1.58*sin(t),0.72+0.23*cos(1.37*t),0.23));
    float lamp = 0.072+2.96*exp(-1.33*length((p-source)*vec2(1.08,1.56)));
    vec3 stone = chalcedony(f,fw,cloud,silk,ox,lamp);
    // Narrow band of sugary quartz at the transition to free growth.
    float frost = exp(-24.0*abs(pocket));
    stone = mix(stone,vec3(0.59,0.73,0.76)*(0.46+0.49*lamp),frost*(0.89+0.11*fine));
    float strip = p.x+0.39*p.y+1.02-1.08*sin(t)+0.012*cloud+0.002*grit;
    float card = smoothstep(-0.024,0.022,strip)*exp(-5.7*abs(strip))
               + 0.34*exp(-67.0*abs(strip+0.038));
    stone += vec3(0.17,0.21,0.23)*card*(0.78+0.16*grit);
    if(core>0.0) {
        float depth = max(-pocket,0.0);
        vec2 q = p*9.8;
        vec3 cell = voronoiBorder(q*2.37,0.95);
        vec3 crystal = quartz(q,px*9.8,L,depth,lamp);
        float small = smoothstep(-0.118,-0.04,pocket+0.114*cloud+0.065*grit);
        if(small>0.0)
            crystal = mix(crystal,quartz(q*2.37,px*23.23,L,depth,lamp),small);
        crystal += frost*(0.08+cell.x)*vec3(0.9,0.95,1.0);
        // The near lip occludes the lower crystals.
        float lip = smoothstep(-0.06,0.24,-p.y-0.18*p.x);
        crystal *= 1.0-0.75*lip*exp(-10.0*depth);
        stone = mix(stone,crystal,core);
    }

    vec2 base = p+THICK*down;
    float foot = host(base)-0.99;
    float shadowDist = host(base+vec2(-0.32,0.32))-1.048;
    vec2 grain = rot2(0.64)*base;
    float bed = fbmLod(grain*vec2(4.0,12.0),5,px*10.0);
    float pores = fbmLod(grain*vec2(37.0,78.0),3,px*63.0);
    float sheen = exp(-0.68*length(base-vec2(-1.3,0.65)));
    vec3 table = mix(vec3(0.025,0.029,0.032),vec3(0.121,0.144,0.156),sheen);
    table *= (0.87+0.32*bed+0.16*pores)*(0.19+0.81*smoothstep(-0.26,0.28,shadowDist));
    table *= 0.16+0.84*smoothstep(-0.04,0.135,foot);
    // Warm bounce under the lit edge of the slice.
    table += vec3(0.028,0.012,0.004)*lamp*exp(-8.0*abs(foot-0.08))
           * smoothstep(0.0,0.11,foot)*(0.78+0.24*bed);

    vec2 slope = vec2(dFdx(d),dFdy(d))/px;
    if(rind>0.0 || outline<1.0) {
        float z = 0.0;
        if(d>0.0 && wall<1.25+THICK*tan(TILT)) {
            float stepZ = THICK/36.0;
            z = THICK+stepZ;
            for(int i=1;i<=36;i++) {
                float h = float(i)*stepZ;
                if(crust(p+down*h,h)<0.0) {
                    z = h;
                    for(int j=0;j<4;j++) {
                        stepZ *= 0.5;
                        if(crust(p+down*(z-stepZ),z-stepZ)<0.0) z -= stepZ;
                    }
                    break;
                }
            }
        } else if(d>0.0) z = THICK*2.0;
        if(z<=THICK) {
            vec2 r = p+down*z;
            vec2 e = vec2(max(px,0.003),0.0);
            float c = crust(r,z);
            vec3 normal = normalize(vec3(crust(r+e,z)-c,crust(r+e.yx,z)-c,
                                         c-crust(r,z+e.x))+vec3(0,0,0.000001));
            vec3 g = vec3(r,z);
            float vein = fbmVolumeLod(g*16.0,5,px*16.0);
            float pits = fbmVolumeLod(g*82.0,3,82.0*px);
            float mineral = smoothstep(-0.41,0.54,vein+0.48*pits+0.21*cloud);
            vec3 rock = mix(vec3(0.028,0.013,0.008),vec3(0.39,0.21,0.118),mineral*mineral);
            vec3 key = normalize(vec3(-0.75,0.59,0.76));
            float sideLight = max(0.0,dot(normal,key));
            float fill = max(0.0,dot(normal,vec3(0.82,-0.54,0.12)));
            vec3 flank = rock*(0.18+3.0*sideLight+0.53*fill)*(1.0-0.55*z/THICK);
            float bevel = smoothstep(-0.028,0.0,d);
            vec3 N = normalize(vec3(slope*(0.16+bevel),1.0-0.78*bevel));
            vec3 cut = rock*(0.92+1.25*max(dot(N,key),0.0));
            cut += vec3(1.0,0.83,0.58)*pow(max(0.0,dot(N,normalize(key+vec3(0,0,1)))),26.0)*bevel;
            // Grazing reflection on the rolled edge of the lap.
            vec3 rimLight = normalize(vec3(-0.32,-0.71,0.64));
            cut += vec3(1.19,1.07,0.92)*pow(max(dot(N,rimLight),0.0),14.0)*bevel;
            cut += vec3(0.106,0.127,0.139)*(1.0-bevel)*(card+0.21);
            stone = mix(stone,cut,rind);
            table = flank;
        }
    }
    vec3 color = mix(table,stone,outline);
#if DEBUG_MODE == 3
    color = outline*vec3(core,(1.0-core)*(1.0-rind),rind);
#endif
    return tonemapNeutral(color);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    float px = 2.0/iResolution.y*max(1.0,1.75*iResolution.y/iResolution.x);
    vec2 uv = (fragCoord-0.5*iResolution.xy)*px;
    vec3 color = vec3(0.0);
    for(int i=0;i<4;i++) {
        vec2 jitter = vec2(float(i%2),float(i/2))*0.5-0.25;
        color += 0.25*study(uv+jitter*px,px*0.67,iTime*DRIFT*6.0);
    }
    fragColor = vec4(linearToSrgb(color)+ditherTPDF(fragCoord,iFrame),1.0);
}
