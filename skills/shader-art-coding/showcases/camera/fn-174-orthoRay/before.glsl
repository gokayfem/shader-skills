// New baseline – identical square cards moving along parallel sight lines.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    vec3 ro = vec3(0.0, -3.0, 4.0), rd;
    mat3 cam = cameraMatrix(ro, vec3(0), 0.0);
    orthoRay(cam, uv, 1.0, ro, rd);
    vec3 c = vec3(.09,.12,.17);
    for(int i=-1;i<=1;i++){
        float k=float(i);
        float z=.58*k*sin(TAU*iTime/3.0+.3);
        vec2 p=(ro+rd*((z-ro.z)/rd.z)).xy-vec2(k*.98,0);
        float d=max(abs(p.x),abs(p.y));
        if(d<.42) c=mix(vec3(.24,.78,.82),vec3(1,.61,.21),.5+.5*k)*(.8+.3*z);
        if(abs(d-.34)<.012)c=vec3(.12);
    }
    fragColor=vec4(c,1);
}
