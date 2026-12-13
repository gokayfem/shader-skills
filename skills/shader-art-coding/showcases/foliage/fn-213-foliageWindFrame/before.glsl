// New baseline — angled reeds. Left to right: zero, axial, oblique wind.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (fragCoord - .5*iResolution.xy)/iResolution.y;
    float phase = 6.2831853 * fract(iTime/3.);
    vec3 col = vec3(.035,.06,.09);
    for(int i=0;i<3;i++){
        vec3 axis = vec3(-.17,.95,.21);
        vec3 wind = i==0 ? vec3(0) : (i==1 ? axis : vec3(1,.3,.6));
        mat3 frame = foliageWindFrame(axis,wind);
        float amount = length(cross(frame[2],wind))*(.16+.14*sin(phase));
        vec2 root = vec2(.5*float(i-1),-.36);
        vec2 a = root;
        for(int j=1;j<=20;j++){
            float t = float(j)/20.;
            vec2 b = root + (frame*vec3(0,amount*t*t,.73*t)).xy;
            vec2 v = b-a;
            float d = length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.,1.));
            col = mix(col,vec3(.48,.85,.64),1.-smoothstep(.0,.004,d-.021*(1.-t)));
            a=b;
        }
        col=mix(col,vec3(1,.63,.21),1.-smoothstep(.019,.023,length(p-root)));
    }
    fragColor=vec4(col,1);
}
