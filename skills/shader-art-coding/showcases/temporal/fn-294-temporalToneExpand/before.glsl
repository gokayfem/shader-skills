// New baseline • identical compressed flash on two strips.
// Upper strip stays compressed. Lower strip returns to scene radiance.
vec3 flash(vec2 p, float t) {
    p.x -= 0.87*sin(t);
    return temporalToneCompress(vec3(18.0,4.5,0.75)*exp(-12.0*dot(p,p)));
}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec2 p = vec2(uv.x,abs(uv.y)-0.5);
    float t = iTime*6.2831853/3.0;
    vec3 c = flash(p,t);
    vec3 prev = clamp(flash(p,t-0.06),max(c-0.06,0.0),c+0.06);
    vec3 blended = mix(c,prev,0.4);
    vec3 hdr = temporalToneExpand(blended);
    vec3 col = uv.y<0.0 ? hdr : blended;
    fragColor = vec4(linearToSrgb(tonemapAgX(col+0.006)),1.0);
}
