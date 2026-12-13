// Initialize from the emitter, then apply one Jacobi radiosity iteration per feedback step.
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    ivec2 id=ivec2(fragCoord);
    fragColor=vec4(0,0,0,1);
    if(id.x>=20 || id.y>=4) return;
    vec3 p,n,albedo;float area;
    roomPatch(id,p,n,albedo,area);
    // Integrate over the receiver too. Frame zero never reads history.
    vec3 incoming=vec3(0.0);
    for(int y=0;y<3;y++) for(int x=0;x<3;x++){
        vec3 q=p+patchOffset(id.x/4,(vec2(x,y)-1.0)/3.0);
        incoming+=softPanel(q,n);
        if(iFrame>0) incoming+=gatherRoom(q,n);
    }
    fragColor=vec4(albedo*incoming/9.0,1.0);
}
