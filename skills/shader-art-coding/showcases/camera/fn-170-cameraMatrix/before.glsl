// New baseline — a banked view through four fixed rectangular gates.
// @render time=0.45
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float phase = TAU * fract(iTime / 3.0);
    vec3 ro = vec3(0.65 * sin(phase), 0.28 * cos(phase), 3.0);
    vec3 ta = vec3(0.0, 0.0, -2.0);
    float roll = 0.32 * sin(phase + 0.4);
    mat3 cam = cameraMatrix(ro, ta, roll);
    vec3 ray = normalize(cam * vec3(uv, 1.8));
    vec3 col = vec3(0.026, 0.063, 0.11);
    for (int i = 3; i >= 0; --i) {
        float t = (-1.7 * float(i) - ro.z) / ray.z;
        vec2 q = ro.xy + t * ray.xy;
        vec2 d = abs(q) - vec2(1.65, 1.06);
        float edge = abs(max(d.x, d.y));
        float gate = 1.0 - smoothstep(0.045, 0.045 + 2.0*t/iResolution.y, edge);
        vec3 paint = q.y > 1.0 ? vec3(1.0,0.51,0.13) : vec3(0.3,0.87,0.94);
        col = mix(col, paint / (1.0 + float(i)*0.35), gate);
    }
    fragColor = vec4(col, 1.0);
}
