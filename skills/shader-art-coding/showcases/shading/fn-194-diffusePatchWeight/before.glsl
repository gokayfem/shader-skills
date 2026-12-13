// New baseline. A double-sided marker shows the single downward emitter.
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 eye=vec3(0,1.7,3);
    vec3 ray=cameraRay(cameraMatrix(eye,vec3(0,.45,0),0.),uv,2.);
    vec3 c=vec3(.68*sin(iTime*2.*PI/3.),.88,0);
    vec3 light=vec3(.4,6.,4.);
    vec3 col=vec3(.005);
    if(ray.y<-.001){
        vec3 p=eye-eye.y/ray.y*ray;
        float w=diffusePatchWeight(p,vec3(0,1,0),c,vec3(0,-1,0),.36);
        col+=light*w;
        vec3 q=eye+(c.y-eye.y)/ray.y*ray-c;
        if(max(abs(q.x),abs(q.z))<.3)col=light;
    }
    fragColor=vec4(linearToSrgb(tonemapAgX(col)),1);
}
