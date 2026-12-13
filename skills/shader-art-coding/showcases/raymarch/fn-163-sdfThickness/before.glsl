// New baseline — three wax tablets with increasing wall depth.
vec2 map(vec3 p){
    float i=clamp(floor(p.x+0.5),-1.0,1.0);
    p.x-=i;
    float depth=0.28+0.2*i;
    p.z+=depth*0.5;
    vec3 q=abs(p)-vec3(0.36,0.57,depth*0.5)+0.035;
    return vec2(length(max(q,0.0))+min(max(q.x,max(q.y,q.z)),0.0)-0.035,1.0);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 ro=vec3(uv,2.0),rd=vec3(0,0,-1);
    vec3 hit=raymarch(ro,rd,1.9,3.0,1.0);
    vec3 col=vec3(0.018,0.03,0.05);
    if(hit.x>0.0){
        vec3 p=ro+rd*hit.x,n=calcNormal(p,0.001);
        float thickness=sdfThickness(p,n,0.32);
        float x=1.1*sin(6.2831853*iTime/3.0);
        float light=0.5+3.0*exp(-2.0*dot(uv-vec2(x,0),uv-vec2(x,0)));
        col=vec3(0.13,0.055,0.024)*(0.8+0.5*n.y)+vec3(1,0.4,0.08)*light*(1.0-thickness);
    }
    fragColor=vec4(linearToSrgb(tonemapAgX(col)),1);
}
