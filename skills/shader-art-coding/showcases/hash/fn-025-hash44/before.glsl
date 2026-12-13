// New baseline. Two samples per cell. XY position, Z radius, W color.
// Interpolate cyclic frame keys so the same dots glide between draws.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = fragCoord * 9.0 / iResolution.y;
    float t = mod(iTime,3.0)*2.0;
    vec3 c = vec3(.015,.045,.085);
    for(int j=0;j<2;j++){
        vec4 a = hash44(vec4(floor(p),floor(t),float(j)));
        vec4 b = hash44(vec4(floor(p),mod(floor(t)+1.0,6.0),float(j)));
        vec4 r = mix(a,b,smoothstep(0.0,1.0,fract(t)));
        float d = length(fract(p)-(.2+.6*r.xy))-(.04+.14*r.z);
        c = mix(c,mix(vec3(.12,.87,1),vec3(1,.49,.16),r.w),1.0-smoothstep(-.01,.01,d));
    }
    fragColor=vec4(c,1);
}
