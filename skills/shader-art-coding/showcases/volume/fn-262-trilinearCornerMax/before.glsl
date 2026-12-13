// New baseline | left: trilinear section, right: exact cell ceilings.
float nodeDensity(vec3 p) {
    return max(0., 1.-length(p-vec3(4.,4.,1.))*0.22)*hash13(p);
}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (fragCoord-.5*iResolution.xy)/iResolution.y;
    vec2 p = (uv-vec2(sign(uv.x)*.438,0.))*10.+4.;
    vec2 f = fract(p);
    vec3 k = vec3(floor(p),0.);
    vec3 x = vec3(1,0,0), y=x.zxy, z=x.yzx;
    float a=nodeDensity(k), b=nodeDensity(k+x), c=nodeDensity(k+y), d=nodeDensity(k+x+y);
    float e=nodeDensity(k+z), g=nodeDensity(k+x+z), h=nodeDensity(k+y+z), j=nodeDensity(k+x+y+z);
    float ceiling = trilinearCornerMax(a,b,c,d,e,g,h,j);
    float low=mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
    float high=mix(mix(e,g,f.x),mix(h,j,f.x),f.y);
    float density=mix(low,high,.5-.5*cos(TAU*iTime/3.));
    float v=uv.x<0.?density:ceiling;
    vec3 col=vec3(.025,.055,.09);
    vec2 edge=min(f,1.-f);
    if(max(abs(p.x-4.),abs(p.y-4.))<4.)
        col+=vec3(.4,1.,.85)*sqrt(v)*smoothstep(0.,.035,min(edge.x,edge.y));
    if(density>ceiling+.000001) col=vec3(1,0,0);
    fragColor=vec4(col,1.);
}
