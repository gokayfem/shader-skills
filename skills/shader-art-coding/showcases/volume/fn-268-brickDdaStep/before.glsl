// New baseline — sparse voxel wave, with one color per entry axis.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 rd = normalize(vec3(.35,.62,-1.0));
    vec3 right = normalize(cross(rd,vec3(0,0,1)));
    vec3 ro = 4.8*(uv.x*right+uv.y*cross(right,rd))-9.0*rd;
    ivec3 brick, stepDir;
    vec3 tNext,tDelta;
    brickDdaInit(ro,rd,0.0,vec3(-16),vec3(16),ivec3(32),brick,stepDir,tNext,tDelta);
    vec3 col=vec3(.012,.022,.04);
    float t=0.0;
    for(int i=0;i<48 && brickInBounds(brick,ivec3(32));i++){
        vec3 p=vec3(brick)-15.5;
        float h=1.4*sin(length(p.xy)*1.5-6.2831853*iTime/3.0);
        if(length(p.xy)<5.0 && abs(p.z-h)<.5 && brickDdaNextT(tNext)>t){
            vec3 q=abs(ro+rd*t-p);
            col=q.z>=max(q.x,q.y)?vec3(1,.52,.15):q.x>q.y?vec3(.14,.38,.55):vec3(.05,.18,.25);
            break;
        }
        t=brickDdaNextT(tNext);
        brickDdaStep(brick,stepDir,tNext,tDelta);
    }
    fragColor=vec4(linearToSrgb(col),1);
}
