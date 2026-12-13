// New baseline — changing the upper radius while both centers stay fixed.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float top = 0.23 + 0.14*cos(6.2831853*fract(iTime/3.0));
    vec3 p = vec3(uv.x,uv.y+0.47,1.5);
    vec3 color = vec3(0.025,0.045,0.075);
    for (int i=0;i<80;i++) {
        float d = sdRoundCone(p,0.43,top,1.0);
        if (d<0.0003) {
            vec2 e = vec2(0.0001,0.0);
            vec3 n = normalize(vec3(sdRoundCone(p+e.xyy,0.43,top,1.0),
                                    sdRoundCone(p+e.yxy,0.43,top,1.0),
                                    sdRoundCone(p+e.yyx,0.43,top,1.0))-d);
            color = vec3(0.9,0.32,0.07)*(0.14+max(dot(n,normalize(vec3(-1,1,1))),0.0));
            break;
        }
        p.z -= d;
        if(p.z < -0.01) break;
    }
    fragColor = vec4(linearToSrgb(color),1);
}
