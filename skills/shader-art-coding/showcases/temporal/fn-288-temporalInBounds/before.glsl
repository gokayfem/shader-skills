// New baseline — cyan accepts history, orange requires a fresh sample.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    float t = 6.2831853 * fract(iTime / 3.0);
    vec2 camera = vec2(0.23,0.15) * vec2(sin(t),cos(t));
    vec2 oldCamera = vec2(0.23,0.15) * vec2(sin(t-1.0),cos(t-1.0));
    vec2 previousUV = uv + camera - oldCamera;
    bool valid = temporalInBounds(previousUV);
    vec2 cell = abs(fract((uv+camera)*vec2(16.0,9.0))-0.5);
    float dots = 1.0-smoothstep(0.07,0.10,length(cell));
    vec3 color = valid ? vec3(0.04,0.38,0.46) : vec3(0.93,0.32,0.08);
    fragColor = vec4(color + 0.4*dots,1.0);
}
