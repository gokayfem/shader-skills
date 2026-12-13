// New baseline | same matte swatch, Lambert left and wrapped right
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float w = uv.x < 0.0 ? 0.0 : 0.5;
    vec2 p = vec2(abs(uv.x)-0.82, uv.y)/0.67;
    p.x *= sign(uv.x);
    float phase = 6.2831853*fract(iTime/3.0);
    vec3 l = normalize(vec3(-1.0,0.45,0.45*sin(phase)));
    vec3 n = vec3(p,sqrt(max(0.0,1.0-dot(p,p))));
    float key = wrapDiffuse(n,l,w);
    vec3 c = vec3(0.91,0.21,0.095)*(0.028+key);
    float mask = 1.0-smoothstep(0.997,1.003,length(p));
    fragColor = vec4(linearToSrgb(mix(vec3(0.031),c,mask)),1.0);
}
