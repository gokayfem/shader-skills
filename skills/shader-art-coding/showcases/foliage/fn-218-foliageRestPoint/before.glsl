// New baseline — one pendant leaf. Its midrib and bands live in rest space.
// @render time=0.6
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t=TAU*fract(iTime/3.0);
    vec2 pose=vec2(.46*sin(t),.65*sin(t-.6));
    float flatten=.18*(1.0-cos(t));
    vec3 root=vec3(0,.85,0);
    mat3 frame=foliageWindFrame(vec3(0,-1,0),vec3(1,0,0));
    vec3 col=vec3(.025,.055,.075);
    vec3 p=vec3(uv,.6);
    for(int i=0;i<100;i++){
        vec3 q=foliageRestPoint(p,root,frame,1.7,pose,flatten)-root;
        float w=.38*(1.0-abs(q.y+.85)/.85);
        float d=max((abs(q.x)-w)*.9,abs(q.z-.24*abs(q.x))-.018);
        if(d<.001){
            col=mix(vec3(.07,.34,.12),vec3(.49,.78,.16),.5+.45*sin(38.0*(q.y-.55*abs(q.x))));
            if(abs(q.x)<.012) col=vec3(.87,1,.58);
            break;
        }
        p.z-=d*.39;
        if(p.z<-.6) break;
    }
    fragColor=vec4(linearToSrgb(col),1);
}
