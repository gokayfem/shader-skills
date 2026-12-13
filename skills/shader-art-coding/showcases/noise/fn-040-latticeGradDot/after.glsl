// Monsoon | train feather
// @render time=0.7
#define DEBUG_MODE 0 // 5 visualizes signed gusts
const int SAMPLES=24;
const float BREEZE=1.;
const float PITCH=.0168;
float bell(float v){return exp(-v*v);}
float band(float p,float a,float w){return smoothstep(a-w,a+w,p);}
float bend(float v,float w){return .5*(v+sqrt(v*v+w*w));}
vec3 eye(vec2 p,float h,float shift){
    float r=length(p*vec2(1.18+.19*p.y,1.06))+.044*h+.014*sin(p.x*14.+p.y*4.);
    float notch=bell(8.*p.x)*band(-p.y,.09,.13);
    float blue=r-.12*notch+.024*shift;
    vec3 c=mix(vec3(.001,.001,.006),vec3(.012,.007,.081),band(blue,.235,.084));
    c=mix(c,vec3(.002,.072,.64),band(blue,.314,.017));
    c=mix(c,vec3(.002,.41,.71),band(blue,.381,.062));
    c=mix(c,vec3(.002,.64,.48),band(blue,.477,.079));
    c=mix(c,vec3(.004,.033,.024),band(r,.513,.016));
    c=mix(c,vec3(.32,.084,.016),band(r,.555,.044));
    c=mix(c,vec3(.61,.36,.082),band(r,.693+.04*shift,.061));
    c=mix(c,vec3(.117,.31,.038),band(r,.766,.035));
    c=mix(c,vec3(.007,.179,.085),band(r,.842,.066));
    c=mix(c,vec3(.193,.189,.034),band(r,.981,.076));
    return mix(c,vec3(.044,.128,.058),band(r,1.11,.11));
}
vec3 garden(vec2 p){
    vec3 c=vec3(.002,.006,.008)+vec3(.007,.026,.041)*bell(length(p-vec2(-1.4,.87)));
    for(int i=0;i<48;i++){
        vec3 h=hash33(vec3(float(i),2,5));
        vec2 b=(h.xy-.5)*vec2(4,2.6);
        c+=mix(vec3(.014,.051,.05),vec3(.136,.19,.129),h.z*h.z)*
           (1.-band(length(p-b),.05+.16*h.z,.082))*(bell(b.x+1.3)+.17*bell(b.x-1.8));
    }
    return c;
}
vec3 plume(vec2 p,vec3 c,float t){
    float x=abs(p.x),y=p.y;
    float r=length(p*vec2(1.13,1.));
    float open=band(r,.92,.2);
    // Invert the curved fan to find nearby barb indices.
    float axis=bend(-y-.47+.62*x,.34);
    float u=(x*(.85-.23*y)+axis*.88+.021*sin(7.*x+4.*y)*x)/PITCH;
    float wind=BREEZE*sin(t-1.6*y+.8*p.x);
    u+=open*(1.23*sin(5.*y+3.*x+wind*.32)+.32*sin(13.*p.x+3.*y));
    float px=2./(iResolution.y*PITCH);
    for(int j=-4;j<=4;j++){
        float id=floor(u)+float(j);
        vec3 cell=vec3(id,sign(p.x),17.);
        vec3 h=hash33(cell);
        float s=id*PITCH;
        float along=y+.5+s;
        float phase=t-1.4*along;
        // Project a circular wind path onto the barb's fixed gradient.
        float gust=latticeGradDot(cell,vec3(0,1,0),vec3(.5+.45*cos(phase),.5+.45*sin(phase),.5));
        float tilt=latticeGradDot(cell,vec3(1,0,1),vec3(.48,.61,.5+.42*wind));
        float d=u-id-.5-(h.x-.5)*.25-(.127+1.42*open)*sin((3.+h.x)*y+19.*h.y)
                -(.11+.66*open)*gust*BREEZE-.05*sin(17.*y+h.z*9.);
        float tip=1.03+.76*h.y-.47*x*x+.16*sin(17.*s)+.12*wind*h.z;
        float taper=smoothstep(0.,.29,tip-y);
        if(abs(d)>1.5||taper<.001)continue;
        float w=mix(.64,.085+.18*h.z,open)*taper;
        float a=abs(d);
        float angle=(392.+128.*h.x)*along-7.*d+13.*h.y+3.7*sin(63.*along+2.*h.z);
        float scale=.5+.5*cos(angle)*exp(-9.*px*px);
        float glint=.5+.5*sin(106.*along+5.*sin(29.*along+h.z*16.)+18.*h.x);
        float filterWidth=px*(.78+.83*open)+.026;
        float edge=w*(1.+.14*(scale-.5));
        float cover=band(d,-edge,filterWidth)-band(d,edge,filterWidth);
        float twist=1.74*p.x+.43*wind+.5*sin(5.*y+1.8*x)+.38*tilt+.33*d;
        float sheen=bell(1.6*twist);
        vec3 dye=eye(p,h.z-.5,twist);
        float rib=bell(d*9.);
        float ao=.27+.73*bell(2.12*(d+.13));
        float light=(.15+2.35*sheen+.38*bell(2.*(twist+1.5)))*(.24+1.05*h.y);
        vec3 col=dye*light*ao*(.5+.68*scale+.22*glint)*(1.-.83*rib);
        col+=vec3(.59,.86,.98)*bell(6.*(twist+.23))*pow(scale,4.)*(.15+2.1*glint*glint)*band(r,.39,.14);
        col+=mix(vec3(.006,.007,.028),vec3(.56,.31,.078),band(r,.48,.18))*
            (.044+sheen*.29)*bell(13.*(d+.063));
        #if DEBUG_MODE == 5
        col=mix(vec3(.04,.3,.8),vec3(1.,.26,.02),clamp(.5+.65*gust,0.,1.));
        #endif
        c*=1.-.46*bell((d-.27)/(.85*w+.08))*taper;
        c=mix(c,col,cover);
    }
    // The central down lies under the two meeting vanes.
    #if DEBUG_MODE == 0
    c=mix(c,eye(p,0.,.43*wind)*.52,bell(x*26.)*bell(3.1*(y+.19))*.8);
    #endif
    float w=.028*max(0.,-y-.36);
    float q=p.x/max(w,.001);
    if(w>0.){
        c*=1.-.8*bell((q-.78)*.78)*smoothstep(0.,.007,w);
        vec3 cane=vec3(.35,.174,.041)*(.1+.76*bell(q*1.7)+1.4*bell(6.*(q+.35)));
        cane*=.82+.13*sin(55.*q+2.*sin(13.*y))+.22*sin(9.*y)+.035*sin(260.*y+14.*q);
        c=mix(c,cane,(1.-band(x,w,.003))*smoothstep(0.,.006,w));
    }
    return c;
}
vec3 photo(vec2 uv,float t){
    mat2 basis=mat2(.46,.88792,-.88792,.46);
    vec2 p=basis*(uv-vec2(.21,.015));
    p.x+=.079*p.y*p.y+BREEZE*.052*(1.+.5*p.y)*sin(t-.78*p.y);
    // Beads cling to the dense vane. Work in screen axes for the sky reflection.
    vec2 q=vec2(2.);
    float radius=0.,shadow=1.;
    for(int i=0;i<13;i++){
        vec3 seed=hash33(vec3(23,7,i));
        vec3 bead=vec3((seed.xy-.5)*vec2(1.16,1.31),.008+.018*seed.z);
        if(i==0)bead=vec3(-.35,-.44,.106);
        if(i==1)bead=vec3(-.448,-.554,.036);
        if(i==2)bead=vec3(.322,.427,.058);
        if(i>2&&min(length(bead.xy+vec2(.35,.44)),length(bead.xy-vec2(.322,.427)))<.21)continue;
        vec2 v=transpose(basis)*(p-bead.xy)/bead.z;
        v.y*=1.045;
        v.x+=.035*v.y*v.y;
        float d=length(v);
        shadow*=1.-.93*(1.-band(length(v-vec2(.37,-.41)),1.,.38));
        shadow+=1.3*bell(5.*length(v-vec2(.79,-.79)));
        if(d<1.){q=v;radius=bead.z;}
    }
    float z=sqrt(max(.0,1.-dot(q,q)));
    vec2 sampleP=p;
    if(radius>0.)sampleP-=radius*basis*q*(.41+.23*(1.-z));
    vec3 col=plume(sampleP,garden(uv),t);
    if(radius==0.)return col*shadow;
    vec3 n=vec3(q,z);
    vec3 ray=reflect(normalize(vec3(.053*sin(t-p.y)*BREEZE,.025*cos(t)*BREEZE,-1.)),n);
    float F=.021+.979*pow(1.-z,5.);
    vec3 sky=mix(vec3(.03,.12,.098),vec3(1.1,2.1,3.1),band(ray.y,.18,.15));
    sky*=.14+.86*band(ray.x,-.87,.09);
    sky+=vec3(1.,.94,.85)*268.*bell(8.3*length(ray-vec3(-.53,.66,.53)));
    sky*=.48+.52*band(ray.y+.1*sin(7.*ray.x),.37,.11);
    sky+=vec3(9.,15.,21.)*bell(10.*length(ray-vec3(.49,.84,-.23)));
    vec3 water=col*(.13+1.3*band(q.x-q.y,.25,.73))*smoothstep(.0,.44,z);
    water+=vec3(.67,.92,.88)*bell(7.*(length(q)-.78))*bell(2.7*(q.x+q.y))*band(-q.y,.1,.34);
    return mix(water,sky,F);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0.);
    // Deterministic aperture samples, with the dew in focus.
    vec2 screen=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float blur=.71+.0036*iResolution.y*band(length(screen-vec2(.21,.015)),1.23,.54);
    for(int i=0;i<SAMPLES;i++){
        float angle=float(i)*2.399963;
        vec2 jitter=blur*sqrt((float(i)+.5)/float(SAMPLES))*vec2(cos(angle),sin(angle));
        vec2 uv=(2.*(fragCoord+jitter)-iResolution.xy)/iResolution.y;
        c+=tonemapAgXPunchy(photo(uv,6.2831853*fract(iTime/3.))*1.8);
    }
    fragColor=vec4(linearToSrgb(c/float(SAMPLES))+ditherTPDF(fragCoord,0),1.);
}
