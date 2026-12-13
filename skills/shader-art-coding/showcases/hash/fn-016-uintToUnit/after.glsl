// FIRST RAIN | peafowl, in a breeze
// @render time=0.7
const float pitch=54.;
const float tilt=1.055;
const float zoom=.968;
const float tauF=6.283185307;
// Scalar [0,1) samples are stable in the material coordinates of each barb.
float unitSeed(uint k){return uintToUnit(pcgHash(k));}
float bell(float x){return exp(-x*x);}
float sqrF(float x){return x*x;}
mat2 swivel(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}

// Surrounding train, well outside the focal plane.
vec3 velvet(vec2 p,float t){
    vec3 c=vec3(.0015,.004,.007);
    for(int i=0;i<3;i++){
        vec2 q=swivel(.63+float(i)*.47)*p+vec2(1.6-float(i)*1.47,.45-float(i)*.44);
        float r=length(q*vec2(.98,.75));
        float s=q.x+.28*q.y*q.y+.07*sin(q.y*4.+sin(t)*.2);
        float nap=.58+.14*sin(s*34.)+.09*sin(s*49.)+.07*cos(75.*s)+.1*sin(s*13.);
        c+=nap*(vec3(.005,.075,.054)*bell((r-.94)*3.)+
            vec3(.16,.078,.011)*bell((r-.65)*10.)+vec3(.005,.14,.19)*bell((r-.45)*6.));
    }
    return c;
}

// A level curve is a barb. Close to the rachis they leave at an
// angle, opening into a fan as the shaft runs out under the ocellus.
float strand(vec2 p,float t){
    float x=abs(p.x), y=p.y+.29;
    float wave=.013*sin(8.*y+6.*x+sin(t-.8*y))+.008*sin(16.*y-7.*x);
    return pitch*(.46*(sqrt(y*y+.048)-y)+x*(.77+.16*x+.135*sqrF(y-.72)+wave)
        +.012*sin(6.*x+3.*y)*x);
}
vec3 vane(vec2 p,float t,vec3 bg,float px){
    float x=abs(p.x), y=p.y;
    float row=strand(p,t);
    float side=sign(p.x);
    float a=y+.56*x;
    float light=.36*sin(t-.6*y)+.14*sin(2.*t-1.);
    float spread=smoothstep(37.,62.,row);
    float band=length(vec2((p.x+.035*sin(4.*y))*(1.12-.19*y),y-.055));
    float dark=length(vec2(p.x*1.15,y+.062+.145*bell((p.x-.02)*9.)));
    float shaft=max(0.,-.021*(y+.23));
    vec3 col=bg;
    for(int k=-1;k<=1;k++){
        float j=floor(row)+float(k);
        uint seed=uint(int(j)+200)*17u+uint(side>0.)*4367u;
        float u=unitSeed(seed),v=unitSeed(seed+1u),w=unitSeed(seed+2u);
        float wave=sin(7.*a+tauF*u+.42*sin(t+v*4.-a));
        float center=j+.5+(u-.5)*.31+(.118+.64*spread)*wave+.076*sin(29.*a+v*31.);
        float d=row-center;
        float end=.87+.31*v+.13*sin(j*.47)-.015*max(j-28.,0.)+.35*spread*wave;
        float taper=1.-smoothstep(end-.24,end,y);
        float width=(.64-.26*spread)*(.8+.37*w)*taper*(1.-spread*(1.-smoothstep(.26,.45,v)));
        if(abs(d)>width+.15||width<=.001)continue;
        float h=d/max(.015,width);
        float along=a*61.+u+sin(a*5.+v*15.)*.63;
        float rib=along-abs(h)*1.82;
        float bead=unitSeed(seed+uint(int(floor(rib))+1000)*157u);
        float teeth=.5+.5*cos(tauF*rib);
        float tooth=(teeth*.66+.34*bead)*clamp(1.5-px*158.,0.,1.);
        float r=band+.02*(u-.5)+.013*sin(7.*a+11.*v)+.009*(bead-.5);
        float angle=1.7*p.x+.48*y+.31*side*sin(4.*a)+light+.54*(w-.5)+.09*wave;
        float flare=bell(angle*3.7)+.56*bell((angle-1.6)*6.);
        float hue=.5+.5*sin(4.*angle+3.*u+1.6*a);
        vec3 c=mix(vec3(.008,.22,.14),vec3(.29,.36,.038),hue);
        c=mix(c,mix(vec3(.005,.043,.041),vec3(.064,.245,.162),hue),smoothstep(.79,.88,r));
        c=mix(c,mix(vec3(.32,.075,.017),vec3(.91,.5,.105),hue),1.-smoothstep(.695,.73,r));
        c=mix(c,vec3(.053,.018,.019),1.-smoothstep(.548,.61,r));
        c=mix(c,mix(vec3(.005,.29,.48),vec3(.008,.69,.47),hue),1.-smoothstep(.52,.552,r));
        c=mix(c,vec3(.006,.068,.47),1.-smoothstep(.326,.47,r));
        float pupil=smoothstep(.276,.309,dark+.015*(w-.5));
        c=mix(vec3(.003,.003,.016)+vec3(.003,.012,.047)*hue,c,pupil);
        float gloss=bell((h+.17)*5.);
        float cylinder=.26+.65*bell(h*1.55)+.75*tooth;
        c*=cylinder*(.35+.8*v)*(.27+1.21*flare+.35*hue);
        c+=mix(vec3(.02,.048,.098),vec3(.44,.66,.59),pupil)*gloss*(.025+flare)*(.15+.85*w);
        c+=vec3(.44,.57,.5)*tooth*tooth*flare*bead*pupil;
        // Fine grazing reflection along the exposed distal edge.
        float glint=bell((angle-.84*side+.19*sin(13.*a+v))*8.);
        c+=vec3(.46,.66,.43)*glint*(.09+.91*bead)*bell((h+.36)*2.6)*spread;
        float mask=1.-smoothstep(width-.18,width+.08,abs(d)+.095*(1.-tooth));
        col=mix(col,c,mask*smoothstep(0.,.115,width));
    }
    float q=(p.x+.22*shaft)/max(.001,shaft);
    col*=1.-.68*bell((q-1.)*.78)*smoothstep(0.,.003,shaft);
    vec3 bone=vec3(.57,.32,.091)*(.19+.69*bell(q*1.7)+.12*cos(23.*q))+
              vec3(.73,.62,.41)*bell((q+.21)*6.);
    return mix(col,bone,(1.-smoothstep(shaft-px,shaft+px,x))*smoothstep(0.,.003,shaft));
}

// Each bead is pinned to the same material point as the vane.
// The broken horizon in the sky reflection represents a canopy.
void beadField(vec2 p,vec2 anchor,float radius,float phase,inout vec4 hit){
    vec2 q=(p-anchor)/radius;
    q=swivel(phase)*q;
    q*=vec2(1.05,.96);
    float d=length(q)*(1.+.026*sin(q.x*4.+phase)*clamp(q.y,-1.,1.));
    if(d<hit.z)hit=vec4((p-anchor)/radius,d,radius);
}

vec3 dew(vec2 p,float t,float px,vec3 bg){
    vec4 hit=vec4(0.,0.,3.,0.);
    beadField(p,vec2(.349,.195),.108,1.,hit);
    beadField(p,vec2(.502,.314),.041,2.,hit);
    beadField(p,vec2(.265,.327),.018,0.,hit);
    beadField(p,vec2(-.31,-.45),.062,.3,hit);
    beadField(p,vec2(-.37,-.535),.023,1.,hit);
    beadField(p,vec2(-.448,.353),.033,2.,hit);
    beadField(p,vec2(.082,-.713),.026,1.,hit);
    vec2 q=hit.xy;
    float d=hit.z;
    vec2 sun=swivel(.09*sin(t-p.y))*normalize(vec2(-.974,.226));
    float z=sqrt(max(0.,1.-d*d));
    float r=length(q);
    vec2 axis=q/max(.00001,r);
    float front=dot(axis,sun);
    float radius=hit.w;
    vec2 offset=radius*q*(.39+.43*(1.-z));
    vec3 c=vane(p-offset*(1.-smoothstep(.99,1.,d)),t,bg,px);
    if(d>=2.)return c;
    float shadow=bell(length(q+.4*sun)*1.12)*(1.-smoothstep(1.5,2.,d));
    float contact=bell((d-1.)*7.5);
    vec3 floorCol=c*(1.-.97*shadow)*(1.-contact*(.56-.25*front));
    float fres=.026+.95*pow(1.-z,4.);
    float flash=bell((d-.76)*6.4)*pow(max(0.,-front),5.);
    vec2 refl=2.*z*axis*min(1.,d);
    float up=dot(refl,sun);
    float across=dot(refl,vec2(sun.y,-sun.x));
    vec3 sky=mix(vec3(.014,.031,.027),vec3(.58,.82,1.25),
        smoothstep(.19,.37,up+.11*sin(13.*across)+.07*sin(across*33.)));
    float sunspot=bell((up-.81)*16.)*bell((across+.15)*4.)*smoothstep(.45,.8,z);
    float pin=bell(length(q-sun*.47-vec2(.0,.087)) * 21.);
    vec3 glass=c*(.14+.62*z+flash*2.5)+vec3(.27,.46,.36)*flash;
    glass=mix(glass,sky,fres+.074);
    glass+=vec3(1.,.94,.8)*(sunspot*2.1+pin*6.+.34*bell((d-.95)*37.)*max(0.,front));
    return mix(glass,floorCol,smoothstep(.96,1.,d));
}

vec3 photograph(vec2 uv,float t,float px){
    vec2 p=swivel(tilt+.018*sin(t))*(uv-vec2(.11,0.))/zoom;
    p.x+=.033*sin(t-1.5*p.y)+.046*p.y*p.y;
    p.y-=.013+.012*cos(t);
    vec3 bg=velvet(uv,t);
    vec3 c=dew(p,t,px,bg);
    return c*(.92-.13*dot(uv,uv));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0.);
    float px=2./iResolution.y;
    for(int i=0;i<12;i++){
        vec2 sub=fract(vec2(.754877666,.569840296)*(float(i)+.5))-.5;
        vec2 uv=(2.*(fragCoord+sub)-iResolution.xy)/iResolution.y;
        c+=photograph(uv,tauF*fract(iTime/3.),px)/12.;
    }
    fragColor=vec4(linearToSrgb(c/(.76+.34*c)),1.);
}
