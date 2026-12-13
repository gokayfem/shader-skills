// New baseline — sparse absorbing bricks, animated illumination.
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 ro=vec3(3,2,-5), f=normalize(-ro), r=normalize(cross(vec3(0,1,0),f));
    vec3 rd=normalize(f*3.5+r*uv.x+cross(f,r)*uv.y);
    vec3 lo=vec3(-1.5,-1,-1), hi=-lo;
    ivec3 dims=ivec3(9,6,6), b,s;
    vec3 nextT,dt;
    vec2 span=volumeBoxBounds(ro,rd,lo,hi,20.0);
    vec3 col=vec3(0.0);
    float trans=1.0;
    if(span.x<span.y){
        float t=span.x;
        brickDdaInit(ro,rd,t,lo,hi,dims,b,s,nextT,dt);
        for(int i=0;i<22;i++){
            if(!brickInBounds(b,dims)||t>=span.y) break;
            float endT=min(span.y,brickDdaNextT(nextT));
            if(hash13(vec3(b))<0.19){
                float a=1.0-exp(-6.0*(endT-t));
                float wave=0.5+0.5*cos(float(b.x)-6.2831853*fract(iTime/3.0));
                col+=trans*a*mix(vec3(.04,.26,.48),vec3(1,.52,.09),wave);
                trans*=1.0-a;
            }
            t=endT;
            brickDdaStep(b,s,nextT,dt);
        }
    }
    fragColor=vec4(linearToSrgb(col+trans*vec3(.007,.016,.034)),1);
}
