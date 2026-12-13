// New baseline: integrate a travelling pulse through a finite grid.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 rd=normalize(vec3(.46,-.38,-1.0));
    vec3 right=normalize(cross(rd,vec3(0,1,0)));
    vec3 ro=4.0*(right*uv.x+cross(right,rd)*uv.y)-16.0*rd;
    ivec3 dims=ivec3(9,4,5), cell, stepDir;
    vec3 halfSize=.5*vec3(dims), nextT, delta;
    vec2 span=volumeBoxBounds(ro,rd,-halfSize,halfSize,40.0);
    vec3 col=vec3(.014,.024,.05);
    if(span.y>span.x){
        float t=span.x;
        brickDdaInit(ro,rd,t,-halfSize,halfSize,dims,cell,stepDir,nextT,delta);
        for(int i=0;i<20;i++){
            if(!brickInBounds(cell,dims)) break;
            float endT=brickDdaNextT(nextT);
            float pulse=pow(.5+.5*cos(float(cell.x)*.6-iTime*6.2831853/3.0),8.0);
            col+=(endT-t)*mix(vec3(.018,.068,.12),vec3(.72,.18,.02),pulse);
            t=endT;
            brickDdaStep(cell,stepDir,nextT,delta);
        }
    }
    fragColor=vec4(linearToSrgb(tonemapAgX(col)),1);
}
