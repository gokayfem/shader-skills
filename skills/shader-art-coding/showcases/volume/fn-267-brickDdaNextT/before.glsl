// New baseline — an illuminated 5 x 3 x 4 absorption grid.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 rd = normalize(vec3(0.48,-0.47,1.0));
    vec3 right = normalize(cross(vec3(0,1,0),rd));
    vec3 ro = -5.0*rd + 2.55*(right*uv.x+cross(rd,right)*uv.y);
    ivec3 dims = ivec3(5,3,4);
    vec3 box = vec3(dims)*0.5;
    vec2 span = volumeBoxBounds(ro,rd,-box,box,10.0);
    vec3 col = vec3(0);
    float T = 1.0;
    if(span.y>span.x){
        ivec3 cell, dir;
        vec3 tNext, delta;
        float t = span.x;
        brickDdaInit(ro,rd,t,-box,box,dims,cell,dir,tNext,delta);
        for(int i=0;i<12;i++){
            float endT = min(span.y,brickDdaNextT(tNext));
            float lengthInCell = max(0.0,endT-t);
            float wave = 0.5+0.5*cos(6.2831853*iTime/3.0-1.25*float(cell.x+cell.z));
            float opacity = 1.0-exp(-lengthInCell*(0.08+wave*wave));
            col += T*opacity*mix(vec3(0.02,0.28,0.49),vec3(1.0,0.34,0.04),wave*wave);
            T *= 1.0-opacity;
            if(endT>=span.y) break;
            t = endT;
            brickDdaStep(cell,dir,tNext,delta);
        }
    }
    fragColor=vec4(linearToSrgb(col+T*vec3(0.009,0.018,0.035)),1);
}
