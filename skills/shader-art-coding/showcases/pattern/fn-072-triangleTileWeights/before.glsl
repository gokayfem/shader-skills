// New baseline — a traveling probe crosses shared edges.
// @render time=0.5
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float a = TAU * fract(iTime / 3.0);
    mat3 t = triangleTileWeights(3.0*p + 0.45*vec2(cos(a),sin(a)));
    vec3 color = vec3(0.0);
    float edge = 1.0;
    for(int i=0;i<3;i++) {
        color += t[i].z * hash32(t[i].xy);
        edge = min(edge,t[i].z);
    }
    color *= mix(0.25,1.0,smoothstep(0.0,0.018,edge));
    fragColor = vec4(linearToSrgb(color),1.0);
}
