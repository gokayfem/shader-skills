// New baseline • A tilted slice through 3D noise
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float a = 6.2831853*fract(iTime/3.0);
    vec4 s = gradientNoiseD(vec3(3.0*p, p.x+p.y)+0.6*vec3(cos(a),0.0,sin(a)));
    vec2 slope = 3.0*s.yz + s.ww;
    vec3 n = normalize(vec3(-0.3*slope,1.0));
    float light = max(dot(n,normalize(vec3(-1,1,1))),0.0);
    vec3 c = mix(vec3(0.02,0.1,0.16),vec3(0.4,0.9,0.8),clamp(s.x+0.5,0.0,1.0));
    fragColor = vec4(linearToSrgb(c*(0.1+light)),1.0);
}
