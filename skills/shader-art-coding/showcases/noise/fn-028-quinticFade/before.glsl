// New baseline — one moving slice through a repeating four-layer lattice.
float sliceAt(vec2 cell, vec2 w, float layer) {
    vec3 p = vec3(cell, mod(layer,4.0));
    return mix(mix(hash13(p),hash13(p+vec3(1,0,0)),w.x),
               mix(hash13(p+vec3(0,1,0)),hash13(p+vec3(1,1,0)),w.x),w.y);
}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec3 p = vec3(5.0*fragCoord/iResolution.y,4.0*fract(iTime/3.0));
    vec3 w = quinticFade(fract(p));
    vec3 c = floor(p);
    float v = mix(sliceAt(c.xy,w.xy,c.z),sliceAt(c.xy,w.xy,c.z+1.0),w.z);
    fragColor = vec4(vec3(v),1.0);
}
