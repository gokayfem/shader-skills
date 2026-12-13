// New baseline — a moving 9 x 5 cache over a fixed grid.
// Gold cells are new, mint cells survived from the previous window.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (fragCoord - 0.5*iResolution.xy)*9.0/iResolution.y + 0.5;
    ivec2 cell = ivec2(floor(p));
    float phase = 6.2831853*fract(iTime/3.0);
    ivec2 origin = ivec2(round(vec2(3.0*cos(phase),sin(phase))))-ivec2(4,2);
    ivec2 previous = ivec2(round(vec2(3.0*cos(phase-0.65),sin(phase-0.65))))-ivec2(4,2);
    ivec2 dim = ivec2(9,5);
    vec3 color = vec3(0.10,0.16,0.21);
    if (foliageCellInWindow(cell,origin,dim)) {
        bool retained = foliageCellInWindow(cell,previous,dim);
        color = retained ? vec3(0.23,0.76,0.68) : vec3(1.0,0.62,0.16);
    }
    vec2 q = abs(fract(p)-0.5);
    fragColor = vec4(color*(1.0-smoothstep(0.45,0.48,max(q.x,q.y))),1.0);
}
