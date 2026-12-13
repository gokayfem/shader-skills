// New baseline | Sweep through a padded brick. Outside the frame, hold its boundary.
// Virtual 64x64 R8 atlas, 4x4 tiles of 16x16 nodes. No texture binding needed.
#define MIXKEY(P) (uint((P).x)*1597334677u ^ uint((P).y)*3812015801u)
#define BYTEAT(P) (((MIXKEY(P) ^ (MIXKEY(P)>>16u))*2246822519u)>>24u)
#define texelFetch(A,P,L) vec4(float(BYTEAT(P))/255.0)
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec2 xy=7.0+5.3*uv;
    float z=7.0+4.0*sin(6.2831853*iTime/3.0);
    float v=sampleTrilinearAtlas(iChannel0,vec3(xy,z),vec3(0),vec3(15),
                                  ivec3(15),4,ivec3(3),ivec3(10));
    vec3 col=mix(vec3(.025,.055,.15),vec3(.8,1,.93),v);
    float edge=max(abs(xy.x-7.0),abs(xy.y-7.0))-4.0;
    col*=1.0-.7*step(0.0,edge);
    col=mix(col,vec3(1,.59,.15),1.0-smoothstep(.01,.042,abs(edge)));
    fragColor=vec4(col,1);
}
