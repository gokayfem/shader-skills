// New baseline — a receiver below a moving triangular emitter.
// @render time=0.35
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float h = 0.43 + 0.31 * sin(2.0 * PI * iTime / 3.0);
    vec3 a = vec3(-0.98,-0.58,h), b = vec3(0.98,-0.58,h), c = vec3(0.0,0.82,h);
    float omega = triangleSolidAngle(vec3(uv,0.0), a,b,c);
    float fraction = omega / (2.0 * PI);
    float edge = udTriangle(vec3(uv,h),a,b,c);
    vec3 col = mix(vec3(0.006,0.012,0.03),vec3(1.0,0.32,0.038),fraction);
    col += vec3(0.5) * (1.0-smoothstep(0.0,0.008,edge)) * step(0.00001,edge);
    fragColor = vec4(linearToSrgb(col),1.0);
}
