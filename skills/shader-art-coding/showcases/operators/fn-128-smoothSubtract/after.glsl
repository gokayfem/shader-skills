// "Siphon" | Octopus at the aquarium glass
// @render time=0.34
#define DEBUG_MODE 0 // 2 surface normals, 5 sucker mask
#define AA 3
const float pitch=.677;
const float fillet=.055;
float phase;

vec3 spine(float x){
    return vec3(x,.082*sin(1.7*x+phase)+.14*cos(1.9*x),-.205*x*x);
}
vec3 localArm(vec3 p){
    p.xy=rot2(-.335)*p.xy;
    return p-vec3(0,spine(p.x).yz);
}
float twist(float x){return .28*sin(1.65*x+.48*sin(phase))+.18;}
float flesh(vec3 u){
    float a=atan(u.y,abs(u.z)+.00001)+twist(u.x);
    float folds=.006*cos(17.*a+2.*sin(6.*u.x))+.0025*cos(35.*a+sin(12.*u.x));
    return length(u.yz)-.556+.056*u.x+folds;
}
// The swelling skirt and outer sealing ring share a moving local axis.
float anatomy(vec3 p,out vec3 q,out vec3 state){
    vec3 u=localArm(p);
    float body=flesh(u);
    if(body>.68){q=vec3(1);state=vec3(0);return body-.46;}
    float best=10.;
    for(int j=0;j<2;j++){
        float side=float(j)*2.-1.;
        float start=floor(u.x/pitch-.21*side)+.21*side;
        for(int i=0;i<2;i++){
            float x=pitch*(start+float(i));
            float wave=.5+.5*cos(phase-3.7*x+side);
            float tilt=side*.505+twist(x)+.075*sin(x*9.+phase+side);
            float lean=.18*x+.095*sin(7.*x+side+phase);
            vec3 v=vec3(u.x-x,u.yz+spine(u.x).yz-spine(x).yz);
            v.yz=rot2(tilt)*v.yz;
            v.z-=.69-.056*x+.047*wave;
            v.xz=rot2(lean)*v.xz;
            float size=.96+.043*cos(x*5.+side)-.095*clamp(x,0.,2.);
            v/=size;
            float r=length(v.xy);
            float a=atan(v.y, v.x == 0. ? .000001 : v.x);
            float flutes=.004*sin(13.*a+x)+.007*sin(5.*a+side)+.005*sin(3.*a+wave);
            float radial=r+flutes*smoothstep(.08,.245,r);
            float skirt=length(vec2(radial,(v.z+.105)*1.21))-.24;
            float pad=length(vec2(radial,1.95*(v.z-.012)))-.282;
            float lip=length(vec2(radial-.244,v.z-.071))-.045;
            float tissue=smin(smin(.51*pad,lip,.029),.82*skirt,.056);
            // Broad concavity followed by a narrower muscular aperture.
            float bowl=length(v-vec3(0,0,.245))-(.212+.068*wave);
            float d=smoothSubtract(tissue,bowl,fillet);
            float throat=length(vec2(r,min(v.z+.09,0.)))-(.036+.043*wave);
            d=smoothSubtract(d,throat,.028);
            if(d*size<best){best=d*size;q=v;state=vec3(wave,tilt,lean);}
        }
    }
    return smin(body,best,.113);
}
float scene(vec3 p){vec3 q,s;return .66*anatomy(p,q,s);}
vec3 normalAt(vec3 p){
    vec2 e=vec2(.00055,0);
    return normalize(vec3(scene(p+e.xyy)-scene(p-e.xyy),scene(p+e.yxy)-scene(p-e.yxy),scene(p+e.yyx)-scene(p-e.yyx)));
}
float visibility(vec3 p,vec3 l){
    float s=1.,t=.006;
    for(int i=0;i<34;i++){
        float d=scene(p+l*t);
        s=min(s,6.*d/t);
        t+=max(d,.003);
        if(s<.005||t>1.)break;
    }
    return clamp(s,0.,1.);
}
// Defocused suspended plankton at different depths.
vec3 water(vec2 uv){
    float sky=smoothstep(-1.65,1.55,uv.y-.34*uv.x);
    vec2 v=uv+.035*vec2(sin(phase),cos(phase));
    float glow=.4+valueNoise(v*2.4)+.26*valueNoise(v*6.);
    vec3 c=vec3(.006,.052,.083)*(.22+sky*sky*4.)*glow;
    for(int i=0;i<5;i++){
        vec2 grid=(uv+.018*vec2(cos(phase+float(i)),sin(phase)))*(3.+float(i)*2.1)+float(i)*7.;
        vec3 h=hash33(vec3(floor(grid),i));
        float d=length(fract(grid)-.22-.56*h.xy);
        c+=vec3(.16,.5,.56)*smoothstep(.855,1.,h.z)*(1.-smoothstep(.025,.218-.034*float(i),d))*(.05+.24*sky);
    }
    return c;
}
vec3 gradientSkin(vec3 u){
    vec2 e=vec2(.002,0.);
    return vec3(valueNoise(u+e.xyy),valueNoise(u+e.yxy),valueNoise(u+e.yyx))-valueNoise(u);
}
vec3 shot(vec2 uv,vec2 lens){
    vec3 eye=vec3(.12,.218,4.);
    vec3 rd=normalize(vec3(uv,-3.82));
    // Thin lens focused on the nearer two mouths.
    vec3 focus=eye-rd*(3.26/rd.z);
    eye.xy+=lens*.056;
    rd=normalize(focus-eye);
    float t=2.94;
    for(int i=0;i<218;i++){
        float d=scene(eye+t*rd);
        if(d<.00014||t>6.)break;
        t+=d;
    }
    vec3 p=eye+t*rd,q,s;
    if(t>6.||anatomy(p,q,s)>.003)return water(uv);
    vec3 n=normalAt(p),u=localArm(p);
    float r=length(q.xy),a=atan(q.y, q.x == 0. ? .000001 : q.x);
    float rim=smoothstep(-.176,.055,q.z)*(1.-smoothstep(.276,.307,r));
    float disc=smoothstep(-.045,.044,q.z)*(1.-smoothstep(.262,.284,r));
    float throat=1.-smoothstep(.04+.043*s.x,.09+.043*s.x,r);
    // Pigment islands of different sizes beneath the clear epithelium.
    u.yz=rot2(twist(u.x))*u.yz;
    float fine=valueNoise(u*156.);
    float small=valueNoise(u*66.+.45*fine);
    float cells=valueNoise(u*23.+.64*small);
    float marble=.52*valueNoise(u*5.+cells*.5)+.31*cells+.17*small;
    vec3 skin=mix(vec3(.12,.004,.014),vec3(.94,.135,.042),smoothstep(.3,.69,marble));
    skin=mix(skin,vec3(1.,.53,.25),smoothstep(.62,.795,marble+.09*fine));
    skin*=.67+.44*smoothstep(.26,.46,small)+.22*(fine-.5);
    float striae=42.*a+1.4*sin(6.*a)+.6*sin(13.*a)+7.*r;
    float band=smoothstep(.076,.154,r)*(1.-smoothstep(.203,.248,r))*disc;
    float ridge=.5+.5*cos(striae);
    vec3 pearl=mix(vec3(.77,.19,.117),vec3(1.,.714,.481),disc);
    pearl*=1.-band*.31*ridge-.2*throat;
    // The lower chamber is unpigmented, occluded mucosa.
    float recess=throat*(1.-smoothstep(-.01,.065,q.z));
    vec3 albedo=mix(mix(skin,pearl,rim),vec3(.085,.009,.015),recess);
    // Shallow circular folds where the seal meets the radial muscle.
    float lipBand=smoothstep(.181,.215,r)*(1.-smoothstep(.245,.276,r))*disc;
    float rolls=450.*(r+.004*sin(5.*a)+.002*sin(9.*a));
    albedo*=1.-.095*lipBand*(.5+.5*cos(rolls));
    vec3 tangent=vec3(-sin(a),cos(a),0.);
    vec3 radial=vec3(cos(a),sin(a),0.);
    radial.xz=rot2(-s.z)*radial.xz;
    radial.yz=rot2(-s.y)*radial.yz;
    radial.xy=rot2(.335)*radial.xy;
    tangent.xz=rot2(-s.z)*tangent.xz;
    tangent.yz=rot2(-s.y)*tangent.yz;
    tangent.xy=rot2(.335)*tangent.xy;
    vec3 perturb=gradientSkin(u*52.)*35.+gradientSkin(u*128.)*18.;
    perturb.xy=rot2(.335)*perturb.xy;
    vec3 m=normalize(n+perturb*(1.-.79*disc)+.084*band*sin(striae)*tangent+.052*lipBand*sin(rolls)*radial);
    vec3 l=normalize(vec3(-.78,.71,.225));
    float sh=visibility(p+.002*n,l);
    float ao=clamp(.05+scene(p+n*.058)*18.+scene(p+n*.17)*4.6,.05,1.);
    ao*=1.-.84*throat*smoothstep(-.035,.139,.073-q.z);
    float nl=dot(m,l);
    vec3 wrap=clamp((nl+vec3(.55,.32,.22))/vec3(1.55,1.32,1.22),0.,1.);
    vec3 color=albedo*(vec3(.135,.179,.24)*ao+vec3(3.8,3.36,2.85)*wrap*mix(vec3(.16,.054,.036)*ao,vec3(1.),sh));
    vec3 refl=reflect(rd,m);
    float fres=.034+.66*pow(1.-clamp(dot(-rd,m),0.,1.),4.);
    float key=max(0.,dot(refl,l));
    vec3 edge=normalize(vec3(.46,-.81,-.49));
    color+=vec3(.1,.56,.78)*max(0.,dot(m,edge))*ao*(albedo+.25);
    color+=fres*(vec3(1.,.97,.88)*(145.*pow(key,164.)+9.*pow(key,19.))*sh+
      ao*(vec3(.43,.81,1.)*(8.*pow(max(0.,dot(refl,edge)),28.)+2.*pow(max(0.,refl.y),4.))));
    if(DEBUG_MODE==2)return .5+.5*m;
    if(DEBUG_MODE==5)return vec3(rim,disc,band);
    // Reflection of the surface ribbon on the hydrated cuticle.
    vec3 strip=normalize(vec3(.52,.77,.36));
    float line=dot(refl-strip,normalize(vec3(.1,.28,-.84)));
    color+=vec3(.64,.92,1.)*fres*ao*exp(-148.*line*line)*pow(max(dot(refl,strip),0.),8.)*12.;
    color*=1.-.74*recess;
    color+=vec3(.031,.003,.002)*recess*(.46+.42*cos(a+1.))*smoothstep(.01,.086,r);
    return mix(color,water(uv),smoothstep(3.4,5.3,t)*.75);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*mod(iTime,3.)/3.;
    vec3 c=vec3(0.);
    for(int j=0;j<AA;j++)for(int i=0;i<AA;i++){
        vec2 uv=(2.*(fragCoord+(vec2(i,j)+.5)/float(AA)-.5)-iResolution.xy)/iResolution.y;
        vec2 lens=mod(vec2(i+j,i-j),float(AA));
        lens=rot2(.68)*((lens+.5)/float(AA)-.5);
        c+=tonemapAgX(shot(uv,lens)*1.16/(1.+.14*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(c/float(AA*AA))+ditherTPDF(fragCoord,0),1.);
}
