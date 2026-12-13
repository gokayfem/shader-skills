// New baseline — a moving absorbing plume in front of a striped light panel.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float phase = 6.2831853*mod(iTime,3.0)/3.0;
    float opticalDepth = 0.0, T = 1.0;
    const float ds = 2.0/64.0;
    for(int i=0;i<64;i++){
        float z = (float(i)+0.5)*ds-1.0;
        vec2 q = p-vec2(0.36*sin(phase+3.0*p.y+z),0.0);
        float sigmaT = 5.0*exp(-6.0*dot(q,q)-4.0*z*z);
        T = quadratureStep(opticalDepth,sigmaT,ds);
    }
    vec3 panel = vec3(0.6,0.87,1.0)*(0.8+0.2*cos(20.0*p.x));
    fragColor = vec4(linearToSrgb(panel*T),1.0);
}
