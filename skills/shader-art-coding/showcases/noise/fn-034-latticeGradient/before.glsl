// New baseline — fixed unit vectors. A moving light probes their dot products.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (fragCoord - 0.5*iResolution.xy)*7.0/iResolution.y;
    vec2 cell = floor(p+0.5);
    vec2 g = latticeGradient(cell);
    vec2 q = p-cell;
    float t = TAU*fract(iTime/3.0);
    float light = 0.5+0.5*dot(g, vec2(cos(t),sin(t)));
    float d = length(q-g*clamp(dot(q,g),0.0,0.36));
    d = min(d-0.016,length(q-0.36*g)-0.049);
    float aa = 6.0/iResolution.y;
    vec3 col = vec3(0.035,0.065,0.11);
    col += 0.1*(1.0-smoothstep(0.0,aa*1.5,abs(length(q)-0.36)));
    col = mix(col,mix(vec3(0.22,0.42,0.55),vec3(1.0,0.78,0.3),light),
              1.0-smoothstep(-aa,aa,d));
    fragColor=vec4(col,1.0);
}
