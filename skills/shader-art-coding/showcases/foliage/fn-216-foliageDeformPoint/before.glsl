// New baseline — a flexible vane. The amber ferrule is behind the pivot.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t=TAU*mod(iTime,3.0)/3.0;
    vec3 anchor=vec3(0,-.6,0);
    mat3 frame=foliageWindFrame(vec3(0,1,0),vec3(1,0,0));
    vec2 pose=vec2(.46*sin(t),.95*cos(t));
    float flatten=.26*(1.-cos(t));
    float z=(uv.y-anchor.y)/((uv.y>anchor.y)?1.-.42*flatten:1.);
    vec3 p=anchor+frame[2]*z;
    vec3 c=foliageDeformPoint(p,anchor,frame,1.4,pose,flatten);
    vec3 edge=foliageDeformPoint(p+vec3(.18,0,0),anchor,frame,1.4,pose,flatten);
    float width=.016+(edge.x-c.x)*max(0.,sin(PI*z/1.4));
    float x=abs(uv.x-c.x);
    float d=max(x-width,max(-.22-z,z-1.4));
    vec3 col=vec3(.032,.067,.11);
    vec3 vane=mix(vec3(.08,.58,.46),vec3(.68,.94,.32),z/1.4);
    vane=mix(vec3(.96,.86,.46),vane,smoothstep(.006,.013,x));
    col=mix(col,vane,1.-smoothstep(-.002,.002,d));
    fragColor=vec4(col,1);
}
