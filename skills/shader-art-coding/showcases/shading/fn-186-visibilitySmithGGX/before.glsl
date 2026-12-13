// New baseline — a rolled strip with a light sweeping across the bend.
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t=6.2831853*fract(iTime/3.0);
    vec3 c=vec3(.015);
    if(abs(p.y)<.68 && abs(p.x)<1.4){
        float y=p.y/.68;
        vec3 n=vec3(0,y,sqrt(1.0-y*y)), v=vec3(0,0,1);
        vec3 l=normalize(vec3(.14, sin(t), .35+.4*cos(t)));
        vec3 h=normalize(v+l);
        float NoL=max(dot(n,l),0.0), NoV=n.z, alpha=.26;
        float V=visibilitySmithGGX(NoV,NoL,alpha);
        c=vec3(.02)+NoL*distributionGGX(max(dot(n,h),0.0),alpha)*V*
            fresnelSchlick(h.z,vec3(.68,.34,.11));
    }
    fragColor=vec4(linearToSrgb(tonemapAgX(c)),1);
}
