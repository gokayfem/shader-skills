// New baseline — a thin ribbon of mist, illuminated from both sides.
// @render time=0.0
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float a = TAU * fract(iTime / 3.0);
    vec3 ray = normalize(vec3(uv, -1.4));
    vec3 light = normalize(vec3(1.1 * cos(a), 0.25 * sin(a), -1.4));
    float mu = dot(ray, light);
    float forward = phaseDualHG(mu, 0.76, -0.48, 0.68);
    float back = phaseDualHG(-mu, 0.76, -0.48, 0.68);
    float h = uv.y - 0.14 * sin(3.2 * uv.x + a);
    float mist = exp(-7.0*h*h) * (0.55 + 0.8 * fbm(uv*4.0, 5));
    vec3 c = vec3(0.006,0.012,0.025) + max(0.0,mist) *
        (vec3(2.0,1.1,0.38)*forward + vec3(0.6,2.0,4.0)*back);
    fragColor = vec4(linearToSrgb(tonemapAgX(c)),1.0);
}
