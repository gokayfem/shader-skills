// New baseline. Same wavenumber, shallow upper channel and deeper lower channel.
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float depth=p.y>0.0 ? 0.113706674 : 0.721474153;
    float omega=waterDispersion(2.0,depth,9.81);
    float h=0.19*sin(2.0*p.x*3.0-omega*mod(iTime,3.0));
    float d=p.y-sign(p.y)*0.5-h;
    float px=2.0/iResolution.y;
    vec3 col=mix(vec3(0.04,0.48,0.63),vec3(0.025,0.08,0.14),smoothstep(-px,px,d));
    col+=0.8*(1.0-smoothstep(0.004,0.004+px,abs(d)));
    fragColor=vec4(col*smoothstep(0.0,0.01,abs(p.y)),1.0);
}
