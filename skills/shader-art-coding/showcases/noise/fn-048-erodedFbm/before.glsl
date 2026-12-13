// New baseline | raking light on eroded relief
float relief(vec2 p) { return erodedFbm(p, 7); }

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    vec2 p = 1.6 * uv + vec2(1.4, 3.2);
    float h = relief(p);
    float e = 3.2 / iResolution.y;
    vec3 n = normalize(vec3(h-relief(p+vec2(e,0)), h-relief(p+vec2(0,e)), e));
    float a = 6.2831853 * fract(iTime / 3.0);
    vec3 light = normalize(vec3(cos(a),sin(a),0.7));
    vec3 clay = mix(vec3(0.09,0.06,0.04),vec3(0.8,0.62,0.41),smoothstep(-0.5,0.5,h));
    fragColor = vec4(linearToSrgb(tonemapAgX(clay*(0.22+1.8*max(dot(n,light),0.0)))),1.0);
}
