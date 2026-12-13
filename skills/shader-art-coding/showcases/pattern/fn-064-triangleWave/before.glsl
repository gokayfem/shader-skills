// New baseline — each axis integrates a separate shrinking stripe pattern.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float t = 6.2831853 * fract(iTime / 3.0);
    vec2 p = vec2(uv.x + uv.y, uv.x - uv.y) * exp2(5.0 + 3.5*uv.y)
           + 3.0 * vec2(cos(t),sin(t));
    vec2 w = max(fwidth(p),vec2(0.0001));
    vec2 bars = 0.5 + 0.5*(triangleWave(p + 0.5*w) - triangleWave(p - 0.5*w))/w;
    fragColor = vec4(vec3(0.04,0.08,0.12) + bars.x*vec3(0.0,0.53,0.63)
                   + bars.y*vec3(0.93,0.32,0.09),1.0);
}
