// New baseline — fixed sky chart viewed through a yawing camera.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    float aspect = iResolution.x/iResolution.y;
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float a = 0.22*sin(6.2831853*mod(iTime,3.0)/3.0);
    mat3 view = mat3(cos(a),0,-sin(a), 0,1,0, sin(a),0,cos(a));
    vec3 rd = normalize(view*vec3(p,2.2));
    vec3 chart = temporalProjectDirection(rd,mat3(1.0),1.4,aspect);
    vec2 q = (chart.xy-0.5)*vec2(aspect,1);
    vec2 grid = abs(fract(8.0*q+0.5)-0.5);
    float line = 1.0-smoothstep(0.0,9.0/iResolution.y,min(grid.x,grid.y));
    vec3 col = mix(vec3(.04,.09,.18),vec3(.17,.46,.59),line);
    float sun = 1.0-smoothstep(.067,.067+1.0/iResolution.y,length(q-vec2(.125,.125)));
    fragColor = vec4(chart.z>0.0 ? mix(col,vec3(1,.84,.49),sun) : vec3(0),1);
}
