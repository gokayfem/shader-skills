// Wind-swept meadow with near bent grass blades, far ground cover, and an analytic recovering contact trail.
// Demonstrates rest-pose wind + contact deformation across a smooth geometry-to-cover LOD transition.
// @render time=2.2
// @variant DEBUG_MODE=3
// @variant DEBUG_MODE=5

#define DEBUG_MODE 0   // 0 final | 3 LOD & contact mask | 5 contact displacement & weight

// ---- art controls ----
const float WIND_STRENGTH = 0.70;
const float LOD_BOUNDARY = 9.5;
const float SUN_AZIMUTH = 0.78;
const float PROBE_RADIUS = 0.42;

const float MEADOW_CELL = 0.44;
const float MEADOW_BLADE_H = 0.48;
const float MEADOW_MAX_Y = 0.40;
const float CONTACT_RAD = 0.96;

float meadowHeight(vec2 xz) {
    return 0.24 * sin(0.17 * xz.x + 0.30) * cos(0.15 * xz.y - 0.20)
         + 0.16 * (valueNoise(xz * 0.14) - 0.5);
}

vec3 meadowNormal(vec2 xz) {
    float e = 0.06;
    float hx = meadowHeight(xz + vec2(e, 0.0)) - meadowHeight(xz - vec2(e, 0.0));
    float hz = meadowHeight(xz + vec2(0.0, e)) - meadowHeight(xz - vec2(0.0, e));
    return normalize(vec3(-hx, 2.0 * e, -hz));
}

// The seven-second path is viewed from the touchline. In the rotating
// radial frame the no-slip angular velocity is constant (see leather).
const float TRACK = 1.71;
const vec2 PITCH = vec2(0.0, 5.12);
float phaseAt(float t) { return TAU * (t - 1.70) / 7.0; }
vec2 meadowProbePos(float t) {
    float a = phaseAt(t);
    return PITCH + TRACK * vec2(sin(a), -cos(a));
}

// Closest point on the swept arc gives continuous age even at high speed.
// Combine the wake and leading pressure footprint across the angle wrap.
vec3 meadowContactField(vec2 p, float t) {
    vec2 r = p - PITCH;
    float radius = length(r);
    if (abs(radius - TRACK) >= CONTACT_RAD || radius < 0.0001) return vec3(0);
    r /= radius;
    vec2 tangent = vec2(-r.y, r.x);
    float age = mod(phaseAt(t) - atan(r.x, -r.y), TAU) * (7.0 / TAU);
    float crossTrack = radius - TRACK;
    float pressure = 1.0 - smoothstep(0.15 * CONTACT_RAD, 0.57*CONTACT_RAD, length(p - meadowProbePos(t)));
    float band = 1.0 - smoothstep(0.15 * CONTACT_RAD, 0.54 * CONTACT_RAD, abs(crossTrack));
    float recovery = (1.0 + 3.35 * age) * exp(-3.35 * age);
    float weight = max(pressure, band * recovery);
    vec2 dir = normalize(tangent + r * (5.2 * crossTrack));
    return vec3(0.62 * weight * dir, weight);
}

vec2 meadowWind(vec2 worldXZ, float t) {
    vec2 dir = normalize(vec2(0.86, 0.51));
    vec3 g = foliageWindGust(t + dot(worldXZ, -dir) * 0.18, 4.8, clamp(WIND_STRENGTH, 0.0, 1.8) * 0.55, 0.0);
    float swirl = gradientNoise(worldXZ * 0.22 - dir * t * 0.45);
    vec2 perp = vec2(-dir.y, dir.x);
    return (dir * (g.x + 0.18 * WIND_STRENGTH) + perp * (0.31 * swirl * WIND_STRENGTH)) * 0.36;
}

struct Blade {
    float depth;
    float v;
    float u;
    float tint;
    float seed;
    float floret;
    float age;
    vec3 normal;
    vec3 contact;
};

// Walk rows in +Z. Expand each row for bending in both axes, even beyond
// a nearer hit. Project segment endpoints onto the ray's transverse plane
// to solve the tapered ribbon intersection without assuming orthogonal axes.
Blade traceMeadowBlades(vec3 ro, vec3 rd, float limit, float t,
                        float lodStart, float lodEnd, vec3 probe) {
    Blade hit;
    hit.depth = limit;
    vec2 slope = rd.xy / rd.z;
    vec2 intercept = ro.xy - slope * ro.z;
    float reach = 0.49;
    float z0 = ro.z;
    if (slope.y < -0.001)
        z0 += max(0.0, (ro.y - MEADOW_MAX_Y - MEADOW_BLADE_H * 1.55) / -slope.y);
    float first = floor((z0 - reach) / MEADOW_CELL);
    for (int row = 0; row < 48; ++row) {
        float z = (first + float(row) + 0.5) * MEADOW_CELL;
        float pad = reach + 0.5 * MEADOW_CELL;
        if (z - pad > ro.z + min(hit.depth, lodEnd) * rd.z) break;
        vec2 rayXY = intercept + slope * z;
        float x0 = floor(rayXY.x / MEADOW_CELL);
        for (int j = -2; j <= 2; ++j) {
            vec2 id = vec2(x0 + float(j), first + float(row));
            vec2 center = (id + 0.5) * MEADOW_CELL;
            if (abs(center.x - rayXY.x) > pad * (1.0 + abs(slope.x))) continue;
            float y = meadowHeight(center);
            if (rayXY.y - pad * abs(slope.y) > y + 0.78) continue;
            float dist = length(center-ro.xz);
            float keep = 1.0 - smoothstep(lodStart, lodEnd, dist);
            if (keep <= 0.0) continue;
            vec2 wind = meadowWind(center, t);
            float patchH = valueNoise(center * 2.04);
            bool inTrack = abs(length(center - PITCH) - TRACK) < CONTACT_RAD + 0.32;
            for (int b = 0; b < 34; ++b) {
                vec3 h = hash33(vec3(id, float(b) * 13.7 + 1.1));
                vec2 rootXZ = center + (h.xy - 0.5) * MEADOW_CELL;
                float dx = rootXZ.x - intercept.x - slope.x * rootXZ.y;
                if (abs(dx) > reach * (1.0 + abs(slope.x))) continue;
                vec3 k = hash33(vec3(id.yx, float(b) + 26.8));
                float seed = float(k.z > 0.968 + 0.046*(0.5-patchH));
                float span = MEADOW_BLADE_H * (0.32 + 0.49*h.z + 0.27*patchH + (0.19+0.23*k.y)*seed);
                span *= mix(0.62, 1.0, keep);
                if (intercept.y + slope.y * rootXZ.y - abs(slope.y)*reach > y + span + 0.035) continue;
                if (!inTrack && abs(dx) > min(reach,span+0.038)*(1.0+abs(slope.x))) continue;
                vec3 root = vec3(rootXZ.x, meadowHeight(rootXZ) - 0.018, rootXZ.y);
                vec3 contact = inTrack ? meadowContactField(rootXZ, t) : vec3(0);
                float yaw = TAU * k.x;
                vec2 face = vec2(cos(yaw), sin(yaw));
                float flutter = 0.045 * WIND_STRENGTH * sin((3.4+0.9*k.y)*t + yaw + 2.8*z);
                vec4 combined = foliageCombineWindContact(wind*(0.66+0.8*h.z) + face*flutter,
                                                         0.0, contact.xy, contact.z);
                vec2 bend = combined.xy + face * span * (0.09 + 0.58*k.y) * (1.0-contact.z);
                float amount = min(length(bend), min(0.42, span * 0.93));
                float flatten = clamp(max(contact.z, 1.58*amount*amount/(span*span)), 0.0, 1.0);
                mat3 frame = foliageWindFrame(vec3(0,1,0), vec3(bend.x,0,bend.y));
                vec2 pose = vec2(amount,0);
                vec3 tip = foliageDeformPoint(root + vec3(0,span,0), root, frame, span, pose, flatten);
                float press = inTrack ? 1.0 - smoothstep(0.09, PROBE_RADIUS+0.09, length(rootXZ-probe.xz)) : 0.0;
                tip.y = mix(tip.y, root.y + 0.027, press);
                float width = mix(0.008,0.019,h.x);
                // Reject ribbons whose entire projected convex hull misses the ray.
                float tipX = tip.x-intercept.x-slope.x*tip.z;
                if (!inTrack && dx*tipX>0.0 && min(abs(dx),abs(tipX))>0.09) continue;
                vec3 prev = root;
                vec2 a = root.xy - intercept - slope * root.z;
                float arch = (1.0-press) * (0.085 + 0.295*k.y) * amount;
                vec2 bow = -frame[1].xz * amount * (0.26-0.18*flatten)
                           + face.yx*vec2(-1,1)*span*0.067*(h.y-0.5);
                // Four chords approximate a drooping leaf. Resolve the edge of
                // the contact patch at each node against the lower hemisphere.
                for (int seg = 0; seg < 4; ++seg) {
                    float l = 0.25*float(seg+1);
                    vec3 endP = mix(root,tip,l) + vec3(bow.x,arch,bow.y)*(4.0*l*(1.0-l));
                    vec3 delta = endP-probe;
                    float gap = length(delta);
                    if (gap < PROBE_RADIUS+0.008) {
                        vec3 away = normalize(delta + vec3(0,-0.00001,0));
                        endP = probe + away*(PROBE_RADIUS+0.008);
                        endP.y = max(endP.y,root.y+0.024);
                    }
                    vec2 e = endP.xy - intercept - slope * endP.z;
                    float f = -a.y / (abs(e.y-a.y) > 1e-6 ? e.y-a.y : 1e-6);
                    float u = mix(a.x,e.x,f);
                    a = e;
                    vec3 startP = prev;
                    prev = endP;
                    if (f < 0.0 || f > 1.0) continue;
                    float v = 0.25 * (float(seg)+f);
                    float twist = yaw + (k.y-0.38)*3.7*v + flutter*v;
                    float w = width * (1.0-v*v*v) * (0.3+0.7*abs(cos(twist)));
                    float floret = 0.0;
                    if (seed > 0.5) {
                        // Each husk inclines outwards. Alternating ranks extend
                        // into slender awns beyond the heavy part of the ear.
                        float spike = (v-0.60)*2.5;
                        float env = smoothstep(0.01,0.19,spike)*(1.0-smoothstep(0.45,1.0,spike));
                        float radius = abs(u)/(0.010+0.013*h.y);
                        float husk = fract((spike-radius*0.105)*(7.0+5.0*k.x)+0.5*step(0.0,u));
                        floret = env*(1.0-smoothstep(0.05,0.49,abs(husk-0.5)));
                        w = 0.0024*(1.0-smoothstep(0.8,1.0,v)) +
                            (0.011+0.013*h.y)*env*(0.28+0.63*floret+0.67*smoothstep(0.84,1.0,floret));
                    }
                    if (abs(u) > w || w < 1e-6) continue;
                    float d = (mix(startP.z,endP.z,f)-ro.z)/rd.z;
                    if (d >= hit.depth || d <= 0.0) continue;
                    vec3 p = ro + rd*d;
                    if (length(p-probe) < PROBE_RADIUS) continue;
                    hit.depth = d;
                    hit.u = u/w;
                    hit.v = v;
                    hit.tint = 0.58*fract(7.7*k.z)+0.42*patchH;
                    hit.seed = seed;
                    hit.age = h.z;
                    hit.floret = floret;
                    hit.contact = contact;
                    vec3 n = normalize(vec3(sin(twist)-0.42*hit.u,0.18,-abs(cos(twist))-0.21));
                    vec3 def = foliageDeformNormal(root+vec3(0,v*span,0),n,root,frame,span,pose,flatten);
                    vec3 tangent = normalize(tip-root+vec3(bow.x,arch,bow.y)*(4.0-8.0*v)+vec3(0,0.0001,0));
                    hit.normal = normalize(def*0.34+n-tangent*dot(tangent,n));
                }
            }
        }
    }
    return hit;
}

float traceMeadowGround(vec3 ro, vec3 rd, float tMax) {
    float t = 0.02;
    if (ro.y > MEADOW_MAX_Y + 0.02) {
        if (rd.y >= 0.0) return -1.0;
        t = max(t, (MEADOW_MAX_Y - ro.y) / rd.y);
    }
    float prevT = t;
    for (int i = 0; i < 40; i++) {
        t += clamp(0.18 + 0.055 * t, 0.18, 2.2);
        if (t > tMax) break;
        if ((ro.y + rd.y * t) - meadowHeight(ro.xz + rd.xz * t) <= 0.0) {
            float lo = prevT, hi = t;
            for (int j = 0; j < 5; j++) {
                float mid = 0.5 * (lo + hi);
                if ((ro.y + rd.y * mid) - meadowHeight(ro.xz + rd.xz * mid) > 0.0) lo = mid; else hi = mid;
            }
            return 0.5 * (lo + hi);
        }
        prevT = t;
    }
    return -1.0;
}

// Haze separates successive wooded ridges. Angular coordinates keep the
// distant silhouettes stable as the foreground moves.
vec3 meadowSky(vec3 rd, vec3 sun) {
    vec2 p = rd.xy / max(rd.z,0.2);
    float glow = exp(-3.8*length(p-vec2(0.4*sun.x,0.14)));
    vec3 sky = mix(vec3(0.66,0.93,1.1),vec3(3.9,2.0,0.65),glow);
    for (int i=0; i<3; ++i) {
        float s = float(i);
        float x = p.x * (3.0+s) + s*12.7;
        float ridge = 0.062 - s*0.031 + 0.053*fbm(vec2(x,4),5) - 0.028*sin(x*1.7+1.2);
        float trees = valueNoise(vec2(x*48.0,s)) * 0.012;
        ridge -= 0.013*s*exp(-4.0*abs(p.x-0.06));
        vec3 hill = mix(vec3(0.35,0.52,0.58),vec3(0.028,0.102,0.094),0.5*s);
        hill *= 0.83+0.28*valueNoise(vec2(x*9.0,p.y*6.0));
        hill += vec3(1.6,0.78,0.22)*glow*(1.0-0.19*s);
        sky = mix(sky,hill,smoothstep(-0.005,0.005,ridge+trees-p.y));
    }
    return sky;
}

float shadowBall(vec3 p, vec3 center, vec3 sun) {
    vec3 toBall = center-p;
    float d = max(0.0,dot(toBall,sun));
    float penumbra = 0.008 + 0.048*d;
    return smoothstep(-penumbra,penumbra,length(toBall-sun*d)-PROBE_RADIUS);
}

float giltSprig(vec3 q) {
    vec3 center = normalize(vec3(-0.88,-0.21,0.42));
    if (dot(q,center)<0.92) return 0.0;
    vec3 right = normalize(cross(center,vec3(0,1,0)));
    vec2 p = vec2(dot(q,right),dot(q,cross(right,center)));
    float r = length(p);
    float d = min(abs(r-0.275)-0.006,abs(r-0.248)-0.002);
    d = min(d,max(abs(p.x)-0.007,abs(p.y)-0.19));
    for (int i=0; i<4; ++i) {
        vec2 leaf = rot2(-0.69)*(vec2(abs(p.x),p.y)-vec2(0.059,0.115-0.066*float(i)));
        d = min(d,(length(leaf*vec2(0.32,1))-0.019));
    }
    return 1.0-smoothstep(-0.005,0.006,d);
}

float latSafeAngle(vec2 v) {
    if (dot(v,v)<1e-12) return 0.0;
    return atan(v.y,v.x);
}

// The welt and six courses of hand stitching displace the actual
// silhouette. X is radial relief, Y is linen, Z is the hole or valley.
const vec3 POLE = vec3(0.75,0.55,0.39);
vec3 seamProfile(vec3 q) {
    vec3 pole = normalize(POLE);
    vec3 east = normalize(cross(pole,vec3(0,1,0)));
    vec3 north = cross(pole,east);
    float lat = dot(q,pole);
    float a = abs(lat);
    float joint = abs(dot(q,normalize(north-0.87*east)));
    float channel = exp(-joint*joint*14500.0)*smoothstep(0.12,0.16,a);
    if (a>0.19) return vec3(-0.004*channel,0,channel);
    float turns = latSafeAngle(vec2(dot(q,east),dot(q,north)))/TAU;
    a = abs(lat+0.003*sin(13.0*TAU*turns)+0.002*sin(31.0*TAU*turns));
    float row = min(2.0,floor(a/0.045));
    float tooth = 59.0*turns+row*0.17+0.23*sign(lat)
                +0.068*sin(TAU*turns*18.0+row*4.1)+0.054*cos(TAU*turns*7.0+row);
    vec3 rnd = hash33(vec3(mod(floor(tooth),61.0),row,sign(lat)));
    float x = fract(tooth)-0.5;
    float y = (a-0.045*(row+0.5))/0.045+(0.17+0.34*(rnd.z-0.5))*x+0.21*(rnd.x-0.5);
    vec2 cord = vec2(max(abs(x)-0.21-0.092*rnd.y,0.0)*2.3,y);
    float radius = length(cord)*(0.92+0.20*rnd.x);
    float stitch = 1.0-smoothstep(0.21,0.34,radius);
    float holes = length(vec2((abs(x)-0.46)*2.3,y));
    float hole = 1.0-smoothstep(0.07,0.42,holes);
    float welt = 0.029*(1.0-smoothstep(0.0,0.184,a));
    float valley = exp(-170.0*a);
    float thread = (0.011+0.007*rnd.y)*sqrt(max(0.0,1.0-radius*radius*10.0));
    return vec3(welt+thread-0.008*hole-0.008*valley-0.004*channel,stitch,
                max(max(hole,channel),valley));
}

// Inverse rotation in the turning frame of the circular trajectory.
mat3 ballFrame() {
    float a = phaseAt(iTime);
    vec3 r = vec3(sin(a),0,-cos(a));
    vec3 up = vec3(0,1,0);
    vec3 axis = normalize(r*TRACK/PROBE_RADIUS + up);
    vec3 ex = vec3(cos(a),0,sin(a));
    vec3 ey = cross(axis,ex);
    vec2 cs = rot2((a-phaseAt(2.2))*sqrt(1.0+TRACK*TRACK/(PROBE_RADIUS*PROBE_RADIUS))) * vec2(1,0);
    vec3 x = cs.x*ex + cs.y*ey;
    vec3 y = cross(axis,x);
    return mat3(x,y,axis);
}

float ballHit(vec3 ro, vec3 rd, vec3 probe, mat3 basis) {
    vec2 bounds = iSphere(ro,rd,probe,PROBE_RADIUS*1.052);
    if (bounds.x < 0.0) return -1.0;
    vec3 o = transpose(basis)*(ro-probe)/PROBE_RADIUS;
    vec3 d = transpose(basis)*rd;
    float t = bounds.x/PROBE_RADIUS;
    for (int i=0; i<38; ++i) {
        vec3 q = o+d*t;
        float h = length(q)-1.0-seamProfile(normalize(q)).x;
        if (h<0.00045) return t*PROBE_RADIUS;
        t += h*0.58;
        if (t*PROBE_RADIUS>bounds.y) break;
    }
    // A grazing ray can spend the whole budget following the welt.
    // Keep the solid core opaque even there.
    return iSphere(ro,rd,probe,PROBE_RADIUS*0.992).x;
}

vec3 leather(vec3 n, vec3 rd, vec3 sun, vec3 light, vec3 skyFill, mat3 basis) {
    vec3 q = transpose(basis)*n;
    vec3 tangent = normalize(cross(q,abs(q.y)<0.95 ? vec3(0,1,0) : vec3(1,0,0)));
    vec3 side = cross(q,tangent);
    vec3 detail = seamProfile(q);
    float eps = 0.0035;
    vec2 gradient = vec2(seamProfile(normalize(q+eps*tangent)).x-seamProfile(normalize(q-eps*tangent)).x,
                         seamProfile(normalize(q+eps*side)).x-seamProfile(normalize(q-eps*side)).x)/(2.0*eps);
    float stitch = detail.y;
    float scuff = fbm(q*6.0,4,2.1,0.55);
    float grain = valueNoise(q*104.0);
    float pits = smoothstep(0.60,0.85,grain);
    // Abrasions come in arcs around the roll axis. Their exposed
    // fibres catch warm light where the lacquer has worn away.
    vec3 brush = q;
    brush.xy = rot2(0.54)*q.xy;
    float scratches = smoothstep(0.65,0.83,valueNoise(brush*vec3(13,136,42)))
                    * smoothstep(0.41,0.75,valueNoise(q*9.0));
    float yarn = 0.5+0.5*cos(450.0*dot(q,normalize(POLE))+370.0*q.z);
    vec3 pores = vec3(valueNoise(q*92.0),valueNoise(q*92.0+5.3),grain)-0.5;
    vec3 normal = normalize(n + basis*(pores*(0.057+0.16*pits+0.24*scratches)
                            - tangent*gradient.x-side*gradient.y));
    vec3 hide = mix(vec3(0.12,0.001,0.003),vec3(0.64,0.017,0.006),clamp(0.53+scuff+0.22*pores.x,0.0,1.0));
    hide = mix(hide,vec3(0.62,0.22,0.065),0.42*scratches);
    hide *= (1.0-0.8*detail.z)*(1.0-0.38*pits)*(1.0-0.36*smoothstep(0.0,0.032,detail.x));
    vec3 albedo = mix(hide,vec3(0.91,0.73,0.47)*(0.44+0.29*yarn+pores.y*0.38),stitch);
    float foil = giltSprig(q)*smoothstep(-0.36,-0.03,scuff+pores.y*0.49);
    albedo = mix(albedo,vec3(0.78,0.38,0.052),foil);
    float ao = smoothstep(-0.84,0.15,n.y)*0.96+0.04;
    float gloss = clamp(0.226+scuff*0.17+0.1*pores.z+0.35*stitch+0.14*scratches,0.19,0.8);
    vec3 env = reflect(rd,normal);
    float rim = pow(1.0-clamp(dot(-rd,normal),0.0,1.0),3.0);
    float reflectedTree = 0.32+0.15*fbm(env.xz*4.0,4);
    vec3 reflection = mix(vec3(0.026,0.048,0.007),vec3(0.46,0.65,0.94),
                          smoothstep(reflectedTree-0.13,reflectedTree+0.22,env.y));
    reflection += vec3(1.65,1.4,1.02)*exp(-8.0*length(env-vec3(0.64,0.68,-0.36)));
    return ao*(albedo*(hemisphereLight(normal,skyFill,vec3(0.09,0.16,0.02)) +
                        light*wrapDiffuse(normal,sun,0.13)) +
               light*specularGGX(normal,-rd,sun,gloss,mix(vec3(0.042),vec3(0.88,0.51,0.13),foil)) +
               reflection*(foil*0.62+0.034+0.43*rim)*(1.0-0.92*stitch)*(1.0-0.77*detail.z));
}

vec3 scene(vec2 uv, vec2 lens) {
    vec2 probeXZ = meadowProbePos(iTime);
    vec3 probe = vec3(probeXZ.x,meadowHeight(probeXZ)+PROBE_RADIUS*0.968,probeXZ.y);
    vec3 ro = vec3(probe.x*0.675,1.01,probe.z-3.06);
    mat3 cam = cameraMatrix(ro,vec3(probe.x*0.675,probe.y-0.03,probe.z),0.0);
    vec3 rd = cameraRay(cam,uv,4.53);
    vec3 focus = ro + rd*((dot(probe-ro,cam[2])-0.27)/dot(rd,cam[2]));
    ro += cam*vec3(lens*0.028,0);
    rd = normalize(focus-ro);
    vec3 sun = normalize(vec3(sin(SUN_AZIMUTH),0.34,cos(SUN_AZIMUTH)));
    vec3 light = vec3(8.3,4.85,2.05);
    vec3 skyFill = vec3(0.34,0.52,0.84);
    float lodStart = max(LOD_BOUNDARY-2.4,0.5);
    float lodEnd = max(LOD_BOUNDARY+2.4,lodStart+1.0);
    float ground = traceMeadowGround(ro,rd,85.0);
    mat3 basis = ballFrame();
    float ball = ballHit(ro,rd,probe,basis);
    float limit = ground>0.0 ? ground : 85.0;
    if (ball>0.0) limit = min(limit,ball);
    Blade b = traceMeadowBlades(ro,rd,limit,iTime,lodStart,lodEnd,probe);
    vec3 col = vec3(0);
    vec3 contact = vec3(0);
    vec2 masks = vec2(0);
    float depth = b.depth;
    float lod = smoothstep(lodStart,lodEnd,depth);
    bool blade = depth < limit;
    if (!blade && limit == ball) {
        vec3 p = ro+rd*ball;
        vec3 n = normalize(p-probe);
        float visibility = 1.0;
        // Reuse the ribbon tracer for sunlight entering along the rows.
        // At grazing azimuths fade to the analytic canopy occlusion.
        if (sun.z>0.42 && n.y<0.7 && dot(n,sun)>-0.16) {
            Blade blocker = traceMeadowBlades(p,sun,1.75,iTime,lodStart,lodEnd,probe);
            if (blocker.depth<1.75) visibility -= 0.87*smoothstep(0.42,0.61,sun.z);
        }
        col = leather(n,rd,sun,light*visibility,skyFill,basis);
    } else if (ground>0.0 || blade) {
        if (ground<0.0) {
            col = meadowSky(rd,sun);
        } else if (!blade || lod>0.0) {
            vec3 pg = ro+rd*ground;
            vec3 ng = meadowNormal(pg.xz);
            contact = meadowContactField(pg.xz,iTime);
            vec4 pose = foliageCombineWindContact(meadowWind(pg.xz,iTime),0.0,contact.xy,contact.z);
            float footprint = ground/(0.5*4.53*iResolution.y*max(abs(dot(ng,rd)),0.06));
            vec2 field = pg.xz-pose.xy*0.52;
            float tuft = fbmLod(field*vec2(1.3,2.2),4,footprint*2.0);
            float fine = fbmLod(field*vec2(20,7),3,footprint*12.0);
            vec3 n = foliageCoverNormal(normalize(ng+vec3(fine,0,tuft)*0.53),pose.xy,contact.z,2.75*(1.0-smoothstep(10.0,16.0,ground)));
            float ao = foliageCoverAO(contact.z,0.45)*mix(0.011,0.78,lod);
            vec3 turf = mix(vec3(0.028,0.082,0.019),vec3(0.22,0.29,0.042),clamp(0.49+tuft+fine,0.0,1.0));
            col = turf*ao*(light*shadowBall(pg,probe,sun)*wrapDiffuse(n,sun,0.36)+hemisphereLight(n,skyFill,vec3(0.04)));
            masks.y = lod;
        }
        if (blade) {
            vec3 p = ro+depth*rd;
            float v = b.v;
            float head = b.seed*smoothstep(0.67,0.75,v);
            float shade = shadowBall(p,probe,sun);
            float ao = smoothstep(0.0,0.48,length(p-probe)-PROBE_RADIUS)*0.79+0.21;
            float canopy = smoothstep(0.01,0.43,p.y-meadowHeight(p.xz));
            float rib = exp(-abs(b.u)*13.0);
            float edge = pow(abs(b.u),6.0);
            vec3 leaf = mix(vec3(0.012,0.073,0.029),vec3(0.254,0.38,0.041),b.tint*b.tint);
            leaf = mix(leaf,vec3(0.35,0.193,0.036),smoothstep(0.84,0.997,b.age)*v*v);
            leaf *= (0.44+0.71*v+0.28*rib+0.41*edge+0.05*cos(19.0*b.u));
            leaf = mix(leaf,mix(vec3(0.12,0.064,0.009),vec3(0.65,0.42,0.11),b.floret)
                        *(0.35+0.76*b.tint),head);
            float trans = translucency(b.normal,-rd,sun,0.38,2.4,0.20);
            float direct = wrapDiffuse(b.normal,sun,0.48)+0.83*trans+0.21+head*0.12;
            vec3 fill = hemisphereLight(b.normal,skyFill,vec3(0.065,0.108,0.036));
            vec3 halfDir = (sun-rd)/max(length(sun-rd),1e-5);
            float glint = pow(max(dot(b.normal,halfDir),0.0),55.0);
            vec3 lit = ao*(leaf*(0.27+0.72*v)*fill + (leaf*direct+0.22*glint)*light*shade*
                           (0.026+canopy*canopy*(0.28+0.72*smoothstep(-0.18,0.19,gradientNoise(p.xz*3.8-p.y*sun.xz*7.0)))));
            col = mix(lit,col,lod);
            masks = vec2(1.0-lod,lod);
            contact = mix(b.contact,contact,lod);
        }
        // Filter distant gusts and terrain together as their projected
        // spacing falls below one pixel at grazing incidence.
        float haze = 1.0-exp(-0.11*max(depth-6.0,0.0));
        haze = mix(haze,1.0,smoothstep(13.0,28.0,depth));
        col = mix(col,meadowSky(rd,sun),haze);
    } else {
#if DEBUG_MODE == 3 || DEBUG_MODE == 5
        return vec3(0.04,0.05,0.07);
#else
        col = meadowSky(rd,sun);
#endif
    }
#if DEBUG_MODE == 3
    return vec3(masks,contact.z);
#elif DEBUG_MODE == 5
    return vec3(0.5+0.5*contact.xy/0.62,contact.z);
#else
    return tonemapAgX(col*1.20/(1.0+0.13*dot(uv,uv)));
#endif
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec3 col = vec3(0);
#if DEBUG_MODE == 0
    const int samples = 16;
#else
    const int samples = 4;
#endif
    // A fixed phase per pixel avoids animated sampling grain. Rotate
    // the aperture pattern independently of subpixel antialiasing.
    float angle = TAU*fract(52.982*fract(dot(floor(fragCoord),vec2(0.06711056,0.00583715))));
    for (int i=0;i<samples;++i) {
        float a = angle+2.39996323*float(i);
        vec2 lens = vec2(cos(a),sin(a))*sqrt((float(i)+0.5)/float(samples));
        vec2 shift = fract(vec2(0.754877,0.56984)*(float(i)+0.5))-0.5;
        col += scene((2.0*(fragCoord+shift)-iResolution.xy)/iResolution.y,lens)/float(samples);
    }
#if DEBUG_MODE == 0
    col = linearToSrgb(col)+ditherTPDF(fragCoord,iFrame);
#endif
    fragColor = vec4(col,1);
}
