// New baseline • A sliding shutter against a distant sill and sky.
// Red = history rejected, cool = accepted. DEBUG_MODE 1 forces stale history.
// @render time=0.15
#define DEBUG_MODE 0
vec4 shutter(vec2 p,float t){
    if(abs(p.x-.86*sin(t))<.245 && abs(p.y)<.72)
        return vec4(.04,.38,.44,2.);
    if(p.y<-.18) return vec4(.03,.08,.16,7.);
    return vec4(.36,.67,.85,-1.);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float t=6.2831853*iTime/3.;
    vec4 now=shutter(p,t),old=shutter(p,t-.23);
    bool valid=temporalDepthValid(now.a,old.a,.01,.002);
    vec3 c=valid?mix(now.rgb,old.rgb,.5):mix(now.rgb,vec3(1.,.085,.01),.84);
    if(DEBUG_MODE==1)c=mix(now.rgb,old.rgb,.5);
    fragColor=vec4(c,1.);
}
