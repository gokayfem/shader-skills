// New baseline — one pulse travelling around twelve rays.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float n = 12.0;
    float id = domPolarId(p,n);
    vec2 q = domPolar(p,n);
    float pulse = pow(0.5+0.5*cos(TAU*(id/n-iTime/3.0)),6.0);
    float d = length(q-vec2(clamp(q.x,0.26,0.59+0.24*pulse),0.0))-0.051;
    vec3 ink = mix(vec3(0.09,0.56,0.67),vec3(1.0,0.79,0.37),pulse);
    fragColor = vec4(mix(ink,vec3(0.02,0.06,0.11),smoothstep(-0.004,0.004,d)),1.0);
}
