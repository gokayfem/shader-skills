// New baseline — single travelling wave, lit normal and crest band.
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float k=TAU/0.8;
    float t=mod(iTime,3.0)*4.0*TAU/(3.0*waterDispersion(k,0.4,9.81));
    vec4 w=waterWaveD(uv*vec2(1.0,1.6),t,vec2(1.0,2.0),0.8,0.055,0.4,3.2/iResolution.y);
    vec3 n=normalize(vec3(-w.y,1.0,-w.z));
    float sun=max(dot(n,normalize(vec3(0.3,0.5,0.9))),0.0);
    vec3 col=mix(vec3(0.01,0.06,0.12),vec3(0.03,0.45,0.58),sun+3.0*w.x);
    col+=0.38*smoothstep(2.9,3.4,-w.w);
    fragColor=vec4(linearToSrgb(col),1.0);
}
