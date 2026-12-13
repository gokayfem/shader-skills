// New baseline — a moving horizontal plane and a fixed survey post.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 ro=vec3(0,1.55,4), rd=normalize(vec3(uv.x,uv.y-.52,-1.8));
    vec3 n=vec3(0,1,0);
    float h=-.36*sin(6.2831853*iTime/3.0);
    vec3 col=vec3(.61,.78,.92);
    float t=100.;
    if(rd.y<-.001){
        t=-sdPlane(ro,n,h)/dot(rd,n);
        vec3 p=ro+rd*t;
        vec2 g=abs(fract(p.xz+.5)-.5);
        col=mix(vec3(.09,.39,.49),vec3(.54,.85,.85),1.-smoothstep(.01,.025,min(g.x,g.y)));
        col=mix(col,vec3(.61,.78,.92),smoothstep(6.,24.,t));
    }
    float s=0.;
    for(int i=0;i<48;i++){
        vec3 p=ro+rd*s;
        float d=sdBox(p,vec3(.28,1.1,.28));
        if(s>t||s>10.)break;
        if(d<.001){
            float height=sdPlane(p,n,h);
            col=mix(vec3(.95,.27,.07),vec3(1),step(.78,fract(5.*p.y)));
            col*=.45+.55*smoothstep(0.,.18,height);
            if(p.y>1.099)col=vec3(1.,.72,.37);
            break;
        }
        s+=d;
    }
    fragColor=vec4(col,1);
}
