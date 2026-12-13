// New baseline — one cupped blade in side light.
#define DEBUG_MODE 0
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float t = 6.2831853 * iTime / 3.0;
    mat3 frame = mat3(vec3(0,0,-1), vec3(0,1,0), vec3(1,0,0));
    vec3 anchor = vec3(-1.45,-0.35,0);
    float span = 2.9;
    vec2 pose = vec2(0.74 + 0.45*sin(t),0.54*cos(t));
    float flatten = 0.12 + 0.1*sin(t);
    float x = (uv.x-anchor.x)/(1.0-0.42*flatten);
    float u = clamp(x/span,0.0,1.0);
    vec3 axis = foliageDeformPoint(anchor+vec3(x,0,0),anchor,frame,span,pose,flatten);
    // Invert projected cross-section z = -y*y.
    float a = pose.y*smoothstep(0.0,1.0,u);
    float y = 0.0;
    for(int i=0;i<5;i++)
        y = (uv.y-axis.y-y*y*sin(a))/cos(a);
    float width = 0.29*(1.0-u*u);
    vec3 col = vec3(0.013,0.024,0.032);
    if(x>=0.0 && x<span && abs(y)<width && abs(uv.y-axis.y)<0.35) {
        vec3 p = anchor+vec3(x,y,-y*y);
        vec3 n = foliageDeformNormal(p,normalize(vec3(0,2.0*y,1)),anchor,frame,span,pose,flatten);
        vec3 l = normalize(vec3(-0.5,1,0.36));
        col = vec3(0.19,0.5,0.033)*(0.13+max(0.0,dot(n,l)))
            + 0.6*pow(max(0.0,dot(n,normalize(l+vec3(0,0,1)))),48.0);
        if(DEBUG_MODE==2) { fragColor=vec4(n*0.5+0.5,1); return; }
    }
    fragColor=vec4(linearToSrgb(col),1);
}
