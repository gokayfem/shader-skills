// New baseline • moving tracers in a slice of the 3D velocity field.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (fragCoord-0.5*iResolution.xy)*16.0/iResolution.y;
    vec2 id = floor(p);
    vec3 v = curlNoise(vec3(id*0.22, 1.35));
    float age = fract(iTime/3.0+hash12(id));
    vec2 q = fract(p)-0.5;
    vec2 d = 0.39*v.xy/(1.0+length(v.xy));
    float u = clamp(dot(q,d)/max(dot(d,d),0.00001),-1.0,1.0);
    float line = 1.0-smoothstep(0.012,0.05,length(q-u*d));
    float dotMask = 1.0-smoothstep(0.055,0.10,length(q-(2.0*age-1.0)*d));
    vec3 ink = mix(vec3(1,.36,.13),vec3(.12,.86,1),smoothstep(-1.0,1.0,v.z));
    fragColor = vec4(vec3(.025,.046,.08)+ink*(.32*line+dotMask*sin(3.141593*age)),1);
}
