// New baseline • a moving section through a 5 x 5 x 4 lattice.
// Four tiles, two across. Encode Z by tile index, then reconstruct a tent.
#define NODE(q) vec3(vec2((q)%5),float((q).x/5+2*((q).y/5)))
#define texelFetch(s,q,l) vec4(max(0.,1.-length((NODE(q)-vec3(2.,2.,1.15))*vec3(.43,.43,.44))))
const float sliceTravel = .96;
#undef texelFetch
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 p=vec3(uv*1.2,sliceTravel*sin(6.2831853*iTime/3.+.32));
    float d=sampleTrilinearAtlas(iChannel0,p,vec3(-1),vec3(1),ivec3(4,4,3),2);
    vec2 grid=abs(fract(2.*p.xy+.5)-.5);
    float lines=1.-smoothstep(.004,.016,min(grid.x,grid.y));
    vec3 col=vec3(.02,.04,.08)+d*vec3(1.,.73,.21)+.12*lines;
    fragColor=vec4(mix(col,vec3(.02,.03,.04),step(1.,max(abs(p.x),abs(p.y)))),1.);
}
