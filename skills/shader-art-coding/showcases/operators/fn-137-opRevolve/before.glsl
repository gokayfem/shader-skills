// New baseline · sweep a rounded rectangular section around Y.
float offsetRadius;
vec2 map(vec3 p) {
    vec2 q = opRevolve(p, offsetRadius);
    return vec2(sdBox(q, vec2(.13,.20))-.055,1.);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    offsetRadius=.87+.21*sin(6.2831853*iTime/3.);
    vec3 ro=vec3(uv.x, .7*uv.y,-.71414284*uv.y)*1.1;
    vec3 rd=vec3(0.,-.71414284,-.7);
    vec3 p=ro-3.*rd;
    vec3 c=vec3(.024,.04,.06);
    for(int i=0;i<80;i++){
        float d=map(p).x;
        if(d<.0004){
            vec3 n=calcNormal(p,.001);
            c=vec3(.09,.58,.63)*(.17+.83*max(0.,dot(n,normalize(vec3(-.6,1,.45)))));
            break;
        }
        p+=rd*d;
        if(d>6.) break;
    }
    fragColor=vec4(linearToSrgb(c),1.);
}
