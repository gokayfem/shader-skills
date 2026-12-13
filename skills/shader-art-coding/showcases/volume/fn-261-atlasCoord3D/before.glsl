// New baseline — packed density at left, interpolated section at right.
const ivec3 size3 = ivec3(24,24,12);
float density(vec2 address){
    vec2 xy = mod(address,24.0)/24.0 - 0.5;
    float z = dot(floor(address/24.0),vec2(1.0,4.0))/11.0;
    xy -= 0.25*vec2(cos(6.283185*z),sin(6.283185*z));
    return exp(-42.0*dot(xy,xy));
}
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float z = 5.5-5.5*cos(6.283185*fract(iTime/3.0));
    vec2 uv = (p+vec2(0.65,0.0))/vec2(1.92,1.44)+0.5;
    vec3 col = vec3(0.008,0.017,0.036);
    if(all(lessThan(abs(uv-0.5),vec2(0.5)))){
        vec2 a = uv*vec2(96,72);
        float slice = dot(floor(a/24.0),vec2(1,4));
        vec2 edge = abs(fract(a/24.0)-0.5);
        col += density(floor(a)+0.5)*vec3(0.1,0.9,0.76);
        if(max(edge.x,edge.y)>0.48) col += vec3(1.0,0.52,0.1)*max(0.04,1.0-abs(slice-z));
    }
    uv = (p-vec2(1.05,0.0))/1.14+0.5;
    if(all(lessThan(abs(uv-0.5),vec2(0.5)))){
        ivec3 idx = ivec3(uv*24.0,z);
        ivec2 a = atlasCoord3D(idx,size3,4);
        ivec2 b = atlasCoord3D(idx+ivec3(0,0,1),size3,4);
        col += 0.02+vec3(0.1,0.9,0.76)*mix(density(vec2(a)+0.5),density(vec2(b)+0.5),fract(z));
    }
    fragColor=vec4(linearToSrgb(col),1.0);
}
