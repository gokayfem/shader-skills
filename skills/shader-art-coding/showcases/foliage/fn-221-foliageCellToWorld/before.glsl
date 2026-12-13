// New baseline • a moving toroidal window over a fixed contact mark.
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    float t = 6.2831853 * fract(iTime/3.0);
    ivec2 dim = ivec2(16,9);
    vec2 p = fragCoord/iResolution.xy * vec2(dim);
    ivec2 originCell = ivec2(-8,-5)+ivec2(round(vec2(4,2)*vec2(cos(t),sin(t))));
    ivec2 texel = foliageToroidalTexel(originCell+ivec2(p),dim);
    ivec2 world = foliageCellToWorld(texel,originCell,dim);
    vec2 local = fract(p)-0.5;
    float mark = 1.0-smoothstep(0.0,3.3,length(vec2(world)));
    vec3 ink = mix(vec3(.08,.23,.32)*(.65+hash12(vec2(world))),vec3(1,.54,.14),mark);
    if(texel.x==0 || texel.y==0) ink += vec3(.07,.27,.25);
    fragColor=vec4(ink*(1.0-smoothstep(.44,.46,max(abs(local.x),abs(local.y)))),1);
}
