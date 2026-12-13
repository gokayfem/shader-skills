// Display pass for 2D MAC fluid & multigrid smoke in a 90-degree bent elbow duct.
// Extrudes the 2D simulated smoke slice into a 3D transparent glass elbow duct with interior baffle,
// Beer-Lambert volumetric self-shadowing, Henyey-Greenstein scattering, and Fresnel glass reflections.
//
// iChannel0 = dye (RGBA32F: .r = density, .g = tracer, .b = vorticity)
// iChannel1 = vel (RGBA32F: .r = u, .g = v)
// iChannel2 = diag (RGBA32F: .r = p, .g = residual, .b = preDiv, .a = postDiv)
// iChannel3 = mask (RGBA32F: .r = wE, .g = wN, .b = wD, .a = cellType)

#define DEBUG_MODE 0 // 0 3D duct smoke | 2 2D density slice | 3 2D velocity field | 5 pressure & divergence

const float CAM_ANGLE = 0.46;
const float CAM_PITCH = 0.36;
const float CAM_ZOOM = 1.0;
const float LIGHT_ANGLE = 2.35;
const float LIGHT_ELEV = 0.78;
const float SOLVER_MODE = 1.0;
const float GRID_SIZE = 128.0;

// Fluid-masked bilinear interpolation: never bleeds solid wall/baffle texels into fluid.
vec3 sampleDyeSmooth(vec2 uv) {
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) return vec3(0.0);
    ivec2 sz = textureSize(iChannel0, 0);
    vec2 res = vec2(sz);
    vec2 c = clamp(uv * res - 0.5, vec2(0.0), res - 1.0);
    ivec2 i0 = ivec2(floor(c));
    ivec2 i1 = min(i0 + 1, sz - 1);
    vec2 f = c - vec2(i0);

    ivec2 p00 = i0;
    ivec2 p10 = ivec2(i1.x, i0.y);
    ivec2 p01 = ivec2(i0.x, i1.y);
    ivec2 p11 = i1;

    float w00 = (1.0 - f.x) * (1.0 - f.y) * step(0.5, texelFetch(iChannel3, p00, 0).a);
    float w10 = f.x * (1.0 - f.y) * step(0.5, texelFetch(iChannel3, p10, 0).a);
    float w01 = (1.0 - f.x) * f.y * step(0.5, texelFetch(iChannel3, p01, 0).a);
    float w11 = f.x * f.y * step(0.5, texelFetch(iChannel3, p11, 0).a);
    float wSum = w00 + w10 + w01 + w11;
    if (wSum < 1e-5) return vec3(0.0);

    vec3 acc = w00 * texelFetch(iChannel0, p00, 0).rgb
             + w10 * texelFetch(iChannel0, p10, 0).rgb
             + w01 * texelFetch(iChannel0, p01, 0).rgb
             + w11 * texelFetch(iChannel0, p11, 0).rgb;
    return acc / wSum;
}

vec2 sampleVelCenter(vec2 uv) {
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) return vec2(0.0);
    ivec2 sz = textureSize(iChannel1, 0);
    vec2 res = vec2(sz);
    vec2 cu = clamp(uv * res - vec2(0.0, 0.5), vec2(0.0), res - 1.0);
    ivec2 iu0 = ivec2(floor(cu));
    ivec2 iu1 = min(iu0 + 1, sz - 1);
    vec2 fu = cu - vec2(iu0);
    float u = mix(
        mix(texelFetch(iChannel1, iu0, 0).r, texelFetch(iChannel1, ivec2(iu1.x, iu0.y), 0).r, fu.x),
        mix(texelFetch(iChannel1, ivec2(iu0.x, iu1.y), 0).r, texelFetch(iChannel1, iu1, 0).r, fu.x),
        fu.y
    );

    vec2 cv = clamp(uv * res - vec2(0.5, 0.0), vec2(0.0), res - 1.0);
    ivec2 iv0 = ivec2(floor(cv));
    ivec2 iv1 = min(iv0 + 1, sz - 1);
    vec2 fv = cv - vec2(iv0);
    float v = mix(
        mix(texelFetch(iChannel1, iv0, 0).g, texelFetch(iChannel1, ivec2(iv1.x, iv0.y), 0).g, fv.x),
        mix(texelFetch(iChannel1, ivec2(iv0.x, iv1.y), 0).g, texelFetch(iChannel1, iv1, 0).g, fv.x),
        fv.y
    );
    return vec2(u, v);
}

vec4 sampleDiagNearest(vec2 uv) {
    ivec2 sz = textureSize(iChannel2, 0);
    ivec2 ij = clamp(ivec2(uv * vec2(sz)), ivec2(0), sz - 1);
    return texelFetch(iChannel2, ij, 0);
}

// --------------------------------------------------------------------------- 3D Duct Geometry

float ductCross3D(vec3 p) {
    float dxy = ductChannelSDF(p.xy);
    vec2 q = vec2(dxy + 0.05, abs(p.z) - DUCT_HALF_DEPTH + 0.05);
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.05;
}

float ductInterior3D(vec3 p) {
    float dClip = max(-0.85 - p.x, p.y - 0.85);
    return max(ductCross3D(p), dClip);
}

float ductGlass3D(vec3 p) {
    float dShell = abs(ductCross3D(p) - 0.5 * DUCT_WALL_T) - 0.5 * DUCT_WALL_T;
    float dClip = max(-0.85 - p.x, p.y - 0.85);
    return max(dShell, dClip);
}

float ductBaffle3D(vec3 p) {
    float db = ductBaffleSDF(p.xy);
    vec2 q = vec2(db + 0.008, abs(p.z) - (DUCT_HALF_DEPTH - 0.004) + 0.008);
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.008;
}

float ductFlange3D(vec3 p) {
    float hollow = -ductCross3D(p) - 0.003;
    // Sleek open flange collars at inlet x = -0.82 and outlet y = 0.82
    float fIn = sdRoundBox(p - vec3(-0.82, -0.55, 0.0), vec3(0.026, 0.368, 0.368), 0.010);
    fIn = max(fIn, hollow);

    float fOut = sdRoundBox(p - vec3(0.55, 0.82, 0.0), vec3(0.368, 0.026, 0.368), 0.010);
    fOut = max(fOut, hollow);

    return min(fIn, fOut);
}

float ductStand3D(vec3 p) {
    // Low-profile dark anodized support brackets under the inlet collar & elbow base
    float footIn = sdRoundBox(p - vec3(-0.82, -0.975, 0.0), vec3(0.045, 0.060, 0.30), 0.010);
    footIn = max(footIn, -ductCross3D(p) - DUCT_WALL_T);
    float footBend = sdRoundBox(p - vec3(-0.15, -0.965, 0.0), vec3(0.075, 0.070, 0.24), 0.012);
    footBend = max(footBend, -ductCross3D(p) - DUCT_WALL_T);
    return min(footIn, footBend);
}

// Returns vec2(dist, matId): 1 = baffle, 2 = metal flange, 4 = matte charcoal stand
vec2 mapOpaque(vec3 p) {
    float db = ductBaffle3D(p);
    float df = ductFlange3D(p);
    float ds = ductStand3D(p);
    vec2 res = vec2(db, 1.0);
    if (df < res.x) res = vec2(df, 2.0);
    if (ds < res.x) res = vec2(ds, 4.0);
    return res;
}

vec3 calcOpaqueNormal(vec3 p) {
    const float e = 0.0015;
    vec2 k = vec2(1.0, -1.0);
    return normalize(
        k.xyy * mapOpaque(p + k.xyy * e).x +
        k.yyx * mapOpaque(p + k.yyx * e).x +
        k.yxy * mapOpaque(p + k.yxy * e).x +
        k.xxx * mapOpaque(p + k.xxx * e).x
    );
}

vec3 calcGlassNormal(vec3 p) {
    const float e = 0.0015;
    vec2 k = vec2(1.0, -1.0);
    return normalize(
        k.xyy * ductGlass3D(p + k.xyy * e) +
        k.yyx * ductGlass3D(p + k.yyx * e) +
        k.yxy * ductGlass3D(p + k.yxy * e) +
        k.xxx * ductGlass3D(p + k.xxx * e)
    );
}

// Arc length and signed offset from centerline (positive toward outer wall).
vec2 ductChart(vec2 p) {
    vec2 q=p-DUCT_BEND_CENTER;
    if(q.x<0.0) return vec2(q.x+0.70,-q.y-0.70);
    if(q.y>0.0) return vec2(1.7995574+q.y,q.x-0.70);
    return vec2(0.70+0.70*atan(q.x+1e-7,-q.y),length(q)-0.70);
}
// Black glass optical bench. The card field is evaluated at every
// interface including the internal surfaces of the rounded shell.
float bell(float x){return exp(-x*x);}
vec3 cards(vec3 r,vec3 p,vec3 L){
    vec3 d=normalize(r+p*0.24);
    float strip=bell((d.y-0.74)*24.0)+0.4*bell((d.y-0.85)*52.0);
    float vertical=bell((d.x+0.78)*32.0)+bell((d.x-0.84)*44.0);
    float side=bell((d.x+0.31)*16.0)*smoothstep(-0.44,0.2,d.y);
    return vec3(0.032,0.062,0.087)+vec3(0.5,0.83,1.0)*(strip*19.0+vertical*9.0)
          +vec3(1.0,0.64,0.29)*(15.0*pow(max(dot(r,L),0.0),28.0)+side*4.0)
          +vec3(0.10,0.16,0.23)*smoothstep(-0.15,0.26,d.y);
}
vec3 sweep(vec3 ro,vec3 rd,vec3 L){
    vec3 sky=vec3(0.009,0.021,0.039)*(0.17+0.83*bell(rd.y*7.0));
    float t=iPlane(ro,rd,vec3(0,1,0),1.035);
    if(t<=0.0||t>18.0)return sky;
    vec3 p=ro+t*rd;
    float grit=valueNoise(p.xz*180.0);
    float scuff=valueNoise(p.xz*vec2(12.0,240.0));
    vec2 g=abs(fract(p.xz*2.0+0.5)-0.5);
    float pix=clamp(2.6*t/iResolution.y,0.003,0.1);
    float line=1.0-smoothstep(0.0,pix,min(g.x,g.y));
    float ao=smoothstep(-0.012,0.125,ductStand3D(p));
    float shade=1.0;
    for(int i=1;i<21;i++){
        vec3 q=p+L*float(i)*0.065;
        shade*=0.76+0.24*smoothstep(-0.06,0.09,ductInterior3D(q));
    }
    vec3 c=vec3(0.014,0.027,0.042)*(0.38+0.44*grit+0.36*scuff+0.44*line);
    // Rough first-bounce image of the lit smoke. Sample near the
    // center plane along the reflected ray with increasing blur.
    vec3 r=rd*vec3(1,-1,1);
    if(r.z< -0.01 && p.z>0.0){
        vec3 q=p-r*(p.z/r.z);
        float scatter=0.0;
        for(int i=-2;i<=2;i++){
            vec2 v=q.xy+vec2(0.04*float(i),0.086*(grit-0.5)+0.05*(scuff-0.5));
            scatter+=sampleDyeSmooth(ductToUv(v)).r*(1.0-smoothstep(-0.1,0.04,ductFluidSDF(v)));
        }
        c+=vec3(0.012,0.024,0.034)*scatter*exp(-2.2*p.z);
    }
    c+=vec3(0.17,0.085,0.033)*bell((p.x+1.3)*1.2)*bell((p.z+1.1)*1.7)*(0.55+0.9*scuff);
    c*=0.08+0.92*ao;
    c*=0.18+0.82*shade;
    return mix(c,sky,smoothstep(3.8,12.0,length(p.xz)));
}
// Keep the simulation as the support of the medium. Unresolved folds
// use circular phase coordinates so the transported detail loops exactly.
float mist(vec3 p,bool coarse){
    float wall=max(ductInterior3D(p),-ductBaffleSDF(p.xy));
    if(wall>=0.0)return 0.0;
    vec3 dye=sampleDyeSmooth(ductToUv(p.xy));
    if(dye.r<0.001)return 0.0;
    vec2 st=ductChart(p.xy);
    float x=st.x-1.24978;
    float y=(st.y+0.3)/(1.0-BAFFLE_LEN/0.6*exp(-6.0*abs(x)))-0.3;
    float u=st.x-0.072*sign(x)*(1.0-exp(-6.0*abs(x)));
    float a=6.2831853*(u/2.94-float(iFrame)*SOLVER_DT*INLET_SPEED/2.94);
    vec2 ring=vec2(cos(a),sin(a));
    float eddy=smoothstep(-0.3,0.4,x);
    vec3 q=vec3(2.6*ring,8.0*y)+vec3(p.z*4.0,p.z*6.0,0.65*dye.y);
    float n=valueNoise(q);
    float z=p.z+(n-0.5)*0.18;
    float f=y+(n-0.5)*(0.18+0.26*eddy)+0.06*sin(12.0*z+2.0*a+3.0*dye.g);
    float base=dye.r*smoothstep(0.0,0.03,-wall)*bell(z*5.3);
    if(coarse)return 8.0*base;
    vec3 v=vec3(f*13.0,z*11.0,0.0)+vec3(ring.y,0.0,ring.x)*4.0;
    float fine=valueNoise(v)+0.46*valueNoise(v.yzx*2.1)+0.22*valueNoise(v.zxy*4.37)-0.84;
    float fold=f+0.123*fine;
    float sheets=bell(45.0*fold)+0.7*bell(55.0*(fold+0.125))+0.5*bell(80.0*(fold-0.115));
    return base*(0.055+13.0*sheets+1.75*smoothstep(0.02,0.39,fine));
}
float transmission(vec3 p,vec3 L){
    float tau=0.0;
    for(int i=0;i<6;i++){
        vec3 q=p+L*(0.045+0.09*float(i));
        tau+=0.09*mist(q,true)+2.0*(1.0-smoothstep(0.0,0.032,ductBaffle3D(q)));
    }
    return exp(-tau);
}
void scatterRay(vec3 p,vec3 rd,float len,vec3 L,float jitter,inout vec3 c,inout vec3 tr){
    float ds=max(0.009,len/92.0);
    float phase=12.56637*phaseDualHG(dot(rd,L),0.48,-0.24,0.65);
    for(int i=0;i<92;i++){
        float t=(float(i)+jitter)*ds;
        if(t>=len)break;
        vec3 q=p+rd*t;
        float rho=mist(q,false);
        if(rho>0.003){
            float lit=transmission(q,L);
            vec3 source=vec3(0.033,0.098,0.21)+mix(vec3(0.46,1.5,2.8),vec3(4.7,2.0,0.42),smoothstep(-0.39,0.51,q.y))*phase*lit;
            volumeStep(c,tr,vec3(rho),rho*source,ds);
        }
    }
}
vec3 metal(vec3 p,vec3 rd,float id,vec3 L){
    vec3 n=calcOpaqueNormal(p);
    float u=id<1.5?p.x+p.y:(p.x<0.0?p.x:p.y);
    float grain=valueNoise(vec2(u*490.0,(p.z+p.y)*23.0));
    vec3 base=id<1.5?vec3(0.64,0.215,0.047):vec3(0.38,0.46,0.55);
    if(id>3.0)base=vec3(0.054,0.062,0.072);
    if(id<1.5){
        // Vane-local machining. All recesses are shading detail only.
        float radius=dot(p.xy-DUCT_BEND_CENTER,vec2(0.70710678,-0.70710678));
        vec2 local=vec2(radius-0.946,abs(p.z)-0.205);
        float ring=length(local);
        float grainV=valueNoise(vec2(radius*450.0,p.z*26.0));
        base*=mix(0.24,1.0,smoothstep(0.0,0.16,0.996-radius));
        base*=0.51+0.86*grainV;
        base*=1.0-0.73*bell((radius-0.898)*230.0);
        if(BAFFLE_LEN>0.11 && ring<0.042){
            vec3 radial=vec3(local.x*0.7071,-local.x*0.7071,local.y*sign(p.z));
            n=normalize(n+radial*(22.0-46.0*smoothstep(0.029,0.039,ring)));
            base=vec3(0.48,0.54,0.58)*(1.0-0.96*bell((ring-0.035)*310.0));
            if(max(abs(local.x),dot(abs(local),vec2(0.5,0.866)))<0.014)base*=0.018;
        }
    }
    // Lathe cuts and an inset copper index on the collars.
    if(id>1.5 && id<2.5){
        float axis=abs(u)-0.82;
        float groove=bell((abs(axis)-0.013)*410.0);
        base=mix(base,vec3(0.84,0.29,0.055),bell(axis*182.0));
        base*=1.0-0.88*groove;
        n=normalize(n+vec3(0.0,0.04,0.02)*(grain-0.5));
    }
    vec3 r=reflect(rd,n);
    vec3 env=cards(r,p,L);
    return base*(0.72+0.56*grain)*(0.045+env*0.55+0.38*max(dot(n,L),0.0))
           +specularGGX(n,-rd,L,0.32,base);
}
vec3 traceDuct(vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 target=mix(vec3(-0.02,-0.04,0.0),vec3(0.32,-0.22,0.0),clamp(CAM_ZOOM-1.0,0.0,1.0));
    vec3 ro=target+2.65/CAM_ZOOM*vec3(cos(CAM_PITCH)*sin(CAM_ANGLE),sin(CAM_PITCH),cos(CAM_PITCH)*cos(CAM_ANGLE));
    vec3 rd=cameraRay(cameraMatrix(ro,target,0.0),uv,1.85);
    vec3 L=normalize(vec3(cos(LIGHT_ELEV)*cos(LIGHT_ANGLE),sin(LIGHT_ELEV),cos(LIGHT_ELEV)*sin(LIGHT_ANGLE)));
    vec2 box=iBox(ro-vec3(0,-0.06,0),rd,vec3(0.94,0.99,0.42));
    if(box.y<0.0)return sweep(ro,rd,L);
    vec3 p=ro+rd*max(0.0,box.x);
    vec3 c=vec3(0),tr=vec3(1);
    bool glass=ductGlass3D(p)<0.0;
    float jitter=interleavedGradientNoise(floor(fragCoord*2.0),0);
    // Trace consecutive glass boundaries. Only follow reflected paths on
    // total internal reflection, approximate other reflections with cards.
    for(int j=0;j<9;j++){
        float t=0.0,id=-1.0;
        vec3 q=p;
        for(int i=0;i<76;i++){
            q=p+t*rd;
            if(any(greaterThan(abs(q-vec3(0,-0.06,0)),vec3(0.95,1.0,0.43))))break;
            vec2 h=mapOpaque(q);
            float g=ductGlass3D(q)*(glass?-1.0:1.0);
            if(h.x<0.00045){id=h.y;break;}
            if(g<0.00045){id=0.0;break;}
            t+=min(g,h.x)*0.94;
        }
        if(glass)tr*=exp(-vec3(2.4,0.54,0.33)*t);
        else scatterRay(p,rd,t,L,jitter,c,tr);
        if(id<0.0)return c+tr*sweep(j==0?ro:p,rd,L);
        if(id>0.5)return c+tr*metal(q,rd,id,L);
        vec3 n=calcGlassNormal(q);
        if(dot(n,rd)>0.0)n=-n;
        vec3 r=reflect(rd,n);
        vec3 b=refract(rd,n,glass?1.49:1.0/1.49);
        if(dot(b,b)<0.1){
            rd=r;
        }else{
            float F=fresnelSchlick(max(0.0,-dot(rd,n)),vec3(0.039)).x;
            c+=tr*F*cards(r,q,L);
            tr*=1.0-F;
            rd=b;
            glass=!glass;
            n=-n;
        }
        p=q+0.0012*n;
    }
    return c+tr*cards(rd,p,L)*0.25;
}

vec3 render3D(vec2 fragCoord){
    vec2 d=vec2(0.375,0.125);
    vec3 sum=vec3(0.0);
    for(int k=0;k<4;k++){
        sum+=traceDuct(fragCoord+d);
        d=vec2(-d.y,d.x);
    }
    return sum*0.25;
}
// --------------------------------------------------------------------------- 2D Diagnostic Modes

vec2 fitSquareUv(vec2 fragCoord, out bool inside) {
    vec2 res = iResolution.xy;
    float side = min(res.x, res.y) * 0.92;
    vec2 origin = 0.5 * (res - vec2(side));
    vec2 uv = (fragCoord - origin) / side;
    inside = all(greaterThanEqual(uv, vec2(0.0))) && all(lessThanEqual(uv, vec2(1.0)));
    return uv;
}

vec3 shadeSolidMask(vec2 uv, float sdf) {
    float wall = 1.0 - smoothstep(-0.02, 0.0, sdf);
    float rim = 1.0 - smoothstep(0.0, 0.015, abs(sdf));
    vec3 solidCol = mix(vec3(0.08, 0.095, 0.115), vec3(0.18, 0.21, 0.25), rim);
    return mix(solidCol, vec3(0.02), wall);
}

vec3 renderDensity2D(vec2 fragCoord) {
    bool inside;
    vec2 uv = fitSquareUv(fragCoord, inside);
    if (!inside) return vec3(0.03, 0.036, 0.045);

    vec2 p = uvToDuct(uv);
    float sdf = ductFluidSDF(p);
    if (sdf >= 0.0) return shadeSolidMask(uv, sdf);

    vec3 dye = sampleDyeSmooth(uv);
    float rho = clamp(dye.r, 0.0, 1.3);
    vec3 smokeCol = mix(vec3(0.025, 0.035, 0.05), vec3(0.18, 0.52, 0.68), smoothstep(0.0, 0.45, rho));
    smokeCol = mix(smokeCol, vec3(0.96, 0.92, 0.84), smoothstep(0.42, 1.05, rho));
    return smokeCol;
}

vec3 renderVelocity2D(vec2 fragCoord) {
    bool inside;
    vec2 uv = fitSquareUv(fragCoord, inside);
    if (!inside) return vec3(0.03, 0.036, 0.045);

    vec2 p = uvToDuct(uv);
    float sdf = ductFluidSDF(p);
    if (sdf >= 0.0) return shadeSolidMask(uv, sdf);

    vec2 v = sampleVelCenter(uv);
    float speed = length(v);
    float ang = atan(v.y, v.x);
    vec3 dirHue = 0.5 + 0.5 * cos(ang + vec3(0.0, 2.094, 4.188));
    vec3 col = mix(vec3(0.04, 0.05, 0.07), dirHue * (0.35 + 0.85 * clamp(speed * 1.1, 0.0, 1.2)), smoothstep(0.01, 0.25, speed));

    // Overlay clean directional velocity arrows on a 24x24 lattice
    vec2 cell = uv * 24.0;
    vec2 cellCenterUv = (floor(cell) + 0.5) / 24.0;
    if (ductFluidSDF(uvToDuct(cellCenterUv)) < -0.02) {
        vec2 vc = sampleVelCenter(cellCenterUv);
        float sp = length(vc);
        if (sp > 0.02) {
            vec2 dir = vc / sp;
            vec2 local = fract(cell) - 0.5;
            float len = clamp(sp * 0.32, 0.12, 0.38);
            float dArrow = sdSegment(local, -dir * len, dir * len) - 0.035;
            float tip = length(local - dir * len) - 0.07;
            float mask = 1.0 - smoothstep(0.0, 0.04, min(dArrow, tip));
            col = mix(col, vec3(0.98, 0.97, 0.92), 0.75 * mask);
        }
    }
    return col;
}

vec3 divergingMap(float val, float scale) {
    float t = clamp(val / scale, -1.0, 1.0);
    return t >= 0.0
        ? mix(vec3(0.04, 0.05, 0.065), vec3(0.96, 0.34, 0.14), t)
        : mix(vec3(0.04, 0.05, 0.065), vec3(0.14, 0.62, 0.96), -t);
}

vec3 renderDiagnostics2D(vec2 fragCoord) {
    // 2x2 aspect-preserving diagnostic grid:
    //   Top-Left: Pre-projection divergence   | Top-Right: Post-projection divergence
    //   Bottom-Left: Pressure field p         | Bottom-Right: Pressure residual |r|
    vec2 res = iResolution.xy;
    vec2 halfRes = 0.5 * res;
    int qx = fragCoord.x < halfRes.x ? 0 : 1;
    int qy = fragCoord.y < halfRes.y ? 0 : 1;
    vec2 qLocal = fragCoord - vec2(float(qx), float(qy)) * halfRes;
    float side = min(halfRes.x, halfRes.y) * 0.90;
    vec2 qOrigin = 0.5 * (halfRes - vec2(side));
    vec2 uv = (qLocal - qOrigin) / side;

    if (min(qLocal.x, halfRes.x - qLocal.x) < 1.5 || min(qLocal.y, halfRes.y - qLocal.y) < 1.5) {
        return vec3(0.20, 0.24, 0.28);
    }
    if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
        return vec3(0.025, 0.03, 0.04);
    }

    vec2 p = uvToDuct(uv);
    float sdf = ductFluidSDF(p);
    if (sdf >= 0.0) return vec3(0.09, 0.105, 0.125);

    vec4 diag = sampleDiagNearest(uv);
    // Subtle cell grid cue tied to GRID_SIZE and SOLVER_MODE indicator bar
    vec2 cellEdge = abs(fract(uv * max(GRID_SIZE, 64.0)) - 0.5);
    float gridCue = smoothstep(0.46, 0.5, max(cellEdge.x, cellEdge.y)) * 0.06;

    if (qx == 0 && qy == 1) {
        return divergingMap(diag.b, 3.5) + gridCue;
    } else if (qx == 1 && qy == 1) {
        return divergingMap(diag.a, 3.5) + gridCue;
    } else if (qx == 0 && qy == 0) {
        float contour = 0.85 + 0.15 * cos(diag.r * 90.0);
        return divergingMap(diag.r, 0.14) * contour + gridCue;
    } else {
        float logRes = clamp((log2(max(abs(diag.g), 1e-6)) + 10.5) / 11.5, 0.0, 1.0);
        vec3 resCol = mix(vec3(0.03, 0.16, 0.18), vec3(0.98, 0.68, 0.14), logRes);
        return mix(resCol, vec3(0.95, 0.95, 0.95), 0.03 * SOLVER_MODE) + gridCue;
    }
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
#if DEBUG_MODE == 2
    vec3 col = linearToSrgb(renderDensity2D(fragCoord));
#elif DEBUG_MODE == 3
    vec3 col = linearToSrgb(renderVelocity2D(fragCoord));
#elif DEBUG_MODE == 5
    vec3 col = linearToSrgb(renderDiagnostics2D(fragCoord));
#else
    vec3 col = render3D(fragCoord);
    float exposure = 1.15 + 0.001 * clamp(SOLVER_MODE, 0.0, 1.0);
    col = linearToSrgb(tonemapAgX(col * exposure)) + ditherTPDF(fragCoord, iFrame);
#endif
    fragColor = vec4(col, 1.0);
}
