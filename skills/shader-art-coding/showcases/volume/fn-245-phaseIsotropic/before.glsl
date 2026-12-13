// New baseline — a moving amber lamp in a uniform slab of fog.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float a = 2.0*PI*fract(iTime/3.0);
    vec3 lamp = vec3(0.85*cos(a),0.32*sin(a),0.0);
    vec3 L = vec3(0.0), T = vec3(1.0);
    const float sigma = 0.9;
    for(int j=0;j<48;j++){
        vec3 q = vec3(p,(float(j)+0.5)/24.0-1.0);
        float r = length(q-lamp);
        vec3 incident = vec3(3.2,1.65,0.6)*exp(-sigma*r)/(0.018+r*r);
        volumeStep(L,T,vec3(sigma),sigma*phaseIsotropic()*incident,1.0/24.0);
    }
    fragColor = vec4(linearToSrgb(tonemapAgX(L)),1.0);
}
