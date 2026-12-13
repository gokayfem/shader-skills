// New baseline | four corner heights, lit from a revolving direction.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = 3.0 * fragCoord / iResolution.y;
    vec2 i = floor(p), f = fract(p);
    vec2 u = quinticFade(f), du = quinticFadeDeriv(f);
    float a = hash12(i), b = hash12(i+vec2(1,0));
    float c = hash12(i+vec2(0,1)), d = hash12(i+1.0);
    vec2 slope = du * vec2(mix(b-a,d-c,u.y), mix(c-a,d-b,u.x));
    vec3 n = normalize(vec3(-slope,1.0));
    float t = TAU * fract(iTime/3.0);
    vec3 light = normalize(vec3(cos(t),sin(t),0.68));
    vec3 col = vec3(0.2,0.52,0.64)*(0.08+max(0.0,dot(n,light)));
    fragColor = vec4(linearToSrgb(col),1.0);
}
