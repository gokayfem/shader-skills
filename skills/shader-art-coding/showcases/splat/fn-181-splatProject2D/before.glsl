// New baseline — five tilted grains, rocking through the focal plane.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec3 ro = vec3(0.,0.,3.);
    mat3 cam = cameraMatrix(ro,vec3(0.),0.);
    vec3 light = vec3(.006,.012,.023);
    for(int i=-2;i<=2;i++){
        float a = float(i)*.76 + 1.65*sin(6.2831853*iTime/3.);
        vec3 axis = vec3(cos(a),.6,sin(a));
        vec3 p = vec3(float(i)*.65,.18*sin(a),.36*cos(a));
        vec2 center; vec3 conic; float radius,depth,opacity;
        if(splatProject2D(p,splatCov3D(axis,.15,.034),ro,cam,fovToFocal(38.),
                          iResolution.xy,.15,.1,.28,2.*iResolution.y,
                          center,conic,radius,depth,opacity)){
            vec2 d = fragCoord-.5*iResolution.xy-center;
            if(length(d)<radius)
                light += vec3(1.,.46,.09)*opacity*splatEval2D(d,conic)*3./depth;
        }
    }
    fragColor=vec4(linearToSrgb(light),1.);
}
