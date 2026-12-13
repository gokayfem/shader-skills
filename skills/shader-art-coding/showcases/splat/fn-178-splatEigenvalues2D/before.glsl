// New baseline — one-sigma contour and its principal axes.
// @render time=1.2
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t=6.2831853*fract(iTime/3.0);
    vec3 C=vec3(0.48,0.16*sin(t),0.23+0.075*cos(t));
    vec2 axes=sqrt(splatEigenvalues2D(C));
    float a=0.5*atan(2.0*C.y,C.x-C.z);
    vec2 q=mat2(cos(a),-sin(a),sin(a),cos(a))*p;
    float r=length(q/axes);
    float px=2.0/iResolution.y;
    vec3 c=vec3(0.014,0.027,0.044)+vec3(0.02,0.22,0.27)*exp(-1.8*r*r);
    c+=vec3(0.5,0.92,1.0)*(1.0-smoothstep(px,3.0*px,abs(r-1.0)*axes.y));
    c=mix(c,vec3(1.0,0.54,0.18),1.0-smoothstep(px,2.0*px,max(abs(q.y),abs(q.x)-axes.x)));
    c=mix(c,vec3(0.3,0.98,0.84),1.0-smoothstep(px,2.0*px,max(abs(q.x),abs(q.y)-axes.y)));
    fragColor=vec4(linearToSrgb(c),1.0);
}
