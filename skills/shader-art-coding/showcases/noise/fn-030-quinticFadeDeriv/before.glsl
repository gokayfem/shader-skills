// New baseline — three delayed samples of the quintic slope.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    vec3 delay = vec3(0.0,0.12,0.24);
    vec3 x = fract(uv.x-delay);
    vec3 y = 0.12 + 0.4*quinticFadeDeriv(x);
    float t = fract(iTime/3.0);
    vec3 sampleY = 0.12 + 0.4*quinticFadeDeriv(fract(t-delay));
    vec3 dist = abs(uv.y-y)/sqrt(1.0+pow(abs(24.0*x*(x-1.0)*(2.0*x-1.0)*iResolution.y/iResolution.x),vec3(2.0)));
    vec3 dots = (uv.y-sampleY)*iResolution.y;
    float dx = (uv.x-t)*iResolution.x;
    vec3 ink = 1.0-smoothstep(vec3(0.9),vec3(2.0),dist*iResolution.y);
    ink = max(ink,1.0-smoothstep(vec3(5.0),vec3(6.0),sqrt(dx*dx+dots*dots)));
    fragColor = vec4(vec3(.035,.055,.09)+ink.r*vec3(1,.38,.15)+ink.g*vec3(.08,.9,.72)+ink.b*vec3(.35,.51,1),1);
}
