// Rain on the imago • structural colour under a moving canopy
// @render time=0.35
const float TA = 6.2831853;
const float SCALE = 4.15;
const float FLEX = 0.055;
const float DEW = .365;
float bell(float x){return exp(-x*x);}
float sat1(float x){return clamp(x,0.0,1.0);}

// A bent sheet with two ranks of overlapping cuticle per socket.
// Draw roots first, then the projecting tips from earlier rows.
vec3 wing(vec2 uv,float t,float blur) {
    vec2 p=mat2(.865,.502,-.502,.865)*uv*SCALE;
    p.x+=.32*sin(.48*p.y+.24*p.x)+.08*sin(.95*p.y);
    p.y+=.31*sin(.65*p.x)+.085*cos(1.43*p.x+.32*p.y);
    float px=SCALE*blur;
    vec3 col=vec3(.004,.002,.006);
    float tilt=.97*sin(t)+.48*p.x-.14*p.y+.6*sin(.72*p.y+.1*p.x);
    for(int j=0;j<4;j++){
        float row=floor(p.y)-float(j);
        float shift=.5*mod(row,2.0);
        for(int i=-1;i<=1;i++){
            vec2 id=vec2(floor(p.x-shift)+float(i),row);
            for(int layer=0;layer<2;layer++){
                vec3 site=vec3(id,float(layer));
                vec3 r=hash33(site);
                vec3 s=hash33(site+vec3(0,0,7));
                vec3 h=hash33(site+vec3(0,0,13));
                vec2 q=p-id-vec2(shift+.5,.0)-.46*(r.xy-.5);
                bool ground=layer==0;
                q.x+=(s.x-.5)*.165*q.y+.075*sin(q.y*1.43+TA*h.x);
                float y=q.y/(1.88+.72*s.y+(ground?.18:0.0));
                float w=.39+.21*r.z+(ground?.08:0.0);
                float x=q.x/w;
                if(abs(x)>1.9||y>1.25||y<0.0)continue;
                // Unequal teeth, occasional broken corners and rounded shoulders
                float flutes=(10.0+floor(9.0*h.y))*x+s.z*TA;
                float chip=.19*bell((x-.7*h.x)*7.0)*smoothstep(.69,.97,h.z);
                float end=2.2*(y-1.0)+.20*x*x+.14*x*x*x*x
                    +(.025+.052*h.x)*cos(flutes)+.023*sin(23.0*x+h.z*TA)+chip;
                float side=abs(q.x)-w+.26*bell(2.7*y)+.015*cos(y*21.0+s.z);
                float d=length(max(vec2(side,end),0.0))+min(max(side,end),0.0)-.018;
                d=max(d,.33-q.y);
                if(d>.38+px)continue;
                float gap=.16+.27*s.z;
                float shadow=1.0-smoothstep(-.03-px,gap+px,d);
                col*=1.0-shadow*vec3(.87,.88,.82);
                if(d>px)continue;
                // Curved diffraction ridges and finer transverse bridges.
                float across=x*(1.12-.16*y);
                float phase=(53.0+14.0*h.x)*across+s.z*TA+.23*sin(x*13.0+y*9.0);
                float contrast=bell(16.0*px/w);
                float rib=.5+.5*cos(phase)*contrast;
                float barb=cos(108.0*q.y+4.0*sin(phase*.5))*bell(42.0*px);
                float edge=bell((d+.022)/(.022+px));
                float a=tilt*.55+(.42+.3*r.z)*x+.9*(s.z-.5)+.64*(y-.75);
                float ir=bell(a*.9);
                float band=abs(id.y+.39*id.x+1.65+1.25*sin(.69*id.x)+.78*(r.x-.5));
                vec3 c=mix(vec3(.027,.017,.046),vec3(.014,.125,.61),bell(a*.61));
                c=mix(c,vec3(.018,.54,.65),ir*ir);
                if(band<1.2+.32*s.y)c=mix(vec3(.36,.066,.009),vec3(1.36,.61,.145),r.z);
                else if(band<1.95||ground)c=vec3(.039,.028,.023);
                c*= (.42+.96*rib+.23*barb)*(.44+.76*h.y)*(.18+.92*y*y);
                float glint=bell(4.0*a+.21*sin(phase))*pow(rib,3.0);
                c+=vec3(.62,.84,1.0)*(glint*1.54+.06*edge)*(.28+.85*h.z);
                // Interrupted lamellae follow each ridge down the blade.
                float ribID=floor(phase/TA+.5);
                vec3 facet=hash33(vec3(id,32.0+ribID+48.0*float(layer)));
                float cut=.5+.5*cos(phase*2.0+.6);
                c*=1.0+contrast*(.65*(facet.y-.5)+.44*(cut-.5));
                c+=vec3(.62,.83,1.0)*contrast*bell(6.0*(a+.26*facet.x))
                    *bell((y-facet.z)*9.0)*rib*2.0;
                c+=edge*(.03+.22*ir)*rib*vec3(.65,.89,1);
                col=mix(col,c,1.0-smoothstep(-px,px,d));
            }
        }
    }
    return col*(.13+1.34*bell(.85*uv.x+1.14*uv.y-.19*cos(t)))*(.52+.48*bell(.69*uv.y));
}

// Hemispherical cap with a small contact footprint, soft penumbra and
// concentrated transmitted light. The wet surface reflects two sky openings.
vec3 drop(vec3 base,vec2 uv,vec2 center,float radius,float t,float px){
    vec2 q=(uv-center)/radius;
    float r=length(q);
    float aa=px/radius;
    vec2 sun=vec2(-.51,.65)+.09*vec2(sin(t),cos(t));
    float shade=length(q+.78*sun);
    base*=1.0-.84*(1.0-smoothstep(.48,1.48,shade));
    base*=1.0-.72*bell((r-.91)/.22);
    base+=(base*4.5+vec3(.018,.045,.059))*bell((shade-.58)/.145)*bell(length(q+1.33*sun)*2.8);
    if(r>1.0+aa)return base;
    float z=sqrt(max(0.0,1.0-r*r));
    vec3 n=vec3(q,z);
    vec3 refl=reflect(vec3(0,0,-1),n);
    vec3 transmitted=refract(vec3(0,0,-1),n,.7502);
    vec2 hit=q-transmitted.xy*(z+.64)/min(-.01,transmitted.z);
    vec3 inner=wing(center+radius*hit,t,px*(.85+1.8*r*r));
    float f=.023+.977*pow(1.0-z,5.0);
    vec3 sky=mix(vec3(.012,.024,.037),vec3(.44,.81,1.15),smoothstep(.01,.77,refl.y));
    float gap=refl.y+.14*sin(8.0*refl.x+t)+.04*sin(33.0*refl.x)-.16*refl.z;
    sky*=.18+4.24*smoothstep(.37,.47,gap);
    vec2 l=refl.xy-sun;
    sky+=vec3(1,.94,.79)*(950.0*bell(length(l*vec2(11,28)))*smoothstep(.0,.45,refl.z)
        +83.0*bell(length((l+vec2(.18,.08))*vec2(17,28))));
    vec3 water=inner*(.13+1.5*bell(length(q+.59*sun)*2.0))*(1.0-f)+sky*f;
    water+=vec3(.18,.35,.52)*bell((r-.89)/.041)*sat1(-dot(q,sun));
    return mix(base,water,1.0-smoothstep(1.0-aa,1.0+aa,r));
}
vec3 scene(vec2 uv,float t,float px){
    vec3 c=wing(uv,t,px);
    c=drop(c,uv,vec2(.41,.065),DEW,t,px);
    c=drop(c,uv,vec2(-.54,-.32),.135,t,px);
    c=drop(c,uv,vec2(-.78,-.27),.053,t,px);
    return c;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t=TA*iTime/3.0;
    uv+=FLEX*vec2(sin(t+.48*uv.y),.53*cos(t+.82*uv.x));
    float px=2.0/iResolution.y;
    float defocus=abs(uv.y-.29*uv.x+.035*cos(t));
    float coc=.021*smoothstep(.22,1.38,defocus);
    vec3 c=vec3(0);
    for(int k=0;k<8;k++){
        float a=2.4*float(k);
        vec2 disk=sqrt((float(k)+.5)/8.0)*vec2(cos(a),sin(a));
        c+=scene(uv+disk*(coc+.51*px),t,.62*px+.32*coc);
    }
    c*=.21*bell(.45*length(uv));
    fragColor=vec4(linearToSrgb(tonemapAgXPunchy(c))+ditherTPDF(fragCoord,0),1);
}
