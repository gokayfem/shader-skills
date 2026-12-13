// New baseline — one standard-deviation surface under an orthographic camera.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float a = 0.8*sin(6.2831853*iTime/3.0);
    vec3 u = vec3(0.8660254,0.5,0.0);
    vec3 v = vec3(-0.5*cos(a),0.8660254*cos(a),sin(a));
    mat3 basis = mat3(u,v,cross(u,v));
    vec3 sigma = vec3(1.14,0.51,0.23);
    mat3 Q = inverse(splatCov3D(basis,sigma));
    vec3 o = vec3(p,0.0);
    float b = dot(Q[2],o);
    float h = b*b-Q[2].z*(dot(o,Q*o)-1.0);
    vec3 col = vec3(0.016,0.024,0.036);
    if(h>0.0){
        o.z = (sqrt(h)-b)/Q[2].z;
        vec3 n = normalize(Q*o);
        col = vec3(0.06,0.55,0.72)*(0.14+max(0.0,dot(n,normalize(vec3(-1,2,2)))));
    }
    fragColor = vec4(linearToSrgb(col),1.0);
}
