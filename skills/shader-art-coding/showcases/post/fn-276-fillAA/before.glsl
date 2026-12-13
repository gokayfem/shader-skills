// New baseline — coverage of a moving, punched ticket.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float t = 6.2831853 * iTime / 3.0;
    p.x -= 0.24 * sin(t);
    float a = 0.22 * cos(t);
    p = mat2(cos(a), sin(a), -sin(a), cos(a)) * p;
    float ticket = sdBox(p, vec2(0.82, 0.41)) - 0.06;
    float notch = length(vec2(abs(p.x)-0.88,p.y)) - 0.13;
    float hole = length(p) - 0.24;
    float d = max(ticket, -min(notch, hole));
    float ink = fillAA(d);
    fragColor = vec4(mix(vec3(0.045,0.11,0.15),vec3(1.0,0.74,0.29),ink),1.0);
}
