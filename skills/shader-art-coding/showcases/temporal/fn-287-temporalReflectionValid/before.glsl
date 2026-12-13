// New baseline. Cyan is virtual-hit tracking, amber is surface tracking.
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float phase=6.2831853*fract(iTime/3.0);
    vec3 eye=vec3(.4*sin(phase),1.,0.);
    vec3 prior=vec3(.4*sin(phase-.31),1.,0.);
    vec3 ray=normalize(vec3(uv.x,uv.y-1.1,2.));
    vec3 hit=eye-ray/ray.y;
    float a=6.*hit.z-phase;
    float curvature=.36*abs(sin(a));
    vec3 n=normalize(vec3(0.,1.,-.06*cos(a)));
    vec3 r=reflect(ray,n);
    float len=max(0.,(8.-hit.z)/r.z);
    bool valid=temporalReflectionValid(curvature,len,.2);
    vec3 anchor=hit;
    if(valid) anchor=temporalVirtualReflectionHit(eye,hit,len);
    vec3 oldHit=prior+(anchor-prior)/(1.-anchor.y);
    vec3 oldRay=reflect(normalize(oldHit-prior),n);
    float x=oldHit.x+oldRay.x*(8.-oldHit.z)/oldRay.z;
    float band=1.-smoothstep(.15,.21,abs(mod(x+1.,2.)-1.));
    vec3 tint=valid?vec3(.12,.82,.91):vec3(1.,.52,.14);
    fragColor=vec4(tint*(.22+.78*band*step(.001,len)),1.);
}
