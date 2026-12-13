// New baseline • a fixed viewpoint over a survey grid
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    vec3 ro = vec3(0.0, 1.5, 4.0);
    mat3 cam = cameraMatrix(ro, vec3(0.0), 0.0);
    float focal = 2.0 + 0.5*cos(TAU*iTime/3.0);
    vec3 rd = cameraRay(cam, uv, focal);
    float t = ro.y / max(-rd.y, 0.001);
    vec2 p = ro.xz + t*rd.xz;
    vec2 edge = abs(fract(p + 0.5)-0.5)/max(fwidth(p),vec2(0.0001));
    float lines = 1.0-smoothstep(0.3,1.3,min(edge.x,edge.y));
    vec3 floorColor = mix(vec3(0.06,0.19,0.24),vec3(0.73),lines);
    floorColor = mix(floorColor,vec3(1.0,0.42,0.13),1.0-smoothstep(0.48,0.5,length(p)));
    fragColor = vec4(mix(floorColor,vec3(0.86,0.91,0.93),smoothstep(6.0,32.0,t)),1.0);
}
