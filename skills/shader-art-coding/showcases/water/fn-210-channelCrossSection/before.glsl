// New baseline | transverse survey, with moving tide and slope lighting
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec2 section=channelCrossSection(abs(p.x),0.38,1.38,-0.55,0.39);
    float tide=0.14*sin(6.2831853*fract(iTime/3.0));
    float aa=2.0/iResolution.y;
    float light=dot(normalize(vec2(-sign(p.x)*section.y,1)),normalize(vec2(-0.65,1)));
    vec3 sand=vec3(0.83,0.56,0.31)*(0.55+0.45*light);
    vec3 water=mix(vec3(0.06,0.27,0.36),vec3(0.24,0.78,0.84),exp(-3.0*max(tide-p.y,0.0)));
    vec3 col=mix(water,vec3(0.86,0.92,0.94),smoothstep(-aa,aa,p.y-tide));
    col=mix(sand,col,smoothstep(-aa,aa,p.y-section.x));
    col=mix(col,vec3(0.14,0.12,0.09),1.0-smoothstep(aa,3.0*aa,abs(p.y-section.x)));
    fragColor=vec4(col,1);
}
