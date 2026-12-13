// New baseline. Only the radius varies, leaving all six face planes fixed.
// @render time=1.2
vec2 map(vec3 p) {
    float r = 0.03 + 0.22*(1.0-cos(6.2831853*iTime/3.0));
    return vec2(sdRoundBox(p,vec3(1.25,0.52,0.8),r),1.0);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord) {
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 ro=vec3(2.4,2.2,4.5);
    vec3 rd=cameraRay(cameraMatrix(ro,vec3(0),0.0),uv,3.6);
    vec3 hit=raymarch(ro,rd,0.1,9.0,1.0);
    vec3 col=vec3(0.045,0.06,0.08);
    if(hit.x>0.0){
        vec3 n=calcNormal(ro+rd*hit.x,0.001);
        vec3 l=normalize(vec3(-0.4,0.8,0.5));
        col=vec3(0.13,0.52,0.72)*(0.2+max(dot(n,l),0.0))
            +0.6*pow(max(dot(n,normalize(l-rd)),0.0),50.0);
    }
    fragColor=vec4(linearToSrgb(col),1.0);
}
