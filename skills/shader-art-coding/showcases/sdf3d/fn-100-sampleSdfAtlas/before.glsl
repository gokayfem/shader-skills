// New baseline • a moving section through a sea nettle bell.
// Bind the 1024 x 1024 R16F bake with LINEAR filtering for hardware sampling.
#define DEBUG_MODE 0
const vec3 LO=vec3(-1.1,-.3,-1.1), HI=vec3(1.1,1.,1.1);
const vec3 GRID=vec3(128.,96.,128.);
// Begin bake
float bell(vec3 p){
    float r=length(p.xz), a=atan(p.z,p.x+1e-6);
    float lobe=cos(16.*a);
    float rim=.052*lobe+.015*cos(32.*a)+.018*sin(5.*a);
    float shell=length(vec2(r*(1.+.014*lobe*r),p.y*1.22))-.91;
    return max(abs(shell)-(.054+.082*max(p.y,0.)),rim-p.y)*.74;
}
// End bake
float field(vec3 p){
    if(textureSize(iChannel0,0).x==1024)
        return sampleSdfAtlas(iChannel0,p,LO,HI,GRID,8.);
    // Unbound gallery preview evaluates the source of the bake.
    return bell(p);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 p=vec3(uv*.77+vec2(0.,.35),.89*sin(fract(iTime/3.)*6.2831853+.33));
    float d=field(p);
    vec3 c=mix(vec3(.035,.12,.17),vec3(.96,.49,.15),1.-smoothstep(-.003,.003,d));
    c+=.08*cos(100.*d)*exp(-5.*abs(d))+.62*exp(-390.*abs(d));
    fragColor=vec4(c,1.);
}
