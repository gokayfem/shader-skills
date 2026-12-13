// New baseline — a world grid on two different forward-depth layers.
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 uv=fragCoord/iResolution.xy;
    float aspect=iResolution.x/iResolution.y;
    vec3 ro=vec3(0.45*sin(6.2831853*iTime/3.0),0.0,4.0);
    mat3 cam=cameraMatrix(ro,vec3(ro.xy,0.0),0.0);
    vec2 screen=(2.0*uv-1.0)*vec2(aspect,1.0);
    float depth=length(screen+2.0*ro.xy/2.5)<0.68?2.5:4.0;
    vec3 p=temporalUnprojectZ(uv,depth,ro,cam,2.0,aspect);
    vec2 lines=abs(fract(p.xy*3.0+0.5)-0.5);
    float grid=1.0-smoothstep(0.012,0.035,min(lines.x,lines.y));
    vec3 base=depth<3.0?vec3(0.1,0.52,0.61):vec3(0.04,0.1,0.19);
    fragColor=vec4(mix(base,vec3(0.86,1.0,0.95),grid),1.0);
}
