// Aperture | a slit of daylight crosses a hazel iris
// @render time=1.2
#define DEBUG_MODE 0 // 2 relief normals, 5 fiber field
const float MAG = .634;
const float DEPTH = .046;
const float TAU_EYE = 6.283185307;
float bell(float x){return exp(-x*x);}

// Two overlapping charts keep the polar cut out of each visible patch.
float threads(vec2 d,float u,float freq,float bend,int oct){
    float a=atan(d.y,d.x+.000001);
    float x=fract(a/TAU_EYE)*TAU_EYE;
    float w=smoothstep(-.36,.36,d.x);
    float h=0.;
    if(w<1.) h=(1.-w)*ridgedFbm(vec2(x*freq+bend,u),oct);
    if(w>0.) h+=w*ridgedFbm(vec2(a*freq+bend,u),oct);
    return h;
}

// Height, exposed trabeculae, crypt openings, distance to collarette
vec4 tissue(vec2 p,float iris){
    float r=length(p);
    vec2 d=p/max(.00001,r);
    float u=(r-iris)/(1.-iris);
    vec2 q=d*(.62+u*.38);
    float twist=gradientNoise(q*10.)+.32*gradientNoise(q*28.);
    float edge=u-.308-.26*gradientNoise(d*5.)-.129*gradientNoise(q*16.)-.043*twist;
    float web=threads(d,u*3.2+twist*.41,6.4,twist*.62,4);
    float gaps=(1.-smoothstep(.14,.46,web))*(.78*bell(edge*6.)+.58*bell((u-.56)*5.));
    float f=threads(d,u*3.7+web*.4,24.,twist*2.2+web*.68,4);
    float lace=bell(edge*30.)*(.4+.6*web);
    float furrow=bell(4.*sin(37.*u+1.7*twist+2.*gradientNoise(q*5.)))*smoothstep(.53,.84,u);
    float h=.27*web+.18*f+.42*lace-.68*gaps-.075*furrow*smoothstep(.22,.64,web)+.24*bell(edge*9.);
    h+=.23*bell((u-.033)*55.)-.57*bell(u*45.);
    return vec4(h,f,gaps,edge);
}

vec3 reflection(vec2 p,float phase,float light){
    vec3 n=normalize(vec3(p*.66,sqrt(max(.01,1.-.4356*dot(p,p)))));
    vec3 ray=reflect(vec3(0,0,-1),n);
    vec2 s=ray.xy/max(.18,ray.z);
    s=mat2(.946,-.324,.324,.946)*s;
    s-=vec2(-.33+.07*sin(phase),.47);
    // Tall window, dark mullions and out-of-focus upper lashes
    float sky=(1.-smoothstep(.38,.425,abs(s.x)))*(1.-smoothstep(.25,.32,abs(s.y)));
    sky*=.08+.92*smoothstep(.009,.026,abs(s.x-.086));
    sky*=.18+.82*smoothstep(.005,.019,abs(s.y-.148));
    float lashes=1.;
    for(int j=0;j<18;j++){
        float k=float(j), rnd=hash12(vec2(k,5.));
        float y=s.y+.29-.33*rnd;
        float dx=s.x+.56-k*.065+-.44*y+.64*y*y+.047*rnd;
        lashes*=1.-.87*bell(dx/.016)*smoothstep(-.13,.18,y);
    }
    float glint=bell(length((s-vec2(.27,-.154))*vec2(22.,28.)));
    return vec3(.71,.86,1.)*(.0012+.016*bell(length(s)*1.8)+
        sky*lashes*(.094+.16*light*bell((s.x-.28)*4.)+2.8*glint));
}

vec3 macroEye(vec2 uv,float phase){
    float light=.5+.5*cos(phase-2.);
    float iris=.324-.065*cos(phase-2.53);
    vec2 p=uv*MAG+vec2(.195,-.047)+.009*vec2(sin(phase),cos(phase));
    vec2 surface=p;
    p.x*=1.09;
    p.x+=.085*dot(p,p);
    float r=length(p);
    float u=(r-iris)/(1.-iris);
    vec3 c=vec3(.0006,.00045,.0004);
    if(u>-.032){
        vec2 d=p/max(.0001,r);
        vec2 q=d*(.62+u*.38);
        vec4 m=tissue(p,iris);
        vec2 e=vec2(.0024,0.);
        vec2 grad=vec2(tissue(p+e.xy,iris).x-tissue(p-e.xy,iris).x,
                       tissue(p+e.yx,iris).x-tissue(p-e.yx,iris).x);
        vec3 N=normalize(vec3(-DEPTH*grad,2.*e.x));
        vec3 L=normalize(vec3(-.83,.52+.23*sin(phase),.51));
        float shadow=1.;
        for(int j=1;j<=5;j++){
            float t=.003*float(j*j);
            float rise=DEPTH*(tissue(p+t*L.xy,iris).x-m.x);
            shadow=min(shadow,smoothstep(-.48,.42,L.z-rise/t));
        }
        float fleck=gradientNoise(q*32.)+.49*gradientNoise(q*83.);
        float pigment=smoothstep(-.23,.21,m.w+.28*gradientNoise(d*4.)+.19*fleck);
        vec3 fiber=mix(vec3(.48,.149,.024),vec3(.056,.218,.24),pigment);
        fiber=mix(fiber,vec3(.65,.49,.264),.49*smoothstep(.48,.95,m.y+.25*fleck));
        // Fine anterior strands follow the same deforming material coordinates.
        float strand=threads(d,6.*u,53.,2.2*gradientNoise(q*10.)+.48*m.y,3);
        fiber*=.28+.98*m.y*m.y+.27*fleck+.48*strand;
        fiber+=vec3(.26,.22,.155)*smoothstep(.61,.95,strand)*smoothstep(.12,.42,m.x);
        float spot=valueNoise(q*48.+2.6*gradientNoise(q*19.));
        fiber=mix(fiber,vec3(.059,.018,.005),smoothstep(.84,.99,spot)*.92);
        fiber*=1.-.88*smoothstep(.34,.54,fleck)*smoothstep(.11,.32,u);
        float ao=clamp(.56+.78*m.x-.55*m.z,.044,1.);
        float diffuse=max(0.,dot(N,L));
        float fall=bell((p.x*.52+p.y+.12)*1.65);
        vec3 direct=vec3(1.,.84,.62)*(.65+2.25*light)*fall;
        vec3 lit=fiber*(vec3(.12,.19,.25)*ao+direct*(.16*ao+shadow*diffuse)*sqrt(ao));
        lit*=.04+.96*smoothstep(.034,.097,u+.013*fleck+.028*(m.y-.5));
        // Rolled pigmented edge at the aperture.
        lit+=vec3(.085,.034,.012)*bell((u-.022+.009*fleck)*82.)*(.22+m.y)*(.7-.6*d.x);
        lit*=1.-.96*smoothstep(.79,1.09,r+.022*fleck);
        c=mix(c,lit,smoothstep(-.009,.009,u+.009*fleck));
#if DEBUG_MODE == 2
        return N*.5+.5;
#elif DEBUG_MODE == 5
        return vec3(m.y);
#endif
    }
    c+=reflection(surface,phase,light);
    return c;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 color=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 offset=vec2(float(i%2),float(i/2))*.5-.25;
        vec2 uv=(2.*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        vec3 c=macroEye(uv,TAU_EYE*fract(iTime/3.));
        color+=.25*tonemapAgX(c*1.6);
    }
    fragColor=vec4(linearToSrgb(color),1.);
}
