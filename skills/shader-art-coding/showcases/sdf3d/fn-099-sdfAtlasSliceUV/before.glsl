// New baseline. Eight slices on the left, selected slice with overscan on the right.
// A procedural atlas replaces the texture binding.
float texel(vec2 pixel) {
    vec2 tile = floor(pixel / 32.0);
    float z = (tile.x + 4.0 * tile.y - 3.5) / 4.0;
    vec2 xy = (mod(pixel,32.0) - 15.5) / 16.0;
    return length(vec3(xy - vec2(0.52*z,0.0),z)) - 0.94;
}
float sampleTile(vec2 xy, float z) {
    vec2 size = vec2(128,64);
    vec2 uv = sdfAtlasSliceUV(xy,z,vec2(32),4.0,size);
    vec2 p = uv * size - 0.5, i = floor(p), f = fract(p);
    return mix(mix(texel(i),texel(i+vec2(1,0)),f.x),
               mix(texel(i+vec2(0,1)),texel(i+1.0),f.x),f.y);
}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float z = 3.5-3.5*cos(6.2831853*iTime/3.0);
    vec2 grid = (p+vec2(1.67,0.455))/0.455;
    vec2 q = fract(grid)-0.5;
    float id = floor(grid.x)+4.0*floor(grid.y);
    bool big = p.x>0.2;
    if(big) q = (p-vec2(0.95,0))/1.38;
    else if(any(lessThan(grid,vec2(0)))||any(greaterThanEqual(grid,vec2(4,2)))) q=vec2(2);
    float k = big ? z : clamp(id,0.0,7.0);
    float r = max(abs(q.x),abs(q.y));
    vec2 xy = (big?40.0:32.0)*q+15.5;
    float d = mix(sampleTile(xy,floor(k)),sampleTile(xy,ceil(k)),fract(k));
    vec3 c = mix(vec3(0.05,0.13,0.19),vec3(0.12,0.72,0.78),1.0-smoothstep(-0.018,0.018,d));
    c *= 0.74+0.26*cos(d*30.0);
    c += 0.58*exp(-abs(d)*52.0);
    float mark = big?1.0:max(0.0,1.0-abs(id-z));
    c = mix(c,vec3(1.0,0.64,0.18),mark*(1.0-smoothstep(0.002,0.007,abs(r-(big?0.4:0.47)))));
    fragColor = vec4(r<0.485?c:vec3(0.018,0.04,0.07),1);
}
