// New baseline — a rocking, round-ended matte rod. Only hemisphere fill.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    mat2 pose=rot2(0.55*sin(6.2831853*iTime/3.0));
    vec2 q=transpose(pose)*uv;
    q.x-=clamp(q.x,-0.86,0.86);
    q/=0.43;
    vec3 n=vec3(pose*q,sqrt(max(0.0,1.0-dot(q,q))));
    vec3 skyColor=vec3(0.08,0.54,1.0);
    vec3 groundColor=vec3(0.95,0.18,0.03);
    vec3 fill=hemisphereLight(n,skyColor,groundColor);
    float coverage=1.0-smoothstep(0.995,1.005,length(q));
    fragColor=vec4(linearToSrgb(mix(vec3(0.018),fill,coverage)),1.0);
}
