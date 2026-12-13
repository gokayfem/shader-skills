// New baseline | optical thickness of a moving bead
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float phase = 6.2831853 * fract(iTime / 3.0);
    vec3 c = vec3(0.5*cos(phase), 0.12*sin(phase), 0.0);
    vec3 ro = vec3(uv, 3.0), rd = vec3(0,0,-1);
    vec2 t = iSphere(ro, rd, c, 0.72);
    vec3 col = vec3(0.65,0.83,1.0);
    if (t.x > 0.0) {
        vec3 n = normalize(ro + rd*t.x - c);
        col *= exp(-vec3(0.15,1.5,3.0)*(t.y-t.x));
        col += 2.0*pow(max(dot(n,normalize(vec3(-0.4,0.5,1))),0.0),70.0);
    }
    fragColor = vec4(linearToSrgb(tonemapAgX(col))+ditherTPDF(fragCoord,0),1);
}
