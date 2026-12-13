// New baseline — normalized linear light, from 1000 K to 15000 K.
// A moving sample below the continuous strip isolates one temperature.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float t = 0.5 - 0.5*cos(TAU*fract(iTime/3.0));
    float x = clamp(p.x/2.9 + 0.5,0.0,1.0);
    float w = 2.0 / iResolution.y;
    float bar = 1.0-smoothstep(0.0,w,max(abs(p.x)-1.45,abs(p.y-0.14)-0.22));
    float dotMask = 1.0-smoothstep(0.12,0.12+w,length(p-vec2(2.9*(t-0.5),-0.27)));
    vec3 col = mix(vec3(0.007), blackbody(1000.0+14000.0*x),bar);
    col = mix(col, blackbody(1000.0+14000.0*t),dotMask);
    fragColor = vec4(linearToSrgb(col),1.0);
}
