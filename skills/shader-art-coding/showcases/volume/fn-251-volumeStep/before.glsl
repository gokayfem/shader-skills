// New baseline — a glowing slab with a clear red channel.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float ds = (1.0 + 0.48 * sin(2.0943951 * iTime)) / 24.0;
    vec3 L = vec3(0.0), T = vec3(1.0);
    for (int i = 0; i < 24; ++i) {
        vec3 p = vec3(uv, (float(i) - 11.5) * ds);
        float rho = exp(-dot(p,p)*2.5);
        volumeStep(L, T, rho * vec3(0.0,1.0,4.0), rho * vec3(0.95,0.6,0.27), ds);
    }
    fragColor = vec4(linearToSrgb(L + T * vec3(0.01,0.04,0.12)),1.0);
}
