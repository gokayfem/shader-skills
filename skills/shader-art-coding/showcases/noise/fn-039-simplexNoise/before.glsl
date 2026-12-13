// New baseline — a single octave, mapped from [-1,1] to gray.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (fragCoord - 0.5*iResolution.xy)/iResolution.y;
    float a = TAU * fract(iTime/3.0);
    float n = simplexNoise(4.0*p + 0.32*vec2(cos(a),sin(a)));
    fragColor = vec4(vec3(0.5 + 0.5*n),1.0);
}
