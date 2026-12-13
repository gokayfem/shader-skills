// New baseline — two hinged planes
void mainImage(out vec4 fragColor,in vec2 fragCoord){
 vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
 vec3 ro=vec3(0,-1,4), rd=normalize(vec3(uv.x,uv.y+1.,uv.y*.25-4.));
 float a=.48+.37*sin(6.2831853*fract(iTime/3.));
 vec3 col=vec3(.04,.08,.12);
 for(int i=0;i<2;i++){
    float s=float(i*2-1);
    vec3 n=vec3(-s*sin(a),0,cos(a));
    float t=iPlane(ro,rd,n,0.);
    if(t<=0.) continue;
    vec3 p=ro+rd*t;
    vec2 q=vec2(s*p.x/cos(a),p.y);
    if(q.x<0.||q.x>1.4||abs(q.y)>.6) continue;
    vec2 g=abs(fract(q*5.+.5)-.5);
    col=mix(vec3(1,.48,.09),vec3(1),1.-smoothstep(.01,.03,min(g.x,g.y)))*(.45+.55*max(dot(n,normalize(vec3(-1,0,1))),0.));
 }
 fragColor=vec4(col,1);
}
