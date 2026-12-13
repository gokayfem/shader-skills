// New baseline — one capsule folded into the rays of a poppy stigma.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec2 q = domPolar(p, 12.0);
    float tip = 0.65 + 0.09*cos(TAU*iTime/3.0);
    q.x -= clamp(q.x,0.12,tip);
    float mask = 1.0-smoothstep(0.055,0.055+2.0/iResolution.y,length(q));
    fragColor = vec4(mix(vec3(0.08,0.04,0.13),vec3(1.0,0.76,0.28),mask),1.0);
}
