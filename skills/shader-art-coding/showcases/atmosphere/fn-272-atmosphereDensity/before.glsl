// New baseline • vertical air column, 0–50 km.
// Cyan molecular air, amber aerosols and violet ozone. The scan marks altitude.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    float h = 50.0 * uv.y;
    vec3 d = atmosphereDensity(h);
    vec3 c = vec3(0.005,0.009,0.023);
    c += d.x * vec3(0.03,0.5,0.85) + d.y * vec3(1.0,0.4,0.01)
       + d.z * vec3(0.31,0.06,0.67);
    float scan = 25.0 - 24.8*cos(6.2831853*iTime/3.0);
    c += exp(-abs(h-scan)*9.0)*(0.2+d);
    fragColor = vec4(linearToSrgb(min(c,vec3(1.0))),1.0);
}
