// King tide | peacock train, single exposure
// @render time=0.35
#define HISTORY .34
#define GAMMA_CLIP 1.15
float bell(float a){return exp(-a*a);}
float noiseF(vec2 p){
    vec2 i=floor(p),u=fract(p);
    u=u*u*(3.-2.*u);
    return mix(mix(hash12(i),hash12(i+vec2(1,0)),u.x),
               mix(hash12(i+vec2(0,1)),hash12(i+1.),u.x),u.y);
}
vec3 garden(vec2 p,float t){
    vec3 col=mix(vec3(.002,.006,.009),vec3(.042,.098,.085),noiseF(p*1.7));
    for(int i=0;i<18;i++){
        vec2 a=hash22(vec2(float(i),17.));
        float r=.04+.19*a.x;
        float d=length(p-(a-.5)*vec2(4.,2.3)-.014*sin(t+a*6.));
        col+=mix(vec3(.14,.085,.023),vec3(.022,.094,.087),a.y)*
            (1.-smoothstep(r*.52,r*1.42,d));
    }
    return col;
}
// Bent rachis and free ends have different phase lag.
vec2 featherSpace(vec2 uv,float t){
    vec2 v=uv-vec2(.21+.042*sin(t),-.026+.032*cos(t));
    float angle=1.204+.032*sin(t-.8);
    vec2 p=1.23*mat2(cos(angle),sin(angle),-sin(angle),cos(angle))*v;
    p.x+=.078*p.y*p.y+.022*sin(4.*p.y-t);
    return p;
}
vec3 vane(vec2 p,float t,vec3 bg,float px){
    float y=p.y;
    float x=abs(p.x);
    float side=sign(p.x);
    float u=y+.43;
    // Monotone across each half vane. A low-frequency bend gathers neighboring filaments.
    float f=length(vec2(x,.53*u))-.53*u+(.53+.16*y)*x;
    f+=.012*sin(18.*x+5.*y+side)+.013*sin(10.*y+side-t)*smoothstep(.72,1.3,f);
    float s=f*39.+side*13.;
    float id=floor(s);
    vec2 h=hash22(vec2(id,side));
    float loose=smoothstep(.76,1.42,f);
    float fringe=smoothstep(.48,1.15,f);
    float endY=1.015-.4*f+.18*h.x+.086*sin(id*1.24)-.12*loose;
    float tip=smoothstep(endY-.37,endY,y);
    float split=smoothstep(.7,1.,noiseF(vec2(s*.18,y*1.6)));
    float a=fract(s)-.5;
    a+=.18*loose*sin(id*42.+y*11.+t)+.054*sin(id*3.+y*15.);
    float broken=smoothstep(1.05,1.61,f+.39*h.x);
    float width=(.498-.26*fringe-.19*split)*(1.-tip);
    float footprint=px*39.*(.7+.95*smoothstep(.0,.6,x)+.42*smoothstep(.2,1.,-y));
    float aa=clamp(.33*footprint,.025,.22);
    float cover=(1.-smoothstep(width-aa,width+aa,abs(a)))*(1.-tip*tip);
    cover=mix(cover,width*2.,smoothstep(.46,1.1,footprint));
    cover*=(1.-broken)*(1.-smoothstep(.86,1.05,abs(p.x-.23*y)));
    // Short oblique barbules emerge from a rounded, self-shadowing spine.
    float arc=y+.66*x+.08*sin(6.*x+y);
    float grain=noiseF(vec2(arc*104.+abs(a)*.8,id*6.));
    float fleck=noiseF(vec2(arc*31.,id*4.));
    float ridge=bell((a+.07)/.123);
    float r=length(vec2(x*1.13,y*.94))+.019*(h.y-.5)+.026*(fleck-.5)+.012*sin(y*21.+x*6.);
    float pupil=length(vec2(x*1.12,y+.068+.146*bell(x/.098)))-.268;
    float bend=p.x+.36*y+.085*sin(6.*y+side)+.12*(fleck-.5);
    float flash=bell((bend-.31*sin(t))/.29);
    float turn=.5+.5*sin(6.*bend+1.53*sin(t)+h.y);
    vec3 c=mix(vec3(.033,.051,.52),vec3(.002,.37,.84),smoothstep(.24,.39,r+.05*turn));
    c=mix(c,vec3(.003,.78,.66),smoothstep(.353,.45,r+.038*turn));
    c=mix(c,vec3(.002,.003,.028),1.-smoothstep(-.012,.012,pupil+.037*(h.x-.5)));
    c=mix(c,vec3(.012,.078,.064),smoothstep(.436,.465,r));
    c=mix(c,mix(vec3(.74,.23,.039),vec3(1.25,.72,.13),turn),smoothstep(.47,.502,r));
    c=mix(c,vec3(.36,.108,.031),smoothstep(.525,.636,r));
    c=mix(c,vec3(.13,.49,.093),smoothstep(.622,.674,r));
    c=mix(c,mix(vec3(.005,.085,.083),vec3(.024,.31,.17),turn),smoothstep(.68,.79,r));
    float light=.18+1.24*flash+.68*bell((p.x+.57+.08*cos(t))/.14);
    float scatter=(.34+1.15*h.x)*(.37+1.16*grain)*(.32+1.17*fleck);
    float fiber=.25+.76*bell((a+.09)/.29)+.56*ridge;
    c*=light*mix(scatter*fiber,.71,smoothstep(.62,1.45,footprint)*.72);
    c+=vec3(.15,.23,.21)*ridge*pow(grain,4.)*(flash+.23);
    // Widely spaced filaments at the base continue up from lower shaft nodes.
    float lower=y+.92;
    float root=x*(1.15+.27*lower)-lower+.058*sin(x*5.+side+t);
    root+=.013*sin(17.*root+5.*x)+.006*sin(root*29.-side*6.*x+t);
    float branch=25.*root;
    float seed=hash12(vec2(floor(branch),side));
    float tail=1.-smoothstep(.15+.65*seed,.46+.65*seed,x);
    float distanceToStem=abs(fract(branch)-.5+.28*sin(x*9.+seed*13.+t));
    tail*=.18+.82*smoothstep(.16,.53,seed);
    float thin=(1.-smoothstep(.022,.14+px*6.,distanceToStem))*tail*smoothstep(.31,.8,root);
    vec3 under=mix(bg,vec3(.026,.171,.119)*(.22+seed)*(.56+.45*cos(7.*x+t)),thin*.69);
    vec3 col=mix(under,c,cover);
    float shaft=p.x/(.004+.016*max(0.,-y));
    vec3 quill=mix(vec3(.074,.028,.009),vec3(.69,.422,.118),bell((shaft+.3)*1.7));
    quill+=.7*bell((shaft+.49)*9.);
    return mix(col,quill*(.61+.4*grain),(1.-smoothstep(.72,1.,abs(shaft)))*(1.-smoothstep(-.57,-.34,y)));
}
// Spherical cap, displaced footprint, refracted backing and sky.
vec3 plume(vec2 uv,float t,vec3 bg){
    vec2 p=featherSpace(uv,t);
    vec3 bead=vec3(-.29,-.305,.126);
    if(p.y>.08) bead=vec3(-.436,.217,.054);
    if(p.x>.05) bead=vec3(.36,.065,.076);
    if(p.y<-.47) bead=vec3(-.184,-.56,.035);
    vec2 q=(p-bead.xy)/bead.z;
    float d=length(q);
    float px=2.46/iResolution.y;
    vec2 key=normalize(vec2(-.91,-.4+.12*sin(t)));
    float shade=1.-.82*(1.-smoothstep(.65,1.34,length(q+.46*key)));
    float caustic=bell(length((q+.89*key)*vec2(4.,2.6)));
    float z=sqrt(max(0.,1.-d*d));
    vec2 sampleP=bead.xy+bead.z*q*(.36+.43*z);
    vec3 base=vane(d<1.?sampleP:p,t,bg,px);
    if(d>=1.) return base*(shade+1.78*caustic);
    vec3 refl=reflect(vec3(0,0,-1),vec3(q,z));
    float sky=smoothstep(-.03,.27,dot(refl.xy,key)+.23*refl.z);
    float fres=.034+.96*pow(1.-z,4.);
    vec3 glass=base*(.19+.57*z+3.8*caustic);
    glass=mix(glass,vec3(.62,.91,1.06)*sky,fres);
    vec2 glint=q-.49*key;
    glass+=vec3(7.,8.,9.)*bell(length(glint*vec2(14.,9.)))+vec3(2.)*bell(length((glint+vec2(.032,.227))*25.));
    glass+=vec3(.8,1.,1.)*bell((d-.85)*17.)*pow(max(0.,-dot(q,key)),6.);
    return glass;
}
vec3 backing(vec2 p,float t){
    vec3 bg=garden(p,t)*vec3(.28,.34,.39);
    bg+=vec3(.22,.137,.046)*bell(length((p-vec2(-1.38,.85))*1.42));
    bg+=vec3(.004,.065,.079)*bell((p.y-.53*p.x+1.37)*3.);
    return bg;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float t=6.2831853*fract(iTime/3.);
    vec3 bg=backing(p,t);
    // Nine subpixel taps define the bounds at this pixel. Keep signed chroma.
    vec3 m=vec3(0),m2=vec3(0);
    for(int j=0;j<9;j++){
        vec2 jitter=(vec2(j%3,j/3)-1.)*(2./3.);
        vec3 c=temporalRgbToYCoCg(plume(p+jitter/iResolution.y,t,bg));
        m+=c/9.; m2+=c*c/9.;
    }
    // Reconstruct an untracked earlier exposure at 60 Hz.
    float prev=t-6.2831853/180.;
    vec3 old=temporalRgbToYCoCg(plume(p,prev,backing(p,prev)));
    vec3 clipped=temporalClipVariance(old,m,sqrt(max(m2-m*m,vec3(0))),GAMMA_CLIP);
    vec3 color=max(temporalYCoCgToRgb(mix(m,clipped,HISTORY)),vec3(0));
    color*=1.5/(1.+.37*dot(p,p));
    fragColor=vec4(linearToSrgb(color/(1.+color)),1.);
}
