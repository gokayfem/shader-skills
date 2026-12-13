// The passementerie bench | silk under torsion
// @render time=0.32
const float pitch=3.9, tension=.83;
float phase,rate,roll;
float twistL(float r){
    float a=abs(rate)*r;
    return .5*a+sqrt(1.+.25*a*a);
}
float ring(vec2 q,vec2 b,float r){
    vec2 d=abs(q)-b+r;
    return min(max(d.x,d.y),0.)+length(max(d,0.))-r;
}
float ply(vec3 f,float y){
    return atan(f.y,f.x+1.e-7)+y*6.7+.052*sin(9.*y+f.z)+.016*sin(21.*y+3.*f.z);
}
// Evaluate each exposed ply independently so the relief meets at a real crease.
float relief(vec3 f,float y){
    float r=length(f.xy);
    if(r>=.233 || r<=.17)return r-.205;
    float a=ply(f,y);
    float wave=.5+.5*cos(17.*a+.36*sin(5.*a+y*3.));
    float fine=.5+.5*sin(39.*a+.6*cos(6.*a-4.*y));
    return r-.205+(.005*wave*wave+.00155*fine*fine)
           *smoothstep(.17,.19,r)*(1.-smoothstep(.21,.233,r));
}
vec3 yarn(vec3 p,out float d){
    p.xz=rot2(roll)*p.xz;
    vec3 q=domTwist(p,rate);
    vec2 a=q.xz;
    vec2 b=vec2(-.5*a.x+.8660254*a.y,-.8660254*a.x-.5*a.y);
    vec2 c=-a-b;
    vec2 offset=vec2(.213,0.);
    vec3 f=vec3(a-offset,0.);
    vec3 g=vec3(b-offset,1.);
    vec3 h=vec3(c-offset,2.);
    d=relief(f,p.y);
    float dg=relief(g,p.y),dh=relief(h,p.y);
    if(dg<d){d=dg;f=g;}
    if(dh<d){d=dh;f=h;}
    return f;
}
vec2 map(vec3 p){
    float d;
    vec3 f=yarn(p,d);
    // The twist bound covers every ply (.213 + .205 < .42).
    // Additional margin for the varying cross section, then a cylinder skip.
    d/=1.74*twistL(.42);
    d=max(d,length(p.xz)-.419);
    vec2 q=vec2(length(p.xz),abs(p.y)-1.09);
    vec2 m=vec2(max(d,q.y-.06),f.z);
    float h=ring(q-vec2(.244,.22),vec2(.244,.22),.032);
    h=min(h,ring(q-vec2(.25,.058),vec2(.265,.041),.018));
    h=min(h,ring(q-vec2(.25,.36),vec2(.265,.033),.014));
    h=min(h,ring(q-vec2(.25,.134),vec2(.25,.012),.008));
    h=min(h,ring(q-vec2(.25,.29),vec2(.25,.012),.008));
    h=min(h,max(q.x-.409,.4-q.y));
    if(h<m.x)m=vec2(h,3.);
    return m;
}
vec3 normalAt(vec3 p){
    vec2 e=vec2(.00045,0.);
    return normalize(vec3(map(p+e.xyy).x-map(p-e.xyy).x,
        map(p+e.yxy).x-map(p-e.yxy).x,map(p+e.yyx).x-map(p-e.yyx).x));
}
float shade(vec3 p,vec3 l){
    float v=1.,t=.006;
    for(int i=0;i<32;i++){
        float h=map(p+l*t).x;
        v=min(v,15.*h/t);
        t+=max(.003,h);
        if(v<.01||t>1.3)break;
    }
    return smoothstep(0.,1.,v);
}
// Long softboxes, dark flags and a narrow warm window
vec3 studio(vec3 r,float blur){
    float x=r.x+.18*r.y;
    vec3 c=vec3(.028,.023,.021)+vec3(.31,.21,.13)*smoothstep(-.45,.7,-r.z);
    c+=vec3(5.,3.8,2.8)*smoothstep(.53-blur,.6+blur,x)*(1.-smoothstep(.84-blur,.92+blur,x));
    c+=vec3(.92,1.45,2.)*smoothstep(.4-blur,.78+blur,-x);
    c+=vec3(3.2)*exp(-abs(x-.17)*26./(1.+6.*blur));
    c+=vec3(.95,.59,.32)*exp(-abs(x+.24)*18.);
    return c;
}
vec3 brocade(vec2 q){
    vec2 w=rot2(-.48)*q;
    float line=w.x+.115*sin(w.y*3.+w.x*2.)+.09*sin(w.x*5.);
    float folds=pow(.5+.5*cos(9.*line),2.)+.32;
    float seam=abs(line+.99);
    float thread=exp(-55.*abs(seam-.065))+exp(-49.*seam);
    float oc=smoothstep(.08,1.04,abs(q.x-.31));
    vec3 c=vec3(.012,.043,.054)*folds*(.73+.38*valueNoise(w*12.)+.13*valueNoise(w*33.));
    return (c+thread*vec3(.18,.095,.035))*(.065+.93*oc);
}
vec3 metal(vec3 p,vec3 n,vec3 rd,float ao){
    float y=abs(p.y)-1.09;
    // Rigid chucks follow the field at the two mouths.
    float angle=atan(p.z,p.x)+rate*sign(p.y)*1.09+roll;
    vec2 u=vec2(sin(angle)*1.35+.4*cos(angle),y);
    float turn=valueNoise(u*vec2(4.,390.));
    float tarnish=valueNoise(u*vec2(6.,12.))*.55+.45*valueNoise(u*vec2(31.,68.));
    float bruise=valueNoise(u*vec2(84.,164.));
    vec3 tint=vec3(.92,.51,.19);
    float blur=.026+.085*tarnish;
    float dark=1.;
    if(y>.44){tint=vec3(.075,.115,.145);blur=.16;}
    // Narrow diagonal knurl between the rolled edges.
    if(y>.098 && y<.122){
        float tooth=sin(104.*angle+108.*y);
        n=normalize(n+.32*tooth*vec3(-p.z,sign(p.y)*.25,p.x));
        dark=.71+.22*tooth;
    }
    if(y>.143&&y<.281){
        vec2 g=vec2(fract(angle*4.456338)-.5,(y-.212)*7.3);
        float diamond=abs(g.x)+abs(g.y);
        float wire=1.-smoothstep(.027,.075,abs(diamond-.49));
        wire=max(wire,1.-smoothstep(.086,.127,length(g)));
        tint=mix(vec3(.008,.085,.081),tint,wire);
        dark=.64+.36*wire;
        n=normalize(n+.19*sign(diamond-.49)*wire*vec3(-p.z*sign(g.x),sign(p.y*g.y),p.x*sign(g.x)));
    }
    n=normalize(n+vec3(.044*(bruise-.5),.098*(turn-.5),0.));
    vec3 r=reflect(rd,n);
    float fres=pow(1.-clamp(dot(n,-rd),0.,1.),4.);
    vec3 c=studio(r,blur)*mix(tint,vec3(.92),fres);
    return c*ao*dark*(.71+.37*turn+.19*bruise)*(1.-.46*smoothstep(.62,.89,tarnish));
}
vec3 scene(vec2 uv){
    vec3 p=vec3(rot2(1.262)*uv,1.);
    vec3 rd=vec3(0.,0.,-1.);
    p.yz=rot2(.106)*p.yz;
    rd.yz=rot2(.106)*rd.yz;
    vec2 m;
    for(int i=0;i<220;i++){
        m=map(p);
        if(m.x<.00013||p.z<-.6)break;
        p+=rd*m.x;
    }
    if(m.x>.00026)return brocade(p.xy+rd.xy*(-.56-p.z)/rd.z);
    vec3 n=normalAt(p);
    vec3 l=normalize(vec3(-.86,-.38,.49));
    float sh=shade(p+n*.003,l);
    float ao=clamp(map(p+n*.085).x/.085*mix(1.74*twistL(.42),1.,step(2.5,m.y)),.035,1.);
    if(m.y>2.5)return metal(p,n,rd,ao)*(.66+.34*sh);
    float unusedDistance;
    vec3 f=yarn(p,unusedDistance);
    float a=ply(f,p.y);
    vec2 st=vec2(cos(a),sin(a));
    float fiber=valueNoise(vec3(73.*st,p.y*10.));
    float slub=valueNoise(vec3(st*13.,p.y*4.));
    vec3 dye=f.z<.5?vec3(.64,.019,.007):f.z<1.5?vec3(.91,.51,.19):vec3(.38,.004,.019);
    // Tangent along a filament at constant ply phase
    vec2 v=rot2(2.0943951*f.z-rate*p.y-roll)*f.xy;
    vec3 t=normalize(vec3(rate*p.z+6.7*v.y,1.,-rate*p.x-6.7*v.x));
    vec3 h=normalize(l-rd);
    n=normalize(n+.69*(fiber-.5)*cross(t,n));
    float nl=max(dot(n,l),0.);
    float spec=pow(max(dot(n,h),0.),8.)*exp(-8.*dot(t,h)*dot(t,h));
    float filament=valueNoise(vec3(st*42.,p.y*3.));
    float sheen=pow(1.-clamp(dot(n,-rd),0.,1.),2.);
    vec3 c=dye*(.42+.73*fiber+.32*slub+.39*filament)*(.09+sh*(2.1*nl+.4*spec)+.31*max(n.x,0.));
    c+=mix(dye,vec3(1.),.38)*(.05+.94*fiber)*((1.38*spec+.56*sheen)*sh+.27*sheen);
    return ao*c;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.);
    rate=pitch+tension*sin(phase+.43);
    roll=.19*sin(phase-.32);
    vec3 col=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 offset=rot2(1.5707963*float(i))*vec2(.125,.375);
        vec2 uv=(2.*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        col+=.25*tonemapAgX(scene(uv)*1.63*exp(-.22*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(col)+ditherTPDF(fragCoord,0),1.);
}
