// New baseline • moving cross-section of a jittered 3D lattice
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec3 p = vec3(8.0 * (fragCoord - 0.5*iResolution.xy)/iResolution.y,
                  0.5 + 1.3*sin(6.2831853*iTime/3.0));
    float nearest = 4.0;
    vec3 color = vec3(0.0);
    for(int z=-1;z<=1;z++)
    for(int y=-1;y<=1;y++)
    for(int x=-1;x<=1;x++) {
        vec3 cell = floor(p)+vec3(x,y,z);
        vec3 rgb = hash33(cell);
        float d = length(cell + 0.35 + 0.3*rgb - p);
        if(d < nearest) {
            nearest = d;
            color = rgb;
        }
    }
    fragColor = vec4(color*(1.0-smoothstep(0.10,0.13,nearest)),1.0);
}
