// New baseline — cyan closest point, orange query, white shortest segment.
// @render time=0.25
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t=6.2831853*iTime/3.0;
    vec3 a=vec3(-1.,-.6,0.), b=vec3(.94,-.38,0.), c=vec3(-.17,.72,0.);
    vec3 p=vec3(1.23*cos(t),.72*sin(t),.36);
    vec3 q=closestPointOnTriangle(p,a,b,c);
    vec3 r=vec3(uv.x,uv.y/.88,0.);
    float d=length(r-closestPointOnTriangle(r,a,b,c));
    vec3 col=mix(vec3(.11,.25,.37),vec3(.017,.027,.055),smoothstep(.0,.009,d));
    vec2 x=vec2(p.x,p.y*.88+p.z*.475),y=vec2(q.x,q.y*.88);
    vec2 v=x-y;
    float l=length(uv-y-v*clamp(dot(uv-y,v)/max(dot(v,v),1e-9),0.,1.));
    col=mix(col,vec3(.87),1.-smoothstep(.003,.008,l));
    col=mix(col,vec3(.1,1.,.95),1.-smoothstep(.032,.038,length(uv-y)));
    col=mix(col,vec3(1.,.48,.09),1.-smoothstep(.036,.042,length(uv-x)));
    fragColor=vec4(col,1.);
}
