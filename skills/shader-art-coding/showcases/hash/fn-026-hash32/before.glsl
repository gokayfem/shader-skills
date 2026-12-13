// New baseline — one stable RGB sample per integer tile.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (fragCoord - 0.5*iResolution.xy)*8.0/iResolution.y;
    vec3 rgb = hash32(floor(p));
    vec2 edge = abs(fract(p)-0.5);
    float pulse = 0.45 + 0.03*sin(6.2831853*iTime/3.0 + 6.2831853*rgb.z);
    float tile = 1.0-smoothstep(pulse-0.01,pulse+0.01,max(edge.x,edge.y));
    fragColor = vec4(mix(vec3(0.035),rgb,tile),1.0);
}
