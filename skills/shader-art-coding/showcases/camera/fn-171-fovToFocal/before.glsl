// New baseline — fixed camera, equal size square targets on two depth planes.
// @render time=0.9
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float degreesV=55.0+35.0*cos(iTime*6.28318530718/3.0);
    float focal=fovToFocal(degreesV);
    vec3 ray=normalize(vec3(uv,focal));
    vec3 col=vec3(.07,.13,.19);
    for(int i=2;i>0;i--){
        vec2 p=ray.xy*(2.0*float(i)/ray.z);
        p.x-=i==1?-.24:.48;
        float d=max(abs(p.x),abs(p.y));
        float aa=2.0*float(i)/(focal*iResolution.y);
        col=mix(col,i==1?vec3(1.,.54,.2):vec3(.3,.85,.95),1.-smoothstep(.19-aa,.19+aa,d));
    }
    fragColor=vec4(col,1.);
}
