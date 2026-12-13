// New baseline • capture and escape in the orbital plane
// The dashed circle is the unstable photon orbit at r = 1.5.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)*4.5/iResolution.y;
    float r = length(p), px = 9.0/iResolution.y;
    vec3 c = vec3(.012,.026,.055);
    c += .22*(1.0-smoothstep(.01,.01+px,abs(r-1.5)))
        *step(0.0,sin(32.0*atan(p.y,p.x+1e-7)));
    for(int j=0;j<7;j++){
        float b = 2.598076 + (float(j)-3.5)*.17;
        vec2 s = vec2(0.0,1.0/b);
        // Project each straight (u,phi) integration segment into the plane.
        vec2 a = vec2(-1.0,.04)*b/.04;
        for(int i=0;i<160;i++){
            vec2 k = nullOrbitRate(s);
            s += .04*nullOrbitRate(s+.02*k);
            float phi = .04*float(i+1);
            if(s.x<=0.0) break;
            vec2 z = vec2(-cos(phi),sin(phi))/s.x;
            vec2 v = z-a;
            float f = clamp(dot(p-a,v)/max(dot(v,v),1e-9),0.0,1.0);
            float d = length(p-a-f*v);
            float pulse = pow(.5+.5*cos(3.0*(phi+.04*(f-1.0))-6.2831853*iTime/3.0),12.0);
            c = max(c,(b<2.598076?vec3(1,.37,.1):vec3(.16,.81,1))
                    *(.55+.45*pulse)*(1.0-smoothstep(.01,.01+px,d)));
            a=z;
            if(s.x>=1.0) break;
        }
    }
    fragColor=vec4(c*smoothstep(1.0,1.0+px,r),1);
}
