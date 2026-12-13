// Null-ray orbits around a Schwarzschild black hole. Lengths in Schwarzschild radii.
// @render time=4.0
// @variant DEBUG_MODE=3
#define DISK_PASS 0 // 0 single pass, 1 bake camera transfer, 2 shade the retained transfer texture
#define DEBUG_MODE 0 // 3 direct disk (copper), higher-order disk (blue), capture (black)
const float INCLINATION = 0.124;  // camera elevation above disk in radians
const float CAMERA_RADIUS = 52.0;
const float ANGLE_STEP = 0.048;
const float EXPOSURE = 1.3;

const float ROLL = -0.25;
const float FOCAL = 6.32;
const float ORBIT_RATE = 0.38; // radians per second at r=3
const float EDDY_LIFE = 4.0;   // seconds between successive gas patterns
const float HALATION = 1.0;

vec2 film(vec2 coord) {
    return rot2(ROLL) * ((2.0 * coord - iResolution.xy) / iResolution.y);
}

// A finite lifetime bounds the spiral pitch even after long playback.
float stream(float x, float a, float seed, float footprint) {
    vec2 u = vec2(cos(a),sin(a));
    vec3 q = vec3(u*4.5, x*4.0 + seed);
    float plume = fbm(q,4,2.01,0.52);
    float fold = x + 0.148*plume + 0.025*u.y;
    float eddy = fbm(vec3(5.0*u,fold*16.0+seed),4,2.04,0.55);
    float filament = fbm(vec2(52.0*fold+1.7*eddy, dot(u,vec2(14.0,9.0))+seed),3);
    float fine = 1.0-smoothstep(0.002,0.025,footprint);
    return 1.6*plume + eddy + fine*(0.64*filament + 0.52*exp(-10.0*abs(eddy)));
}

vec3 diskLight(vec3 p, float shift, float width) {
    float r = length(p);
    float x = log(r/3.0);
    float az = atan(p.z,p.x);
    float omega = ORBIT_RATE * exp(-1.5*x);
    float clock = iTime/EDDY_LIFE;
    float age = fract(clock);
    float a = stream(x,az-omega*EDDY_LIFE*age+0.6*x,mod(floor(clock),127.0)*5.0,width);
    float b = stream(x,az-omega*EDDY_LIFE*(age-1.0)+0.6*x,mod(floor(clock)+1.0,127.0)*5.0,width);
    float blend = smoothstep(0.0,1.0,age);
    float flow = mix(a,b,blend)*inversesqrt(blend*blend+(1.0-blend)*(1.0-blend));
    // Two traveling spiral fronts are patterns, with a distinct angular speed.
    float phase = az+4.2*x-0.131*iTime+0.66*flow;
    float shock = exp(7.0*(cos(2.0*phase)-1.0));
    float heat = exp(2.48*flow)*(0.41+2.35*shock);
    heat = mix(heat,1.1,smoothstep(0.035,0.15,width));
    float outer = (1.0-smoothstep(0.92,1.46,x+0.12*flow))*(1.0-smoothstep(1.24,1.46,x));
    float flux = smoothstep(0.0,0.1,x)*exp(-2.95*x)*heat*outer;
    // Fainter diffuse emission from cooler gas between the hot fronts.
    flux += 0.024*outer*smoothstep(0.22,0.85,x)*sqrt(heat);
    float temperature = 5700.0*exp(-1.14*x)*shift*pow(heat,0.15);
    vec3 tint = blackbody(max(1000.0,temperature));
    return tint * flux * pow(shift,4.0)*5.2;
}

// Scatter point sources in three-dimensional cells on the celestial sphere.
// A 3D domain avoids polar pinching and the longitude discontinuity.
vec3 stars(vec3 dir, float scale, float footprint) {
    vec3 q = dir*scale;
    vec3 id = floor(q);
    vec3 h = hash33(id);
    vec3 delta = fract(q)-mix(vec3(0.2),vec3(0.8),h);
    float d = dot(delta,delta);
    float pop = hash32(id.xy+vec2(id.z*91.0,id.z*31.0)).x;
    float w = clamp(footprint*scale,0.038,0.19);
    float core = exp(-d/(w*w))*0.006/(w*w);
    float glow = exp(-d*36.0)*0.024;
    return mix(vec3(0.48,0.7,1.0),vec3(1.0,0.61,0.29),h.z)
         * (core+glow) * pow(pop,12.0);
}

vec3 distantStars(vec3 dir, float footprint) {
    vec3 axis = normalize(vec3(0.69,1.0,0.224));
    float lat = dot(axis,dir);
    float cloud = fbm(dir*10.8,6,2.02,0.58);
    float smoke = fbm(dir*48.0+cloud*3.5,5,2.02,0.54);
    float band = lat + 0.16*cloud + 0.021*smoke;
    float dust = exp(-37.0*abs(band)+3.5*smoke+cloud);
    float glow = exp(-6.5*abs(lat)+3.4*cloud+2.3*smoke);
    vec3 sky = vec3(0.0014,0.0023,0.0042)
             + mix(vec3(0.017,0.036,0.064),vec3(0.068,0.055,0.042),
                   smoothstep(0.0,0.85,dir.x))*glow;
    // Suppress under-resolved point sources on the optical axis where
    // angular magnification would stretch the finite kernel into a full arc.
    vec3 pole = vec3(0.0,sin(INCLINATION),cos(INCLINATION));
    float resolved = smoothstep(0.003,0.047,length(cross(dir,pole)));
    sky += resolved*(stars(dir,122.0,footprint)*3.0+stars(dir,321.0,footprint)*1.5)*(0.5+glow);
    return 0.54*sky*exp(-vec3(1.3,1.6,2.0)*dust);
}

vec4 diskTransfer(vec2 fragCoord, bool skipHit) {
    vec2 uv = film(fragCoord);
    vec3 radial = vec3(0.0, sin(INCLINATION), cos(INCLINATION));
    vec3 ro = CAMERA_RADIUS * radial;
    vec3 rd = cameraRay(cameraMatrix(ro, vec3(0), 0.0), uv, FOCAL);
    vec3 side = rd - dot(rd, radial) * radial;
    float sine = length(side);
    side /= max(sine, 1e-8);
    float u0 = 1.0 / CAMERA_RADIUS;
    vec2 orbit = vec2(u0, -dot(rd, radial) * u0 * sqrt(1.0 - u0) / max(sine, 1e-8));
    // Intersections with the disk plane repeat every pi radians in the ray plane.
    // An exactly equatorial observer starts outside the disk. Skip phi=0.
    float crossing = radial.y == 0.0 ? PI : atan(-radial.y, side.y);
    if (crossing < 0.0) crossing += PI;
    for (int i = 0; i < 220; ++i) {
        float phi = float(i) * ANGLE_STEP;
        vec2 next = nullOrbitStep(orbit, ANGLE_STEP);
        if (phi + ANGLE_STEP >= crossing) {
            vec2 atDisk = nullOrbitStep(orbit, clamp(crossing - phi, 0.0, ANGLE_STEP));
            bool emits = atDisk.x > 1.0 / 13.0 && atDisk.x < 1.0 / 3.0;
            if (emits && skipHit) {
                skipHit = false;
            } else if (emits) {
                vec3 er = cos(crossing) * radial + sin(crossing) * side;
                vec3 ep = -sin(crossing) * radial + cos(crossing) * side;
                vec3 view = normalize(atDisk.y * er - atDisk.x * sqrt(1.0 - atDisk.x) * ep);
                vec3 p = er / atDisk.x;
                float r = length(p);
                float speed = inversesqrt(2.0 * (r - 1.0));
                vec3 tangent = vec3(-p.z, 0.0, p.x) / r;
                // Frequency measured by a static observer at the finite camera radius.
                float shift = sqrt((1.0 - 1.0 / r) * (1.0 - speed * speed) / (1.0-u0))
                            / (1.0 - speed * dot(tangent, view));
                return vec4(p.xz,shift,crossing < PI ? 2.0 : 3.0);
            }
            crossing += PI;
        }
        if (next.x >= 1.0 || sine < 1e-7) break;
        if (next.x <= 0.0) {
            float escape = phi + ANGLE_STEP * orbit.x / (orbit.x - next.x);
            return vec4(cos(escape) * radial + sin(escape) * side, 1.0);
        }
        orbit = next;
    }
    return vec4(0.0);
}

vec3 radiance(vec4 transfer, vec2 fragCoord, float width, float footprint) {
    vec3 col = vec3(0.0);
    if (transfer.w > 1.5) {
        col = diskLight(vec3(transfer.x,0.0,transfer.y),transfer.z,width);
#if DEBUG_MODE != 3
        // The outer atmosphere becomes transparent. Trace the same geodesic
        // past the first crossing to find the image behind this layer.
        float radius = length(transfer.xy);
        if (radius > 8.0) {
            vec4 back = diskTransfer(fragCoord,true);
            float trans = smoothstep(8.0,12.95,radius);
            if (back.w == 1.0) col += trans*distantStars(back.xyz,1.0/(FOCAL*iResolution.y));
            if (back.w > 1.5) col += trans*diskLight(vec3(back.x,0.0,back.y),back.z,0.03);
        }
#endif
#if DEBUG_MODE == 3
        col = transfer.w < 2.5 ? vec3(0.8,0.28,0.08) : vec3(0.1,0.55,1.0);
#endif
    } else if (transfer.w > 0.5) {
        col = distantStars(transfer.xyz,footprint);
    }
    return col;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
#if DISK_PASS == 2
    vec4 transfer = texelFetch(iChannel0, ivec2(fragCoord), 0);
#else
    vec4 transfer = diskTransfer(fragCoord,false);
#endif
#if DISK_PASS == 1
    fragColor = transfer;
    return;
#endif
    // Evaluate derivatives before branching, including on the cached path.
    float width = fwidth(log(max(length(transfer.xy),1.0)));
    // A change of object ID is not a measure of turbulence bandwidth.
    if (fwidth(transfer.w) > 0.0) width = 0.022;
    float footprint = 0.5*max(length(dFdx(transfer.xyz)),length(dFdy(transfer.xyz)));
    vec3 col = radiance(transfer,fragCoord,width,footprint);
#if DEBUG_MODE != 3
    // Approximate wide-angle optical scatter, in impact-parameter units.
    vec2 uv = film(fragCoord);
    vec2 impact = CAMERA_RADIUS * uv * inversesqrt((1.0 - 1.0/CAMERA_RADIUS)*(FOCAL*FOCAL+dot(uv,uv)));
    float rho = length(impact);
    float arc = abs(rho - 2.598076);
    // Higher-order images compress radially near the critical orbit.
    // Integrate across that narrow direction without blurring the whole disk.
    float pixel = 2.0*CAMERA_RADIUS/(FOCAL*iResolution.y);
    if (arc < 0.082+pixel) {
        vec2 axis = rot2(-ROLL)*impact/max(rho,1e-6);
        for (int k=1; k<=4; ++k) {
            vec2 delta = axis * (float(k)*0.129);
            vec4 t1 = diskTransfer(fragCoord+delta,false);
            vec4 t2 = diskTransfer(fragCoord-delta,false);
            col += radiance(t1,fragCoord+delta,width,footprint);
            col += radiance(t2,fragCoord-delta,width,footprint);
        }
        col /= 9.0;
    }
    float beam = exp(0.93 * impact.x / max(rho,2.6));
    // Foreground gas occults the tight halo of the critical curve.
    float visible = transfer.w == 2.0 && transfer.y > 0.0
                  ? smoothstep(6.5,12.9,length(transfer.xy)) : 1.0;
    float halo = visible*(0.11*exp(-6.0*arc)+0.064*exp(-1.6*abs(rho-3.5)));
    float band = impact.y + 4.5*sin(INCLINATION);
    halo += 0.21*exp(-2.65*abs(band)-0.47*abs(rho-3.9));
    halo += 0.009*exp(-0.43*abs(rho-4.0));
    col += HALATION * vec3(1.0,0.34,0.09) * halo * beam;
#endif
    fragColor = vec4(linearToSrgb(tonemapAgX(EXPOSURE * col)) + ditherTPDF(fragCoord, iFrame), 1.0);
}
