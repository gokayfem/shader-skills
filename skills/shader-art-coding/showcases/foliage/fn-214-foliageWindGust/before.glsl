// New baseline — a single ribbon blade rooted at its foot.
// @render time=1.65
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 wind=foliageWindGust(iTime,3.0,1.0,0.0);
    float h=clamp((p.y+0.8)/1.55,0.0,1.0);
    float x=p.x+0.25-(0.18+0.66*wind.x)*h*h;
    float roll=0.5+wind.y*h;
    float width=0.16*cos(roll)*(1.0-h*h)*(1.0+0.15*wind.z*sin(22.0*h)*h);
    float d=max(abs(x)-width,max(-0.8-p.y,p.y-0.75));
    vec3 blade=vec3(0.32,0.64,0.18)*(0.8+sign(x)*0.3*sin(roll));
    fragColor=vec4(mix(blade,vec3(0.06,0.12,0.14),smoothstep(-0.004,0.004,d)),1.0);
}
