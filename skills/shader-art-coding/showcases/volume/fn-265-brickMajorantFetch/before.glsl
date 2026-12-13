// New baseline • Four depth slices of a rising plume, z=0,1 below z=2,3.
// R8 layout 16 x 13. Row 0 reserved. Each hex digit stores R/17, LSB first.
const uint rows[26] = uint[26](
 0u,0u,
 0u,0x000ff000u,
 0u,0x00eeee00u,
 0x00066000u,0x00dddd00u,
 0x00666600u,0x0abbbba0u,
 0x05555550u,0x08999980u,
 0x34444443u,0x67888876u,
 0x000ff000u,0u,
 0x00eeee00u,0u,
 0x00dddd00u,0x00066000u,
 0x0abbbba0u,0x00666600u,
 0x08999980u,0x05555550u,
 0x67888876u,0x34444443u);
const ivec3 dims = ivec3(8,6,4);
float boundAt(ivec3 b) {
    if(all(equal(textureSize(iChannel0,0),ivec2(16,13))))
        return brickMajorantFetch(iChannel0,b,dims,2,1);
    ivec2 q=atlasCoord3D(b,dims,2)+ivec2(0,1);
    return float((rows[q.y*2+q.x/8] >> uint(4*(q.x%8))) & 15u)/15.0;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=(fragCoord-.5*iResolution.xy)/iResolution.y*14.0+vec2(9,7);
    ivec2 tile=ivec2(floor(p/vec2(9,7)));
    vec2 q=mod(p,vec2(9,7))-.5;
    ivec3 b=ivec3(ivec2(floor(q)),tile.x+tile.y*2);
    vec3 c=vec3(.027,.052,.093);
    if(tile.x>=0 && tile.x<2 && brickInBounds(b,dims)){
        float m=boundAt(b);
        float scan=.68+.32*cos(6.2831853*(iTime/3.0-q.y/6.0));
        if(m>0.0)c+=mix(vec3(.025,.45,.68),vec3(1,.74,.36),m*m)*sqrt(m)*scan;
        else c+=.045;
        c*=smoothstep(.015,.06,.5-max(abs(fract(q.x)-.5),abs(fract(q.y)-.5)));
    }
    fragColor=vec4(c,1);
}
