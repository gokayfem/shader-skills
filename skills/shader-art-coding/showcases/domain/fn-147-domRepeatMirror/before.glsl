// New baseline — a half wave becomes a continuous ribbon.
// The faint grid marks reflection axes at half-integers.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = 3.0*(fragCoord-0.5*iResolution.xy)/iResolution.y;
    vec2 q = domRepeatMirror(p, vec2(1.0));
    float phase = 6.2831853*fract(iTime/3.0);
    float y = 0.30*sin(3.14159265*q.x) + 0.11*sin(phase);
    float d = abs(q.y-y);
    float px = 3.0/iResolution.y;
    float grid = smoothstep(0.5-1.5*px,0.5,max(abs(q.x),abs(q.y)));
    vec3 col = vec3(0.04,0.09,0.14)+0.13*grid;
    col = mix(col,vec3(1.0,0.72,0.28),1.0-smoothstep(0.045-px,0.045+px,d));
    fragColor = vec4(col,1.0);
}
