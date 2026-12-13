// New baseline — jitter within one slice of an integer lattice.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = 8.0*fragCoord/iResolution.y;
    vec3 h = vec3(pcg3d(uvec3(uvec2(floor(p)), 7u)) >> 8u)/16777216.0;
    vec2 q = fract(p)-0.5;
    float pulse = 0.5+0.5*cos(6.2831853*(iTime/3.0+h.z));
    float d = length(q-0.56*(h.xy-0.5))-0.10-0.08*pulse;
    float aa = 5.0/iResolution.y;
    float grid = smoothstep(0.48-aa,0.48+aa,max(abs(q.x),abs(q.y)));
    vec3 ink = mix(vec3(0.16,0.68,1.0),vec3(1.0,0.65,0.2),h.z);
    fragColor = vec4(mix(vec3(0.045+0.1*grid),ink,1.0-smoothstep(-aa,aa,d)),1.0);
}
