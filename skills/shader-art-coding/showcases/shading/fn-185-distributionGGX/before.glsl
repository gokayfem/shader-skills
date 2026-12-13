// New baseline — three parallel lacquer ribs, roughness increases downward.
// @render time=0.25
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float row=floor(1.6*p.y+0.5);
    float y=(1.6*p.y-row)/0.43;
    vec3 c=vec3(0.009,0.014,0.02);
    if(abs(y)<1.0 && abs(p.x)<1.52 && abs(row)<1.5){
        float r=0.46-row*0.16;
        vec3 n=normalize(vec3(p.x*0.32,y,sqrt(1.0-y*y)));
        vec3 l=normalize(vec3(1.1*sin(2.0*PI*fract(iTime/3.0)),0.45,1.0));
        vec3 h=normalize(l+vec3(0,0,1));
        float D=distributionGGX(clamp(dot(n,h),0.0,1.0),r*r);
        c=vec3(0.01,0.06,0.09)*(0.2+max(dot(l,n),0.0))+vec3(0.09,0.17,0.22)*D;
    }
    fragColor=vec4(linearToSrgb(tonemapAgX(c)),1);
}
