// New baseline. Three overlapping elliptical splats, nearest first.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float phase = 6.2831853 * fract(iTime / 3.0);
    vec3 col = vec3(0.0);
    float T = 1.0;
    for (int i=0; i<3; ++i) {
        float k = float(i)-1.0;
        vec2 center = vec2(0.46*k + 0.3*sin(phase+k), 0.18*cos(phase+2.0*k));
        float alpha = 0.9*splatEval2D(p-center, vec3(8.0,0.0,18.0));
        vec3 L = i==0 ? vec3(1.0,0.14,0.02) :
                 i==1 ? vec3(0.02,0.72,0.8) : vec3(0.36,0.11,0.96);
        splatFrontToBackStep(col,T,L,alpha);
    }
    fragColor = vec4(linearToSrgb(col+T*vec3(0.009,0.012,0.022)),1.0);
}
