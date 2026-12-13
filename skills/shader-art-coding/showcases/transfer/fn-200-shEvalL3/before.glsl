// New baseline: equirectangular scalar transfer. +Z is at the top.
// @render time=0.25
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 a=(fragCoord/iResolution.xy-.5)*vec2(6.2831853,3.14159265);
    a.x+=6.2831853*fract(iTime/3.);
    vec3 d=vec3(cos(a.y)*vec2(cos(a.x),sin(a.x)),sin(a.y));
    float s=shEvalL3(d,vec4(1.77,.08,.18,.12),vec4(.06,-.12,.08,.15),.11,
                       vec4(.30,.10,.08,-.04),vec3(.06,.09,.55));
    fragColor=vec4(linearToSrgb(vec3(clamp(s,0.,1.))),1.);
}
