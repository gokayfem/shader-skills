// New baseline — three depth planes, one moving pinhole.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    float phase = 6.2831853 * fract(iTime/3.0);
    vec3 eye = vec3(0.65*sin(phase),0.14*cos(phase),0.0);
    mat3 basis = cameraMatrix(eye,eye+vec3(0,0,-1),0.0);
    vec3 col = vec3(.025,.052,.092);
    for(int i=0;i<3;i++){
        float k=float(i);
        vec3 point=vec3((k-1.0)*1.35,(k-1.0)*.68,-3.0-k);
        vec3 uvz=temporalProjectUV(point,eye,basis,2.0,iResolution.x/iResolution.y);
        if(uvz.z<=0.0) continue;
        vec2 q=fragCoord-uvz.xy*iResolution.xy;
        float r=.19*iResolution.y/uvz.z;
        col+=.09*exp(-min(abs(q.x),abs(q.y)));
        col=mix(col,mix(vec3(1,.6,.13),vec3(.13,.81,1),k*.5),
                1.0-smoothstep(r-.6,r+.6,length(q)));
    }
    fragColor=vec4(col,1);
}
