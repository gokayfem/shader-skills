// Courtship | a peacock train in a passing draught
// @render time=0.35
#define DEBUG_MODE 0 // 5 wind field
const float BREEZE=.072;
const float PITCH=.019;
const float EXPOSURE=1.25;
float bell(float x){return exp(-x*x);}
float field(vec2 p,float a){
    return gradientNoise(p*1.18+.61*vec2(cos(a),sin(a)))+
        .32*gradientNoise(3.3*p+.42*vec2(cos(2.*a),-sin(2.*a)));
}
// Far vanes, softened to suggest a soft circle of confusion.
vec3 coverts(vec2 p,float a){
    float fog=gradientNoise(p*1.8)+.35*gradientNoise(4.7*p);
    vec3 c=vec3(.001,.005,.006);
    for(int i=0;i<3;i++){
        float k=float(i);
        float t=p.y+.22*p.x*p.x-(.05+.43*k)*p.x+.018*sin(a+k)+fog*.065;
        float h=gradientNoise(vec2(t*(11.+3.*k),k*15.+p.x*.64));
        float v=bell((p.y+.52*p.x+.75-k*.81)*2.1);
        c+=mix(vec3(.012,.062,.055),vec3(.18,.102,.019),smoothstep(.12,.48,fog))*
            v*exp(2.4*h)*(.36+.54*fog);
    }
    // Sunlight caught by distant, out-of-focus barbs.
    for(int i=0;i<15;i++){
        vec2 rnd=hash22(vec2(float(i),47.));
        vec2 pos=vec2(-1.08,.58)+vec2(1.3,.75)*(rnd-.5);
        float d=length(p-pos-.023*vec2(cos(a+rnd.x),sin(a)));
        c+=vec3(1.,.72,.33)*(.006+.075*rnd.y*rnd.y)*
            (1.-smoothstep(.01+.072*rnd.x,.085+.072*rnd.x,d));
    }
    return c;
}
float edge(float r,float c){return smoothstep(c-.016,c+.016,r);}
vec3 vane(vec2 uv,float a){
    vec2 p=mat2(.69,.724,-.724,.69)*(uv-vec2(.172,-.045))*1.092;
    float w=field(p,a);
#if DEBUG_MODE == 5
    return vec3(.35+w*.5);
#endif
    p.x+=.058*p.y*p.y+BREEZE*(sin(a-.9*p.y)*(.85+.28*p.y)+w*smoothstep(.0,.68,abs(p.x)));
    p.y+=.024*cos(a)*p.x;
    float x=abs(p.x), side=sign(p.x);
    float crown=smoothstep(-.4,.95,p.y);
    float s=sqrt(x*x+.078*crown*crown);
    s-=.24*crown;
    float root=p.y-.43*s-.59*x*x;
    root+=.039*gradientNoise(vec2(p.x*2.,root*3.2))+.023*x*field(p+1.3,a-.72);
    root+=.012*gradientNoise(vec2(p.x*4.,root*12.))*x;
    float row=root/PITCH;
    float id=floor(row);
    if(id>=-10.) side=1.; // continuous across the crown
    vec2 seed=hash22(vec2(id,side));
    float z=fract(row)-.5;
    float jitter=gradientNoise(vec2(x*9.,id+side*.3));
    z+=.11*jitter;
    float shape=length(vec2(p.x*1.14,p.y-.09*x*x));
    float r=shape+.035*gradientNoise(p*4.)+.063*(seed.x-.5)+.034*jitter;
    float core=length(vec2( .87*p.x,1.24*(p.y+.06-.124*bell(9.*x))))+.023*(seed.y-.5)+.015*jitter;
    // Separation into free barbs beyond the interlocked eye.
    float freeEnd=smoothstep(.765,1.015,r+.21*(seed.y-.5));
    float breadth=mix(.51,.075+.115*seed.y,freeEnd);
    float alpha=(1.-smoothstep(breadth-.047,breadth+.047,abs(z)))*
        (1.-smoothstep(.891,1.048,shape+.123*(seed.x-.5)-max(0.,-p.y-.43)*1.63));
    float tilt=.57*p.x+.24*p.y+.18*w+.125*sin(a-.7*p.y)+.13*(seed.y-.5)+.09*jitter;
    float flash=bell((tilt+.08)*4.8);
    // Structural color transition at grazing incidence.
    vec3 ink=vec3(.003,.001,.011)+vec3(.009,.004,.05)*flash;
    vec3 cobalt=mix(vec3(.012,.012,.59),vec3(.004,.25,.94),smoothstep(-.33,.28,tilt+.21*jitter));
    vec3 c=mix(ink,cobalt,edge(core,.31));
    c=mix(c,vec3(.002,.69,.72),edge(r+.08*tilt,.417));
    c=mix(c,vec3(.012,.064,.057),edge(r,.511));
    c=mix(c,mix(vec3(.47,.105,.027),vec3(.86,.48,.09),smoothstep(.51,.74,r+.11*tilt)),edge(r,.54));
    c=mix(c,vec3(.035,.39,.092),edge(r,.717));
    c=mix(c,mix(vec3(.006,.17,.127),vec3(.29,.24,.049),seed.x*seed.x),edge(r,.83));
    // Paired rows of barbules slope distally on either side of each ramus.
    float along=(x+.34*x*x)*97.+seed.x*15.-abs(z)*1.36+.25*jitter;
    float ribs=.5+.5*cos(TAU*along)*smoothstep(170.,540.,iResolution.y);
    float ridge=bell((z+.06)*10.);
    float height=sqrt(max(0.,1.-z*z*3.95));
    float shimmer=gradientNoise(vec2(along*.55,id*4.+z*2.));
    float light=.20+3.35*flash+.89*bell((tilt-.42)*6.);
    c*=light*(.42+1.08*seed.y)*(.18+.94*height)*(.52+.55*ribs+1.05*shimmer);
    c*=1.-.83*ridge;
    c+=vec3(.73,.95,1.)*bell((z+.135)*27.)*(.01+.19*flash)*(.44+.56*seed.x);
    c+=vec3(.44,.8,.93)*bell(18.*(tilt+.18*z+.18*shimmer))*.29*ribs*smoothstep(.24,.36,core);
    vec3 bg=coverts(uv,a)*(.09+.6*smoothstep(.75,1.6,shape));
    c=mix(bg,c,alpha);
    // Quill contact shadow and longitudinal satin highlight.
    float radius=max(.0001,(-p.y-.16)*.024);
    float u=p.x/radius;
    float stem=1.-smoothstep(-.28,-.18,p.y);
    c*=1.-.82*stem*bell((u-.68)*.78);
    vec3 bone=mix(vec3(.065,.023,.008),vec3(.78,.49,.18),bell((u+.32)*1.5));
    bone+=vec3(.72,.59,.37)*bell((u+.46)*6.);
    bone*=.67+.38*gradientNoise(vec2(u*5.,p.y*9.));
    return mix(c,bone,stem*(1.-smoothstep(radius-.001,radius+.001,x)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float a=TAU*fract(iTime/3.);
    vec3 c=vec3(0.);
    for(int i=0;i<16;i++){
        vec2 uv=(2.*(fragCoord+(vec2(i%4,i/4)-1.5)/4.)-iResolution.xy)/iResolution.y;
        vec3 l=max(vec3(0.),vane(uv,a))*EXPOSURE*exp(-.36*dot(uv,uv));
        c+=l/(1.+l)/16.;
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.);
}
