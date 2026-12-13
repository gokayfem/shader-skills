// New baseline — tapered bud, variable rim width.
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    p=vec2(p.x+.35*p.y,p.y)/vec2(.48,.76);
    p.x*=1.0+.23*p.y;
    float z=sqrt(max(0.0,1.0-dot(p,p)));
    vec3 n=normalize(vec3(p.x/.48,p.y/.76+.35*p.x/.48,z/.48));
    vec3 v=vec3(0,0,1);
    float power=2.5+1.6*sin(6.2831853*iTime/3.0);
    float rim=rimLight(n,v,power);
    vec3 color=vec3(.014,.025,.044);
    color+= (vec3(.05,.15,.13)*z+vec3(1,.72,.36)*rim)
          *(1.0-smoothstep(.99,1.01,dot(p,p)));
    fragColor=vec4(linearToSrgb(color),1);
}
