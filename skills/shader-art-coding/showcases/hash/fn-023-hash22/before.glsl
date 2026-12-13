// New baseline. One point per cell, moving from center to its hash22 position.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (fragCoord - .5*iResolution.xy)*8.0/iResolution.y;
    vec2 id = floor(p), uv = fract(p);
    vec2 point = mix(vec2(.5), .09 + .82*hash22(id),
                     .5-.5*cos(6.2831853*iTime/3.0));
    vec2 edge = min(uv, 1.0-uv);
    vec3 c = mix(vec3(.18,.32,.36), vec3(.04,.09,.12),
                 smoothstep(.0,.025,min(edge.x,edge.y)));
    fragColor = vec4(mix(c,vec3(.42,1.,.86),
                    1.-smoothstep(.062,.083,length(uv-point))),1.);
}
