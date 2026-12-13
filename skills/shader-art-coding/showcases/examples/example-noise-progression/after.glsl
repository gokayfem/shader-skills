// Ten noise studies, matching the learning progression in references/noise-use-cases.md.
// Top row, left to right: Perlin-style gradient, Voronoi borders, simplex, fBm, domain warp.
// Bottom row: smooth value, Worley F1/F2, ridged, billow, hybrid terrain height.
// Base noise and layered noise deliberately look different: a single octave is not a cloud texture.
// @render time=2.0
#define DEBUG_MODE 0 // 0 material + grayscale section | 3 tile IDs | 5 unclipped scalar false color
const float SCALE = 5.0;
const int OCTAVES = 5;

// DRIFT controls the traverse of the measurement section and cloud advection.
const float DRIFT = 0.21;
const float RELIEF = 1.0; // zero for the unshelled grayscale field

const float R = 83.0;

float noiseStudy(int id, vec2 p, float px) {
    if (id == 0) return 0.5 + 0.7 * gradientNoise(p);
    if (id == 1) return 1.0 - smoothstep(0.0, 0.13 + px, voronoiBorder(p, 0.85).x);
    if (id == 2) return 0.5 + 0.5 * simplexNoise(p);
    if (id == 3) return 0.5 + 0.5 * fbm(p, OCTAVES);
    if (id == 4) {
        vec2 q, r;
        float f = warpedFbm(p * 0.6, 1.5, 3, q, r);
        return 0.5 + 0.5 * sin(p.x * 2.0 + 6.0 * f);
    }
    if (id == 5) return valueNoise(p);
    if (id == 6) {
        vec4 cell = voronoi(p, 0.85);
        return saturate(1.8 * (cell.y - cell.x));
    }
    if (id == 7) return ridgedFbm(p, OCTAVES);
    if (id == 8) return billowFbm(p, OCTAVES);
    return hybridTerrainHeight(p, OCTAVES);
}

// Four by seven edge lettering, packed one nibble per scanline.
const int alphabet[27] = int[27](
    0,0x699F999,0xE99E99E,0x7988887,0xE99999E,0xF88E88F,0xF88E888,
    0x788B997,0x999F999,0xE44444E,0x1111196,0x99ACA99,0x888888F,0x6FF9999,
    0x9DDBB99,0x6999996,0xE99E888,0x69999B7,0xE99EA99,0x788611E,0xF444444,
    0x9999996,0x9999966,0x99999F6,0x9966699,0x9996444,0xF11248F);
const int digits[10] = int[10](0x6999996,0x4C4444E,0x691248F,0xE11611E,0x99F1111,
    0xF88E11E,0x688E996,0xF112244,0x6996996,0x6997116);
const int labels[80] = int[80](
    7,18,1,4,9,5,14,20 /* GRADIENT */,
    22,15,18,15,14,15,9,0 /* VORONOI */,
    19,9,13,16,12,5,24,0 /* SIMPLEX */,
    6,2,13,0,0,0,0,0 /* FBM */,
    23,1,18,16,0,0,0,0 /* WARP */,
    22,1,12,21,5,0,0,0 /* VALUE */,
    23,15,18,12,5,25,0,0 /* WORLEY */,
    18,9,4,7,5,4,0,0 /* RIDGED */,
    2,9,12,12,15,23,0,0 /* BILLOW */,
    8,25,2,18,9,4,0,0 /* HYBRID */);

float lettering(vec2 uv, int id, float pixel) {
    vec2 p = uv / 1.55;
    int k = int(floor(p.x/6.0));
    int letter = k < 3 ? 0 : labels[8*id+clamp(k-3,0,7)];
    int glyph = alphabet[letter];
    if (k == 0) glyph = digits[(id+1)/10];
    if (k == 1) glyph = digits[(id+1)%10];
    if (k < 0 || k == 2 || k > 10) return 0.0;
    // Integrate the illuminated area of nearby dots for small previews.
    p.x -= float(k)*6.0;
    float w = max(0.55,pixel/1.55);
    float ink = 0.0;
    for (int j=-1;j<=1;j++) for (int i=-1;i<=1;i++) {
        ivec2 b = ivec2(floor(p))+ivec2(i,j);
        if (b.x<0 || b.x>=5 || b.y<0 || b.y>=7) continue;
        int bit = (glyph >> (4*b.y+max(0,3-b.x))) & 1;
        if (b.x == 4) bit = 0;
        // M and W need a fifth column for the centre stroke.
        if (letter == 13 || letter == 23) {
            int row = letter == 13 ? 6-b.y : b.y;
            int mask = row == 0 ? 10 : (row < 4 ? 21 : 17);
            if (letter == 13) mask = row == 1 ? 27 : (row == 2 ? 21 : 17);
            bit = (mask >> b.x) & 1;
        }
        vec2 a = p-vec2(b);
        vec2 area = max(vec2(0.0),min(a+0.5*w,1.0)-max(a-0.5*w,0.0));
        ink += float(bit)*area.x*area.y;
    }
    return ink/(w*w);
}

float aa(float d,float px) { return 1.0-smoothstep(-0.58*px,0.58*px,d); }

float bell(float x) { return exp(-x*x); }
float shape(vec2 p) {

    return sdBox(p,vec2(R-12.0))-12.0;
}

// Reflected soft boxes in a dark studio. The long warm key moves on a boom.
vec3 studio(vec3 r,float blur,float boom) {
    float x = r.x+0.34*r.y+0.46-boom;
    float y = r.y-0.46;
    float broad = bell(x/(0.17+blur))*bell(y/0.84);
    float strip = bell((x+0.34)/(0.045+blur))*bell(y/0.77);
    float rim = bell((r.x+0.34*r.y-0.76)/(0.12+blur))*bell((r.y+0.15)/0.66);
    return vec3(0.042,0.049,0.062)+vec3(1.0,0.89,0.71)*(2.2*broad+2.8*strip)
         + vec3(0.55,0.78,1.0)*1.75*rim+0.26*bell((r.y+0.86)/0.14);
}

vec2 domain(int id,vec2 q) {
    vec2 p = (0.5+q/(2.0*R))*SCALE+vec2(1.23,4.56);
    if (id==8) p -= DRIFT*(iTime-2.0)*vec2(0.58,0.19);
    return p;
}

// Four corners of the footprint provide a low-pass gradient. Use the same
// scalar as the plot. No secondary texture decides the large-scale structure.
vec3 specimen(int id,vec2 q,float d,float px,float boom) {
    vec2 p = domain(id,q);
    float w = px*SCALE/(2.0*R);
    float f = noiseStudy(id,p,w);
#if DEBUG_MODE == 3
    return cosinePalette(float(id)/10.0,vec3(0.5),vec3(0.4),vec3(1.0),vec3(0.0,0.3,0.6));
#elif DEBUG_MODE == 5
    return vec3(max(f,0.0),max(-f,0.0),max(f-1.0,0.0));
#else
    if (RELIEF<=0.0) return vec3(saturate(f));
    float h = max(0.021,0.51*w);
    vec2 v = vec2(h,-h);
    float a = noiseStudy(id,p+v.xx,w), b = noiseStudy(id,p+v.yx,w);
    float c = noiseStudy(id,p+v.xy,w), e = noiseStudy(id,p+v.yy,w);
    vec2 slope = vec2(a+c-b-e,a+b-c-e)/(4.0*h);
    f = mix(f,(a+b+c+e)*0.25,0.44);
    float fine = fbm(p*7.1,3);
    float grain = valueNoise(p*27.0);
    vec2 pores = vec2(gradientNoise(p*14.0),gradientNoise(p*18.0+9.2));
    vec3 base = vec3(0.0), metal = vec3(0.0);
    float gloss = 0.06, rough = 0.08, depth = 0.3, ao = 1.0;
    float brush = valueNoise(vec2(q.x*0.042,q.y*1.3+q.x*0.15));
    if (id==0) { // Hammered brass, with a fine directional polish
        metal = vec3(0.95,0.49,0.135)*(0.74+0.22*brush);
        depth = 0.75;
        slope.y += 0.052*(brush-0.5);
        rough = 0.073;
    } else if (id==1) { // Fired celadon with raised gold repairs
        float gold = smoothstep(0.60,0.86,f+0.23*fine);
        base = mix(vec3(0.015,0.085,0.088),vec3(0.18,0.53,0.41),
                   smoothstep(-0.36,0.41,fbm(p*1.6,4)+0.28*fine))*(1.0-gold);
        metal = vec3(1.0,0.54,0.13)*gold;
        depth = 0.066;
        gloss = 0.13;
        ao = 1.0-0.7*bell((f-0.46)*6.0);
    } else if (id==2) { // Heat oxide on peened titanium
        metal = 0.32+0.25*cos(vec3(1.1,2.1,3.4)+f*6.2+fine*0.31);
        depth = 0.24;
        rough = 0.10;
        metal *= 0.78+0.32*grain;
    } else if (id==3) { // Verdigris preferentially collects in copper pits
        float patina = 1.0-smoothstep(0.42,0.52,f+fine*0.12);
        base = mix(vec3(0.014,0.089,0.093),vec3(0.16,0.62,0.44),grain)*patina;
        metal = vec3(0.94,0.34,0.15)*(1.0-patina);
        rough = 0.072+0.23*patina;
        depth = 0.125;
        slope += pores*patina*0.8;
        metal *= 0.64+0.45*brush;
        ao = 0.48+0.52*smoothstep(0.24,0.58,f);
    } else if (id==4) { // Honed marble with graphite and ochre seams
        float vein = smoothstep(0.68,0.96,f+0.13*fine);
        base = mix(vec3(0.88,0.81,0.70)*(1.0-0.56*f+0.18*fine),
                   vec3(0.033,0.043,0.051),vein);
        base += vec3(0.34,0.146,0.022)*bell((f-0.74)*23.0);
        depth = 0.003;
        slope += vec2(20.0*gradientNoise(p*0.45),18.0*gradientNoise(p*0.3+3.2));
        gloss = 0.085;
    } else if (id==5) { // Routing through laminated birch exposes glue lines
        float ply = f*10.0+fine*0.09;
        float seam = abs(fract(ply)-0.5);
        float fibre = valueNoise(p*vec2(1.8,29.0));
        base = mix(vec3(0.24,0.061,0.014),vec3(0.94,0.56,0.24),
                   0.55+0.25*sin(3.14159*ply)+0.35*(fibre-0.5));
        base *= 1.0-0.72*bell(seam/(0.06+length(slope)*w*3.6));
        depth = 0.68;
        gloss = 0.023;
    } else if (id==6) { // Embossed oxblood hide, compressed between scales
        float top = smoothstep(0.0,0.41,f);
        base = mix(vec3(0.018,0.004,0.002),vec3(0.38,0.078,0.026),top);
        base *= 0.6+0.64*grain+0.38*fine;
        slope += pores*0.78;
        depth = 0.27*(1.0-0.78*top);
        float pore = voronoi(p*12.5,0.81).x;
        base *= 0.71+0.42*smoothstep(0.03,0.32,pore);
        gloss = 0.09*top;
        ao = 0.25+0.75*top;
    } else if (id==7) { // Wind-scoured rock and retained snow
        float snow = smoothstep(0.53,0.68,f+fine*0.22-0.06*length(slope));
        base = mix(vec3(0.16,0.123,0.093)*(0.6+grain),vec3(0.89,0.95,1.0),snow);
        depth = 0.92;
        // Horizon occlusion toward the light, over three different baselines.
        vec2 sun = normalize(vec2(-1.1+boom,0.84));
        float horizon = 0.0;
        for (int j=1;j<=3;j++) {
            float dist = 0.067*float(j*j);
            horizon = max(horizon,(ridgedFbm(p+sun*dist,OCTAVES)-f)/dist);
        }
        ao = (0.28+0.72*f)*(1.0-0.55*smoothstep(0.32,1.55,horizon));
        gloss = 0.018;
    } else if (id==8) { // Sunlit cumulus over the sea
        // Optical thickness through an uneven cloud deck. Integrate from sea
        // to cloud top, attenuating the direct beam with up-sun samples.
        vec2 sun = normalize(vec2(-1.1+boom,0.84));
        float nearTop = billowFbm(p+sun*0.096,OCTAVES);
        float farTop = billowFbm(p+sun*0.26,OCTAVES);
        float cloudShadow = billowFbm(p+sun*0.45,OCTAVES);
        base = vec3(0.016,0.104,0.194)*(1.0-0.76*smoothstep(0.08,0.37,cloudShadow));
        for (int j=0;j<10;j++) {
            float z = float(j)*0.076;
            float density = smoothstep(z+0.06,z+0.27,f+0.044*fine);
            float extinction = max(nearTop-z-0.07,0.0)+max(farTop-z-0.17,0.0);
            vec3 scatter = vec3(0.29,0.39,0.54)+vec3(1.0,0.94,0.82)*exp(-6.0*extinction);
            base = mix(base,scatter,0.52*density);
        }
        depth = 0.13*smoothstep(0.10,0.47,f);
        gloss = 0.0;
    } else { // Flood the hybrid relief, with shallow sand and a forest canopy
        float z = f-0.519-0.010*sin(iTime*1.14);
        base = mix(vec3(0.006,0.048,0.105),vec3(0.034,0.56,0.56),smoothstep(-0.12,0.0,z));
        base = mix(base,vec3(0.94,0.78,0.48),smoothstep(-0.016,0.001,z));
        float land = smoothstep(0.002,0.035,z+fine*0.023);
        base = mix(base,vec3(0.095,0.25,0.066)*(0.39+grain+fine),land);
        float wave = sin(84.0*z-2.2*iTime+fine);
        base += vec3(0.24,0.29,0.26)*bell((z+0.027)*44.0)*smoothstep(0.1,1.0,wave);
        depth = 0.76*land;
        gloss = 0.044*(1.0-land);
    }
    vec2 edge = vec2(shape(q+vec2(0.5,0))-shape(q-vec2(0.5,0)),
                     shape(q+vec2(0,0.5))-shape(q-vec2(0,0.5)));
    float bevel = smoothstep(-4.4,0.3,d);
    // A fine lapped shoulder catches the rim light before the edge rolls away.
    float lip = bell((d+2.9)/0.64);
    metal += lip*vec3(0.32,0.30,0.25);
    base *= 1.0-0.35*bevel;
    vec3 n = normalize(vec3(mix(-slope*depth*RELIEF+pores*0.022,edge*1.6,bevel),1));
    vec3 l = normalize(vec3(-1.1+boom,0.84,0.49));
    vec3 env = studio(reflect(vec3(0,0,-1),n),rough,boom);
    vec3 diffuse = vec3(0.088,0.134,0.204)+vec3(1.16,1.05,0.86)*max(dot(l,n),0.0);
    vec3 radiance = (base*diffuse+(metal+gloss+0.32*bevel)*env)*ao;
    return linearToSrgb(radiance/(0.70+0.82*radiance));
#endif
}

// The plotted ordinate is literally noiseStudy at the position of the two
// index tabs. Closest point on each line segment keeps steep edges connected.
float sectionValue(int id,vec2 q,float px) {
    vec2 p = domain(id,q);
    float footprint = px*SCALE/(2.0*R);
    float f = noiseStudy(id,p,footprint);
    // The doubly warped trace has fine cusps. Integrate a narrow band
    // across the moving section so a subpixel fold cannot flash on its own.
    if (id==4) {
        vec2 dy = vec2(0.0,0.53*footprint);
        f = 0.5*f+0.25*(noiseStudy(id,p+dy,footprint)+noiseStudy(id,p-dy,footprint));
    }
    return 31.0*f;
}

float profile(int id,vec2 q,float y,float px) {
    float dx = max(0.85,px);
    float x = (floor(q.x/dx)-1.0)*dx;
    vec2 a = vec2(x,sectionValue(id,vec2(x,y),px));
    float nearLine = 100.0;
    for (int j=0;j<3;j++) {
        x += dx;
        vec2 b = vec2(x,sectionValue(id,vec2(x,y),px));
        vec2 ab = b-a;
        nearLine = min(nearLine,length(q-a-ab*saturate(dot(q-a,ab)/dot(ab,ab))));
        a = b;
    }
    return aa(nearLine-0.72,px);
}

void mainImage(out vec4 fragColor,in vec2 fragCoord) {
    vec2 sheet = fragCoord/iResolution.xy*vec2(960,540);
    float px = max(960.0/iResolution.x,540.0/iResolution.y);
    vec2 pitch = vec2(192,270);
    ivec2 tile = ivec2(floor(sheet/pitch));
    int id = tile.x+(1-tile.y)*5;
    vec2 q = mod(sheet,pitch)-0.5*pitch-vec2(0,39);
    float boom = 0.32*sin(0.93*iTime-1.55);
    float y = R*0.55*sin((iTime-2.0)*DRIFT*1.64);
    float d = shape(q);
    float shadow = shape(q-vec2(4.6-4.0*boom,-8.0));
    float m = valueNoise(sheet*vec2(0.05,0.65));
    vec3 col = vec3(0.102,0.129,0.148)*(0.85+0.14*m+0.24*fbm(sheet*0.017,4));
    col *= 0.16+0.84*smoothstep(-5.0,10.0,shadow);
    float side = shape(q+vec2(0,5.0));
    // Brushed mounting shoe, a dark gasket, then the thin chamfer below it.
    float end = smoothstep(65.0,83.0,abs(q.x));
    vec3 shoe = vec3(0.42,0.35,0.25)*(0.40+0.11*m+0.38*end);
    shoe *= (0.42+0.58*smoothstep(0.45,2.6,d))*(0.55+0.45*bell((side+1.3)/0.65));
    col = mix(col,shoe,aa(side,px));
    if (d<px) col = mix(col,specimen(id,q,d,px,boom),aa(d,px));
    vec3 ink = vec3(0.99,0.70,0.34);
    float tab = abs(q.x)-R-2.0;
    float arrow = max(1.55*abs(q.y-y)-tab,tab-5.6);
    col = mix(col,ink,aa(arrow,px));
    float type = lettering(q+vec2(81,112),id,px);
    vec2 tick = q-vec2(50,-106);
    float ticks = aa(sdBox(vec2(mod(tick.x+3.5,7.0)-3.5,tick.y),vec2(1.3,3.5)),px);
    ticks *= step(-3.5,tick.x)*step(tick.x,7.0*float(tile.x)+3.5);
    col = mix(col,vec3(0.96,0.92,0.82),max(type,ticks));
    vec2 g = q+vec2(0,155);
    if (abs(g.x)<R && abs(g.y-15.5)<19.0) {
        float period = 2.0*R/max(SCALE,0.01);
        float grid = min(abs(mod(g.x+R+0.5*period,period)-0.5*period),abs(mod(g.y+7.75,15.5)-7.75));
        col += 0.11*aa(grid-0.42,px);
        col = mix(col,ink,profile(id,g,y,px));
    }
#if DEBUG_MODE == 0
    if (RELIEF>0.0) {
        // Lens falloff across the entire tray, with fill from camera right.
        vec2 lens = (sheet-vec2(460,292))/vec2(608,440);
        col *= 1.07-0.19*dot(lens,lens);
    }
#endif
    fragColor = vec4(col+ditherTPDF(fragCoord,iFrame),1);
}
