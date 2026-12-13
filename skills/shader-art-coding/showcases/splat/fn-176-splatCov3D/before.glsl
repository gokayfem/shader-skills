// New baseline — three orthographic Gaussians, same transverse deviation.
// Tilt the common axis out of the image plane to see foreshortening.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float phase = 6.2831853*fract(iTime/3.0);
    float tilt = 1.48*sin(phase);
    vec3 axis = vec3(0.6*cos(tilt),0.8*cos(tilt),sin(tilt));
    vec3 col = vec3(.006,.012,.022);
    for(int i=0;i<3;i++){
        float along = .066 + .086*float(i);
        mat3 C = splatCov3D(axis,along,.066);
        vec2 d = p-vec2(float(i-1)*1.05,0);
        float q = dot(d,inverse(mat2(C))*d);
        col += vec3(1.5,.58,.12)*exp(-.5*q);
    }
    fragColor=vec4(linearToSrgb(tonemapAgX(col)),1);
}
