// A wish downstream • @render time=0.35
const float TURN = 6.2831853;
float phase; // one revolution per three seconds
mat2 spin(float a){ return mat2(cos(a),sin(a),-sin(a),cos(a)); }

vec3 dusk(vec3 d){
    vec2 p=d.xy;
    float banks=valueNoise(p*vec2(18,5))+.38*valueNoise(p*vec2(53,11));
    vec3 c=vec3(.009,.045,.075)*(.22+banks*banks)*exp(-5.*abs(p.y));
    c+=vec3(.02,.14,.16)*exp(-16.*length(p-vec2(.21,.056)));
    for(int j=0;j<33;j++){
        vec2 r=hash22(vec2(j,71));
        vec2 v=p-vec2(r.x-0.5,.043+r.y*.109);
        float a=length(v);
        c+=mix(vec3(1,.34,.062),vec3(.14,.56,.65),step(.65,r.x))*(.1+1.9*r.y*r.y)*
            (1.-smoothstep(.004,.014,a)+.15*exp(-47.*a));
    }
    for(int j=0;j<8;j++){
        vec2 r=hash22(vec2(j,23));
        float w=.009+.025*r.y;
        vec2 v=p-vec2((j==0?-.29:j==1?.213:r.x-.5),w*1.52);
        float a=length(max(abs(v)-w*vec2(.42,.70),0.));
        c+=vec3(1,.236,.032)*(.09+.64*r.y)*
            (1.-smoothstep(.0,w*.54+.013,a)+.32*exp(-38.*a));
    }
    return c;
}

// closed cylinder, return nearest positive wall or lid
float drum(vec3 o,vec3 d,float r,float bottom,float top){
    float b=dot(o.xz,d.xz), a=dot(d.xz,d.xz);
    float h=b*b-a*(dot(o.xz,o.xz)-r*r);
    if(h<0.0)return 100.;
    vec2 y=(vec2(bottom,top)-o.y)/(abs(d.y)<1e-6?1e-6:d.y);
    float t=max((-b-sqrt(h))/a,min(y.x,y.y));
    return t>0.0 && t<min((-b+sqrt(h))/a,max(y.x,y.y))?t:100.;
}
vec2 nearestPart(vec3 o,vec3 d){
    // Revolved bowed paper shell, truncated inside the two collars
    vec3 k=vec3(1.,.67,1.);
    vec3 q=(o-vec3(0,.785,0))*k, v=d*k;
    float b=dot(q,v),a=dot(v,v);
    float h=b*b-a*(dot(q,q)-.61*.61);
    float wall=(-b-sqrt(max(0.,h)))/a;
    vec2 m=vec2(h>0. && wall>0. && abs(o.y+wall*d.y-.785)<.54?wall:100.,1);
    float t=drum(o,d,.535,1.31,1.4);
    if(t<m.x)m=vec2(t,2);
    t=drum(o,d,.55,.125,.265);
    if(t<m.x)m=vec2(t,3);
    t=drum(o,d,.825,-.04,.135);
    if(t<m.x)m=vec2(t,4);
    return m;
}
// A branching ink wash with five-petalled prints on the curved sheet
float stroke(vec2 p,vec2 a,vec2 b,float width){
    vec2 e=b-a;
    float t=clamp(dot(p-a,e)/dot(e,e),0.,1.);
    return length(p-a-t*e)-width*(1.-.64*t);
}
vec3 printInk(vec2 p){
    vec3 tint=vec3(1.);
    p+=.017*(vec2(valueNoise(p*27.),valueNoise(p*31.+35.))-.5);
    float ink=stroke(p,vec2(-1.,.31),vec2(-.32,.67),.066);
    ink=min(ink,stroke(p,vec2(-.33,.67),vec2(-.16,.98),.023));
    ink=min(ink,stroke(p,vec2(-.17,.97),vec2(.14,1.22),.012));
    ink=min(ink,stroke(p,vec2(-.33,.67),vec2(.16,.76),.018));
    ink=min(ink,stroke(p,vec2(.15,.76),vec2(.51,1.01),.009));
    ink=min(ink,stroke(p,vec2(-.52,.56),vec2(-.27,.39),.014));
    for(int i=0;i<7;i++){
        vec2 a=i==0?vec2(-.46,.59):i==1?vec2(-.23,.836):i==2?vec2(-.105,1.024):
               i==3?vec2(-.09,.714):i==4?vec2(.14,.756):i==5?vec2(.35,.901):vec2(-.37,.46);
        vec2 b=a+(i==0?vec2(-.08,.33):i==1?vec2(.244,.09):i==2?vec2(-.09,.20):
               i==3?vec2(.105,-.14):i==4?vec2(.25,-.062):i==5?vec2(.02,.232):vec2(.23,-.008));
        ink=min(ink,stroke(p,a,b,.008));
        for(int j=0;j<5;j++){
            vec2 seed=hash22(vec2(i+3,j+14));
            vec2 v=p-mix(a,b,.41+.18*float(j))-.125*(seed-.5);
            float r=length(v)/(.024+.052*seed.y);
            float ang=atan(v.y,v.x+.00001)+seed.x*9.;
            float petal=cos(ang*5.);
            float edge=.76+.26*petal-.14*smoothstep(.81,1.,petal);
            vec3 dye=mix(vec3(.068,.004,.003),vec3(.91,.18,.14),.57*seed.x+.43*min(r,1.));
            dye+=vec3(.63,.38,.12)*(1.-smoothstep(.03,.09,abs(r-.26)))*smoothstep(.2,.9,cos(10.*ang));
            tint=mix(tint,dye,1.-smoothstep(edge-.055,edge+.055,r));
        }
    }
    return tint*mix(vec3(.012,.006,.012),vec3(1.),smoothstep(-.002,.002,ink));
}
vec3 finish(vec3 p,vec3 d,float id){
    float u=atan(p.x,p.z+.000001)+.105*sin(phase);
    vec2 st=vec2(u*.56,p.y);
    float grain=valueNoise(st*160.);
    if(id==1.){
        float rib=fract(p.y*29.+.036*sin(7.*u)+.18*valueNoise(st*5.))-.5;
        float flame=.63+.032*sin(phase*3.)+.011*sin(phase*7.);
        float glow=(.78+.045*sin(phase*5.))/(.108+pow(abs(p.y-flame),2.));
        float paper=.59+.36*grain+.23*valueNoise(st*43.)+.15*valueNoise(st*vec2(42,210));
        paper*=.34+.66*smoothstep(.03,.132,abs(rib));
        paper*=1.+.085*sin(6.283*rib);
        paper*=.14+.86*smoothstep(0.,.17,min(1.31-p.y,p.y-.265));
        paper*=.48+.52*smoothstep(.003,.022,abs(fract(u*1.91+.22)-.5));
        vec3 pigment=printInk(st);
        vec3 light=mix(vec3(1.,.109,.012),vec3(1.,.47,.108),smoothstep(.4,6.9,glow));
        return light*glow*paper*pigment+vec3(.009,.014,.017);
    }
    float end=id==4.?.135:id==3.?.265:1.4;
    float base=id==4.?-.04:id==3.?.125:1.31;
    float r=id==4.?.825:id==3.?.55:.535;
    float radius=length(p.xz);
    vec3 n=normalize(vec3(p.x+.00001,0,p.z));
    float y=min(end-p.y,p.y-base);
    float edge=smoothstep(-.012,.012,r-radius-y);
    n=normalize(mix(n,vec3(0,sign(p.y-.5*(base+end)),0),edge));
    vec3 v=reflect(d,n);
    float gold=1.-smoothstep(.003,.006,abs(y-.021));
    vec3 c=dusk(v)*.29+vec3(.013,.005,.004);
    float key=pow(max(0.,dot(v,normalize(vec3(-1,.3,.65)))),50.);
    c+=vec3(.29,.43,.55)*key;
    c+=vec3(1.,.34,.081)*gold*(.12+grain*.23+key*2.3);
    if(id==4.){
        vec2 wood=spin(.42-.105*sin(phase))*p.xz;
        float w=wood.y+.043*valueNoise(wood*5.);
        float fiber=valueNoise(vec2(wood.x*8.,w*136.));
        float seam=smoothstep(.0,.033,abs(fract(wood.y*4.+.22)-.5));
        float rings=.59+.25*sin(213.*w+fiber)+.35*fiber;
        float ao=smoothstep(.543,.626,radius);
        c+=vec3(.67,.185,.027)*max(n.y,0.)*rings*seam*ao*exp(-5.*(radius-.60));
        c+=vec3(.18,.068,.011)*grain*max(0.,n.y);
        c+=vec3(.26,.091,.018)*pow(max(0.,1.-abs(p.y-.112)*94.),2.)*(.5+grain);
        c*=.26+.74*smoothstep(.0,.049,p.y);
    }
    return c;
}
// Loose petals drift in little groups. Shade a cupped cross-section and
// damp the reflected sky at the wet perimeter and beneath the petal.
vec3 drift(vec2 q,vec3 water){
    for(int i=0;i<19;i++){
        vec2 seed=hash22(vec2(38,i+2));
        vec2 center=i<5?vec2(-1.26,1.14):i<12?vec2(1.74,.71):
                    i<15?vec2(.96,2.14):vec2(-1.85,-.61);
        float j=float(i<5?i:i<12?i-5:i<15?i-12:i-15);
        center+=vec2(.253*(j-(i<5?2.:i<12?3.:1.)),.73*(seed.y-.5));
        center.y+=.32*sin(4.1*j+float(i));
        if(i<5)center+=vec2(-.14,.32);
        if(i>=12 && i<15)center.x+=.29;
        if(i==0 || i==6 || i==10 || i==16)continue;
        float a=phase+center.y*3.+center.x;
        center+=vec2(.042*cos(a),.027*sin(a));
        vec2 delta=q-center;
        if(dot(delta,delta)>.046)continue;
        vec2 v=spin(14.*seed.y+.25*sin(a))*delta/(.065+.044*seed.x);
        float t=clamp(.5+.5*v.x,0.,1.);
        float width=.78-.47*t;
        float notch=.21*exp(-abs(v.y)*14.);
        float r=length(vec2(v.x-notch,v.y/width));
        float facing=v.y/width;
        float lift=.4*facing*facing+.24*v.x;
        float vein=.5+.5*cos(16.*facing/max(.4,1.5-v.x));
        vec3 petal=mix(vec3(.76,.115,.127),vec3(1.,.54,.41),1.-t*t);
        petal*=.55+lift+.095*vein;
        petal*=vec3(.24,.32,.5)+vec3(2.4,1.32,.72)*exp(-1.65*(length(q)-.83));
        petal+=vec3(.37,.20,.15)*smoothstep(.79,1.,r);
        water*=.32+.68*smoothstep(.96,1.54,r);
        water+=vec3(.13,.16,.2)*exp(-17.*abs(r-1.2))*max(0.,facing);
        water=mix(water,petal,1.-smoothstep(.89,1.06,r));
    }
    return water;
}
vec3 scene(vec2 uv){
    vec3 ro=vec3(.28*sin(phase),1.04,6);
    vec3 f=normalize(vec3(.39,.025,0)-ro),x=normalize(cross(f,vec3(0,1,0)));
    vec3 d=normalize(3.47*f+uv.x*x+uv.y*cross(x,f));
    vec2 m=nearestPart(ro,d);
    if(m.x<50.)return finish(ro+d*m.x,d,m.y);
    if(d.y>=-.001)return dusk(d);
    vec3 h=ro-d*(ro.y/d.y);
    vec2 q=h.xz;
    float r=length(q);
    vec2 slope=.039*q/max(.01,r)*sin(21.*r-2.*phase)*exp(-.38*r);
    slope+=.010*valueNoiseD(q*vec2(4,10)+vec2(cos(phase),sin(phase))).yz;
    slope*=1.-smoothstep(8.,46.,r);
    vec3 n=normalize(vec3(slope.x,1,slope.y));
    vec3 v=reflect(d,n);
    m=nearestPart(h,v);
    vec3 c=dusk(v);
    if(m.x<50.){
        // Unfold the reflected path. Fold its virtual endpoint back
        // through this local tangent plane to fetch the ink in object space.
        vec3 imagePoint=temporalVirtualReflectionHit(ro,h,m.x);
        vec3 source=h+reflect(imagePoint-h,n);
        c=finish(source,v,m.y);
    }
    float fres=.025+.975*pow(1.-clamp(dot(n,-d),0.,1.),5.);
    float contact=smoothstep(.79,.95,r);
    vec3 spill=vec3(.18,.054,.015)*exp(-3.*max(0.,r-.83))*max(.0,.54+12.*slope.y);
    vec3 pond=(c*fres+vec3(.003,.014,.022)+spill)*contact;
    pond=mix(pond,dusk(d),smoothstep(-.036,0.,d.y));
    return drift(q,pond);
}
void mainImage(out vec4 color,in vec2 fragCoord){
    phase=TURN*fract(iTime/3.);
    vec3 c=vec3(0);
    for(int i=0;i<9;i++){
        vec2 uv=(2.*fragCoord-iResolution.xy+(vec2(i%3,i/3)-1.)*(2./3.))/iResolution.y;
        c+=(1./9.)*tonemapAgXPunchy(scene(uv)*1.16*exp(-.21*dot(uv,uv)));
    }
    color=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1);
}
