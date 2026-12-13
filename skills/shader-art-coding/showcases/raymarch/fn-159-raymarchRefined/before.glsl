// New baseline — thin ceramic elbow, sectioned to show both lips.
#define DEBUG_MODE 0
const float grid = .035;
vec2 map(vec3 p){
    float a=.55+.34*sin(6.2831853*iTime/3.);
    p.yz=mat2(cos(a),sin(a),-sin(a),cos(a))*p.yz;
    vec2 q=vec2(length(p.xy)-.86,p.z);
    // Bilinear cross section swept around the bore.
    vec2 b=floor(q/grid)*grid, f=fract(q/grid);
    float d=mix(mix(length(b),length(b+vec2(grid,0)),f.x),
                mix(length(b+vec2(0,grid)),length(b+grid),f.x),f.y)-.285;
    float cut=min(p.x,p.y);
    return vec2(max(abs(d)-.026,cut), cut>abs(d)-.026?2.:1.);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 ro=vec3(uv*1.33,2.), rd=vec3(0,0,-1);
    vec3 h=raymarchRefined(ro,rd,.1,3.5,.92,grid,8);
    vec3 c=vec3(.018,.026,.045);
    if(h.x>0.){
        vec3 n=calcNormal(ro+h.x*rd,.002);
        c=(h.y>1.5?vec3(1.,.39,.06):vec3(.08,.56,.73))*
          (.12+.95*max(0.,dot(n,normalize(vec3(-.6,.7,.6)))));
        if(DEBUG_MODE==2)c=.5+.5*n;
        if(DEBUG_MODE==4)c=vec3(h.z/65.);
    }
    fragColor=vec4(linearToSrgb(c),1.);
}
