// New baseline — equal ink, increasing path length
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (fragCoord - 0.5*iResolution.xy)/iResolution.y;
    float density = 0.34 + 0.2*sin(6.2831853*fract(iTime/3.0));
    vec3 air = vec3(0.65,0.78,0.9);
    vec3 color = air;
    for(int i=5; i>=1; --i){
        float t = float(i);
        float ridge = -0.45 + 0.14*t + 0.055*sin(6.0*p.x+t);
        if(p.y < ridge) color = mix(vec3(0.012,0.035,0.055), air, distanceFog(t,density));
    }
    fragColor = vec4(linearToSrgb(color),1.0);
}
