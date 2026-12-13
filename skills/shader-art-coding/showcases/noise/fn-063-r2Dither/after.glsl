// Periapsis — one-bit gas discharge planetarium
// Cell spacing in panel units at a 540-line reference height.
const float pitch = 3.0;
const vec3 amber = vec3(1.0,0.43,0.085);
vec2 spin(vec2 p,float a){
    return mat2(cos(a),sin(a),-sin(a),cos(a))*p;
}
float boxDist(vec2 p,vec2 b,float r){
    vec2 d=abs(p)-b+r;
    return length(max(d,0.0))+min(max(d.x,d.y),0.0)-r;
}
// Ring plane slopes away at positive y. Positive z faces the viewer.
const float tilt=.31;
const float axis=sqrt(1.-tilt*tilt);
float diffuse(vec3 n,vec3 l){
    return pow(max(dot(n,l),0.),.57);
}
float rings(float r){
    float band=.82+.1*sin(63.*r)+.06*sin(153.*r);
    if(r>1.90 && r<2.00) band=.035;
    if(r>2.) band*=.71;
    return band*smoothstep(1.16,1.49,r)*(1.-smoothstep(2.27,2.30,r));
}
float sky(vec2 p,float t){
    vec2 q=spin(p,-.26)/124.;
    // Register star centers on the electrodes to avoid broken diffraction spikes.
    vec2 tile=floor(p/36.);
    vec2 center=(tile+.19+.62*hash22(tile))*36.;
    vec2 s=abs(floor(p/pitch)-floor(center/pitch));
    float star=hash12(tile+52.);
    float f=star>.58 && length(s)<.5 ? .97 : 0.;
    if(star>.94 && min(s.x,s.y)<.5 && length(s)<2.5) f=1.;
    f*=1.-smoothstep(161.,175.,abs(p.y));
    vec3 l=normalize(vec3(-.86,.45,.27+.23*cos(t)));
    vec3 pole=vec3(0.,axis,tilt);
    float z=sqrt(max(0.,1.-dot(q,q)));
    if(dot(q,q)<1.){
        vec3 n=vec3(q,z);
        float y=dot(n,pole);
        float stripes=.82+.13*sin(24.*y)+.06*sin(77.*y)+.05*sin(145.*y);
        float castDistance=-y/dot(l,pole);
        if(castDistance>0.) stripes*=1.-.83*rings(length(n+l*castDistance));
        f=.035+diffuse(n,l)*stripes+.24*pow(1.-z,4.);
    }
    vec3 ring=vec3(q,-q.y*axis/tilt);
    float r=length(ring);
    if((ring.z>0. || dot(q,q)>1.) && r>1.16 && r<2.30){
        float shade=smoothstep(.94,1.04,length(ring-l*min(dot(l,ring),0.)));
        f=rings(r)*(.16+.84*shade);
    }
    vec2 m=(q-2.77*vec2(cos(t),tilt*sin(t)))/.142;
    if(dot(m,m)<1. && (sin(t)<0. || dot(q,q)>1.)){
        f=.012+.98*diffuse(vec3(m,sqrt(max(0.,1.-dot(m,m)))),l);
    }
    return clamp(f,0.,1.);
}
float bell(float x){return exp(-x*x);}
// Finite, tapered abrasions in three grain directions.
float scuff(vec2 p){
    vec2 q=p*vec2(.012,1.22);
    float a=hash12(floor(q));
    float f=fract(q.x);
    return smoothstep(.956,1.,a)*4.*f*(1.-f)*bell((fract(q.y)-.5)*3.);
}
float scratches(vec2 p){
    return scuff(spin(p,.47))+scuff(spin(p,.37))+scuff(spin(p,-.88));
}
vec3 display(vec2 p,float t,float d,vec2 normal){
    vec2 u=(p+vec2(2.,-3.))/pitch;
    vec2 cell=floor(u);
    float light=sky((cell+.5)*pitch,t);
    float threshold=r2Dither(cell+vec2(160,90));
    float on=float(light>threshold || light==1.);
    vec2 local=fract(u)-.5;
    float r=length(local);
    float hot=on*(.91+.14*hash12(cell));
    vec3 c=vec3(.053,.029,.026)+vec3(.053,.033,.018)*bell(3.3*r);
    c+=hot*(vec3(1.12,.83,.34)*bell(3.35*r)+amber*.50*bell(1.65*r));
    c+=vec3(.32,.076,.009)*light;
    c*=.35+.65*smoothstep(1.,10.,-d);
    // Front glass reflects the softbox and two narrow window dividers.
    vec2 g=p+normal*28.*exp(d*.17);
    float w=g.x-.66*g.y+.0008*g.y*g.y+13.*sin(t);
    float window=bell((w+347.)/146.)*(.24+.76*smoothstep(-140.,230.,g.y));
    window*=1.-.69*bell((w+300.)/12.)-.54*bell((w+416.)/13.);
    float dust=smoothstep(.86,1.,valueNoise(p*.84));
    c+=vec3(.62,.81,1.)*(window*.31+.034*bell((w-370.)/52.)+.015+dust*(.053+window*.29));
    c+=vec3(.83,.94,1.)*(.028+.19*window)*scratches(g);
    // Scattered discharge through the tinted cover, strongest near the limb.
    vec2 h=spin(p,-.26)/124.;
    float halo=bell(max(0.,length(h)-.93)*7.)*clamp(.5-h.x+h.y*.38,0.,1.);
    c+=vec3(.096,.021,.004)*halo;
    return c;
}
// Slotted fasteners set into a countersunk washer.
vec3 fastener(vec2 p,float angle,vec3 base,float grain){
    float r=length(p);
    vec2 n=p/max(.01,r);
    float l=dot(n,vec2(-.62,.78));
    base*=1.-.68*bell(length((p-vec2(3.,-4.))/17.));
    if(r>19.) return base;
    float k=.17+.16*l;
    if(r<17.) k=.32+.25*l+.33*pow(abs(l),8.);
    if(r<15.) k=.039;
    if(r<13.7){
        vec2 s=spin(p,angle);
        float slot=boxDist(s,vec2(11.7,1.9),.8);
        k=.37+.016*p.y-.011*p.x+.27*bell((p.x+.43*p.y+4.)/3.);
        k+=.052*sin(4.*r)+.15*(grain-.5);
        if(r>11.9) k=.39+.38*l+.36*pow(abs(l),9.);
        if(slot<.8) k=.49-.43*sign(s.y)*cos(angle);
        if(slot<0.) k=.032+.12*smoothstep(-1.,0.,slot);
    }
    return vec3(1.,.93,.79)*k*(.83+.29*grain);
}
vec3 photo(vec2 p,float t){
    float d=boxDist(p,vec2(377.,184.),24.);
    vec2 v=abs(p)-vec2(353.,160.);
    vec2 normal=sign(p)*(max(v.x,v.y)>0. ? normalize(max(v,0.)) :
                      (v.x>v.y ? vec2(1.,0.) : vec2(0.,1.)));
    if(d<0.) return display(p,t,d,normal);
    float l=dot(normal,vec2(-.62,.78));
    float grain=hash12(floor(p*1.4));
    float enamel=valueNoise(p*.36);
    float stain=valueNoise(p*.034);
    float key=bell((p.x-.64*p.y+210.)/310.);
    float hair=scratches(p);
    float rough=.58*grain+.42*enamel;
    float edge=bell((d-31.)/3.);
    float damage=smoothstep(.68,.86,.31*stain+.32*rough+.37*edge);
    vec3 col=vec3(.078,.225,.235)*(.52+.68*key+.24*(rough-.5)+.15*(stain-.5));
    col+=vec3(.85,.96,1.)*(.024+.15*key*key)*(.46+rough);
    col+=vec3(.32,.18,.08)*bell((p.x-330.+p.y*.52)/95.)*(.33+.41*rough);
    col+=.12*hair*(.25+key);
    col=mix(col,vec3(.71,.58,.37)*(.45+rough),damage);
    col*=1.-.67*bell((d-31.)/5.)-.26*bell((d-34.)/14.)*(.5-.5*l);
    if(d<31.){
        float k=.06+.046*grain;
        if(d<10.) k+=.14*(1.-l)+.14*bell((d-2.)/.7);
        if(d>10. && d<14.) k=.21-.19*l;
        if(d>14. && d<24.) k=.082+.092*key+.045*enamel+.085*hair;
        if(d>24. && d<29.) k=.19+.17*l;
        if(d>29.) k=.043;
        float wear=smoothstep(.63,.85,.55*enamel+.45*stain);
        k+=bell((d-24.)/.68)*(.18+.56*wear)+.46*bell((d-14.)/.56)*key;
        col=vec3(.85,.93,1.)*k*(.86+.26*grain);
        float glint=.36+.37*l+.25*key+.14*(grain-.5);
        if(d>19. && d<21.5) col=vec3(1.,.72,.37)*glint*(d<20. ? .49 : 1.);
        col+=vec3(.66,.73,.77)*wear*bell((d-27.)/1.8)*.48;
    }
    vec2 b=abs(p)-vec2(429.,210.);
    if(length(b)<36.) col=fastener(b*sign(p),1.36*sign(p.x)+.6*sign(p.y),col,grain);
    return col*(.94+.15*key);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0.);
    for(int j=0;j<3;j++) for(int i=0;i<3;i++){
        vec2 p=(fragCoord+(vec2(i,j)-1.)/3.-.5*iResolution.xy)*540./iResolution.y;
        p=spin(p,-.042);
        p*=1.+.000032*p.x;
        c+=photo(p,6.2831853*fract(iTime/3.))/9.;
    }
    fragColor=vec4(c,1.);
}
