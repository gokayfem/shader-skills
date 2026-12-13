// Nocturne • pinned barrel music box
// @render time=0.35
// World units. The anchor sits 0.03 inside the drum.
const float pitch=0.30, R=1.65, pinEnd=1.86, wire=0.042;
const float cycle=6.283185307;
float phase;
vec2 closer(vec2 a,vec2 b){return a.x<b.x?a:b;}
float note(float k,float angle){
    float period=cycle/(3.0+mod(k,3.0));
    return angle+period*(0.5-fract((angle-phase)/period+0.5-hash11(k+31.0)));
}
float lift(float a){
    // The crown slides under the spring, then rolls off its free edge.
    float release=acos((1.30-wire)/pinEnd);
    float peak=sqrt((pinEnd+wire)*(pinEnd+wire)-1.30*1.30)-1.22;
    if(a<release){
        float dy=pinEnd*cos(a)-1.30;
        if(dy < -wire*1.30/(pinEnd+wire)) return peak+0.001;
        float z=pinEnd*sin(a)+sqrt(max(0.0,wire*wire-min(dy,0.0)*min(dy,0.0)));
        float u=1.0-max(dy,0.0)/2.42;
        // Correct for reduced deflection inward from the end.
        float rise=max(0.0,z-1.22)/(u*u);
        return rise+0.001*smoothstep(0.0,0.14,rise);
    }
    float x=a-release;
    // Decaying free vibration. Fade to zero before the nearest pin changes.
    return (peak+0.001)*cos(33.0*x)*exp(-9.0*x)*(1.0-smoothstep(0.41,0.56,x));
}

// Pin, burnished swage, scored barrel and spring steel.
vec2 map(vec3 p){
    vec2 q=p.yz-vec2(1.12,0.0);
    float drum=length(q)-R;
    float k=floor(p.x/pitch+0.5);
    float x=p.x-k*pitch;
    float score=0.0014*smoothstep(0.142,0.15,abs(x));
    vec2 h=vec2(drum+score,1.0);
    if(drum<0.54 && drum> -0.3){
        float a=note(k,atan(q.y,-q.x));
        vec2 axis=vec2(-cos(a),sin(a));
        vec3 local=vec3(x,q);
        float pin=sdCapsule(local,vec3(0.0,axis*1.62),vec3(0.0,axis*pinEnd),wire);
        h=closer(h,vec2(pin,2.0));
        float seat=length(vec2(x,dot(q,vec2(axis.y,-axis.x))));
        float ring=length(vec2(seat-0.058,dot(axis,q)-R+0.004))-0.016;
        h=closer(h,vec2(ring,4.0));
        h.x=min(h.x,max(drum-0.26,0.075));
    }else h.x=min(h.x,drum-0.26);
    if(p.y<0.1){
        float u=clamp((p.y+2.6)/2.42,0.0,1.0);
        float bend=lift(note(k,0.81))*u*u;
        vec3 t=vec3(x,p.y+1.58,p.z-1.28-bend);
        float taper=smoothstep(-0.71,-0.19,p.y);
        // Slightly different stock gauges keep the strike plane common.
        float gauge=0.022*(hash11(91.0+k)-0.5);
        t.z-=0.5*gauge;
        float tooth=sdRoundBox(t,vec3(0.129-0.053*taper,1.4,0.06+0.5*gauge),0.012);
        // Broad ground facet and a relieved shoulder on each tine.
        tooth=max(tooth,(abs(x)+t.z-0.166-0.5*gauge+0.053*taper)*0.707);
        tooth=max(tooth,t.z-0.06-0.5*gauge+0.018*smoothstep(-0.33,-0.17,p.y));
        h=closer(h,vec2(tooth,3.0));
        h.x=min(h.x,max(0.17-abs(x),max(p.z-1.53,1.08-p.z)));
    }else h.x=min(h.x,p.y+0.18);
    return h;
}
float shadow(vec3 p,vec3 l){
    float t=0.008,s=1.0;
    for(int i=0;i<32;i++){
        float d=map(p+t*l).x;
        s=min(s,6.0*d/t);
        t+=max(d,0.003);
        if(s<0.01||t>0.65)break;
    }
    return clamp(s,0.0,1.0);
}
float sq(float a){return a*a;}
vec3 room(vec3 r,float rough){
    float u=r.y-0.29*r.x;
    vec3 c=vec3(0.022,0.027,0.045)+vec3(0.1,0.13,0.18)*max(r.y,0.0);
    c+=vec3(5.8,5.1,4.1)*exp(-sq((u+0.61)/(0.079+rough)))*smoothstep(-0.9,0.2,r.x);
    c+=vec3(3.8,5.2,7.1)*exp(-sq((r.x+0.78)/(0.084+rough)))*smoothstep(-0.72,0.04,r.y);
    c+=vec3(3.7,1.54,0.51)*exp(-sq((r.x-0.8)/(0.065+rough)));
    c+=vec3(2.8,2.4,2.1)*exp(-sq((u-0.18)/(0.024+rough)))*smoothstep(-0.7,0.33,-r.x);
    return c;
}
// Trace local reflections into adjacent metal. The distant room is analytic.
vec3 bounce(vec3 p,vec3 r,vec3 env){
    float t=0.005;
    for(int i=0;i<36;i++){
        vec3 b=p+r*t;
        vec2 hit=map(b);
        if(hit.x<0.001){
            vec3 bn=calcNormal(b,0.001);
            vec3 metal=hit.y==1.0?vec3(0.96,0.41,0.085):vec3(0.53,0.6,0.68);
            vec3 light=room(reflect(r,bn),0.09);
            return mix(metal*(0.038+0.23*light),env,smoothstep(0.28,0.86,t));
        }
        t+=hit.x*0.92;
        if(t>0.92)break;
    }
    return env;
}
vec3 shade(vec3 p,vec3 rd,float id){
    vec3 N=calcNormal(p,0.001);
    float k=floor(p.x/pitch+0.5);
    float x=p.x-k*pitch;
    vec2 q=p.yz-vec2(1.12,0.0);
    float angle=atan(q.y,-q.x);
    vec2 rolled=vec2(R*cos(angle-phase),R*sin(angle-phase));
    bool brass=id<1.5||id>3.5;
    vec3 uv=id==3.0?vec3(p.x,p.y,p.z-lift(note(k,0.81))*sq(clamp((p.y+2.6)/2.42,0.0,1.0))):vec3(p.x,rolled*(length(q)/R));
    float oxide=valueNoise(uv*6.0)*0.55+valueNoise(uv*28.0)*0.3+valueNoise(uv*110.0)*0.15;
    float grain=valueNoise(uv*vec3(190.0,13.0,13.0));
    float line=valueNoise(uv*vec3(89.0,1.7,1.7));
    float pits=valueNoise(uv*175.0);
    float patina=smoothstep(0.57,0.85,oxide);
    vec3 tint=brass?mix(vec3(1.0,0.48,0.115),vec3(0.42,0.17,0.048),patina):vec3(0.58,0.66,0.76);
    tint*=0.55+0.51*grain+0.34*line;
    // Fine draw marks and cross-grain wear at the striking edge.
    float wear=smoothstep(-0.39,-0.16,p.y);
    if(id==3.0){
        grain=mix(grain,valueNoise(vec2(p.y*185.0,p.x*12.0)),wear);
        tint*=mix(vec3(0.51,0.62,0.74),vec3(1.26,1.21,1.13),wear);
    }
    float rough=0.012+0.046*oxide;
    vec3 n=normalize(N+vec3(0.083*(grain-0.5)+0.043*(line-0.5),0.036*(pits-0.5),0.0));
    vec3 r=reflect(rd,n);
    vec3 l=normalize(vec3(-0.58,0.26,0.86));
    float s=shadow(p+N*0.003,l);
    float ao=1.0;
    for(int j=1;j<=3;j++){
        float t=0.038*float(j);
        ao*=0.4+0.6*clamp(map(p+t*N).x/t,0.0,1.0);
    }
    vec3 c=room(r,rough);
    if(id==2.0) c+=vec3(0.35,0.48,0.61)*smoothstep(0.23,0.89,r.z);
    if(id==3.0){
        c+=vec3(0.58,0.32,0.19)*exp(-sq((r.x+0.42)/0.084))*smoothstep(-0.68,0.2,r.y);
        tint*=0.59+0.51*hash11(37.0+k);
    }
    if(id==1.0){
        tint*=1.0-0.31*smoothstep(0.14,0.15,abs(x));
        float a=note(k,angle);
        float socket=length(vec2(x,R*(a-angle)));
        tint*=0.36+0.64*smoothstep(0.06,0.113,socket);
    }
    c=bounce(p+N*0.003,r,c);
    float fresnel=pow(clamp(1.0+dot(rd,N),0.0,1.0),5.0);
    return ao*mix(tint,vec3(0.95),fresnel)*(c*mix(0.24,1.0,s)+0.09*s*max(dot(n,l),0.0)+0.009);
}
vec3 scene(vec2 uv,vec2 lens){
    vec3 eye=normalize(vec3(0.81+0.045*cos(phase),0.045,1.0));
    vec3 right=normalize(cross(vec3(0.0,1.0,0.0),eye));
    vec3 up=cross(eye,right);
    uv=mat2(0.964,-0.266,0.266,0.964)*uv;
    vec3 focus=vec3(0.09*sin(phase),-0.005,1.36);
    vec3 ro=focus+eye*7.0+0.038*(lens.x*right+lens.y*up);
    vec3 rd=normalize(focus+1.065*(uv.x*right+uv.y*up)-ro);
    float t=(2.0-ro.z)/rd.z;
    for(int i=0;i<115;i++){
        vec3 p=ro+t*rd;
        vec2 h=map(p);
        if(h.x<0.00035)return shade(p,rd,h.y);
        t+=h.x*0.87;
        if(p.z<0.0)break;
    }
    return vec3(0.012,0.004,0.003);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=cycle*fract(iTime/3.0);
    vec3 c=vec3(0.0);
    const int samples=24;
    float rot=cycle*hash12(fragCoord);
    for(int j=0;j<samples;j++){
        float a=2.399963*float(j)+rot;
        vec2 lens=sqrt((float(j)+0.5)/float(samples))*vec2(cos(a),sin(a));
        vec2 off=fract(vec2(0.754878,0.56984)*float(j)+0.35)-0.5;
        vec2 uv=(2.0*(fragCoord+off)-iResolution.xy)/iResolution.y;
        c+=tonemapAgX(scene(uv,lens)*(0.92-0.11*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(c/float(samples))+ditherTPDF(fragCoord,0),1.0);
}
