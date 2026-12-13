// New baseline — look up through a gently rippling water surface.
// White sky inside Snell's window, blue pool reflected outside it.
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t=6.2831853*iTime/3.0;
    vec3 ray=normalize(vec3(uv,0.9));
    vec3 n=normalize(vec3(0.07*sin(6.0*uv.x-t),0.05*cos(8.0*uv.y+t),1.0));
    float F=fresnelDielectric(dot(ray,n),1.333,1.0);
    vec3 pool=vec3(0.01,0.12,0.18)*(0.8+0.2*cos(15.0*reflect(ray,n).x));
    fragColor=vec4(linearToSrgb(mix(vec3(0.9,0.98,1.0),pool,F)),1.0);
}
