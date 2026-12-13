// New baseline — a square boundary sampled on a 401 x 401 lattice.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = floor(400.0*(fragCoord-0.5*iResolution.xy)/iResolution.y);
    vec2 seed = clamp(p,vec2(-100.0),vec2(100.0));
    bool inside = max(abs(p.x),abs(p.y)) < 100.0;
    if (inside) {
        if (abs(p.x)>abs(p.y)) seed.x = p.x<0.0 ? -100.0 : 100.0;
        else seed.y = p.y<0.0 ? -100.0 : 100.0;
    }
    vec4 texel = vec4(seed+200.5,1.0,inside ? -1.0 : 1.0);
    float d = jfaDistance2D(p+200.5,texel,0.0025);
    vec3 c = d<0.0 ? vec3(0.88,0.41,0.18) : vec3(0.07,0.42,0.57);
    float tide = cos(6.2831853*(d/0.08+iTime/3.0));
    c *= 0.76+0.24*tide;
    fragColor = vec4(mix(vec3(1.0),c,smoothstep(0.001,0.006,abs(d))),1.0);
}
