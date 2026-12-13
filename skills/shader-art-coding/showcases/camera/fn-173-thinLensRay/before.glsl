// New baseline — three resolution targets, in order of increasing depth.
// @render time=0.75
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float focusDist = 4.0 - cos(TAU * iTime / 3.0);
    vec3 sum = vec3(0.0);
    for (int k=0; k<64; ++k) {
        vec2 xi = vec2(fract(float(k)*0.618034 + hash12(fragCoord)), (float(k)+0.5)/64.0);
        vec3 ro = vec3(0.0), rd;
        thinLensRay(mat3(1.0), uv, 3.0, 0.26, focusDist, xi, ro, rd);
        vec3 c = vec3(0.016,0.026,0.043);
        for(int i=0;i<3;i++) {
            float z = 3.0+float(i);
            vec2 p = (ro.xy + rd.xy*z/rd.z)*3.0/z - vec2(float(i)-1.0,0.0);
            if(max(abs(p.x),abs(p.y)*0.63)<0.43) {
                float stripe = smoothstep(-0.25,0.25,cos(80.0*p.x));
                c = mix(vec3(0.005),vec3(0.92,0.71,0.36),stripe);
                if(abs(p.x)>0.38 || abs(p.y)>0.63) c=vec3(0.95);
            }
        }
        sum += c;
    }
    fragColor = vec4(linearToSrgb(sum/64.0),1.0);
}
