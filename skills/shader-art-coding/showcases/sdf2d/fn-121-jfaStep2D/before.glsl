// New baseline • Buffer A on channel 0. Unit jump merges the four parity classes.
// White points are sites. A dark band marks the negative side of the original mask.
void mainImage(out vec4 color, in vec2 coord) {
    vec2 p = (coord-0.5*iResolution.xy)*220.0/iResolution.x+128.0;
    vec4 winner = jfaStep2D(iChannel0,ivec2(p),ivec2(256),1);
    float r = length(p-winner.xy);
    vec3 ink = 0.2+0.65*hash33(vec3(winner.xy,3.0));
    float phase = r*0.18-iTime/3.0;
    ink *= 0.75+0.25*cos(6.2831853*phase);
    if(winner.w<0.0) ink*=0.55;
    color = vec4(mix(vec3(1.0),ink,smoothstep(0.55,0.9,r))*winner.z,1.0);
}
