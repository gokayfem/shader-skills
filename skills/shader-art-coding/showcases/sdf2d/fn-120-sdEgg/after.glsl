// Lapis | peacock train in a cross breeze
// @render time=0.25
const float TILT=1.13;
const float PITCH=84.;
const float SWAY=.062;
float veil(float d,float w){return 1.-smoothstep(-w,w,d);}
float bell(float x){return exp(-x*x);}
float sqr(float x){return x*x;}

// Out of focus neighboring vanes. Wider defocus extinguishes the fine shafts.
vec3 train(vec2 p,float t){
    vec3 c=vec3(.002,.006,.007);
    for(int i=0;i<4;i++){
        float k=float(i);
        vec2 q=p+vec2(-1.4+.87*k,.08*sin(t+k));
        float h=q.x+.44*q.y+.23*q.y*q.y+.24*sin(k*3.8+q.y*2.);
        float v=valueNoise(vec2(13.*h+80.*k,q.y*1.5));
        vec3 tint=mix(vec3(.004,.095,.086),vec3(.34,.19,.027),smoothstep(.3,.95,valueNoise(vec2(h*3.+k,q.y))));
        c+=tint*bell(h*2.9)*(.03+.49*v*v)*(.3+.7*bell((q.y-.6*sin(k*8.))*2.));
    }
    return c;
}

// One coordinate follows the barb, the other counts barbs from the rachis.
vec3 plume(vec2 p,float t,float px,vec3 back){
    float y=p.y;
    float side=sign(p.x);
    float x=abs(p.x);
    float drift=sin(t-2.4*y);
    float flex=.24*drift+.07*sin(2.*t+y*4.);
    float s=1.+.29*cos(3.3*y+.24)+.04*sin(7.*y+side);
    float root=.188*log(1.+exp(-6.1*(y+.50)))-.102*y;
    float u=x/s+root;
    float loose=smoothstep(.34,.90,u);
    u+=.012*sin(6.*y+side*2.+u*8.)+.006*sin(12.*y-u*10.);
    u+=loose*(.046*sin(5.*y+5.*u+side+flex)+.019*sin(4.*y+18.*u+side+drift*.3));
    float lane=u*PITCH;
    float seed=step(0.,p.x)*293.;
    float eye=sdEgg(p,.56,.22);
    float pool=sdEgg(p+vec2(.005,.046),.372,.215);
    float heart=sdEgg(p+vec2(.008,-.008-.131*bell(12.*(p.x+.012))),.246,.185);
    float vane=veil(eye-.027,.058);
    vec3 col=back*(1.-.88*veil(eye-.06,.14));
    float glancing=smoothstep(0.,.11,x)*side*(.55*y+.25*sin(4.*y)+.34*x)+flex-.11;
    float beam=bell(3.6*(p.x+.39*y-.8*flex));
    float shaft=veil(y+.49,.095);
    for(int j=-3;j<=3;j++){
        float ix=floor(lane)+float(j);
        float id=ix+seed;
        float a=hash11(id), b=hash11(id+153.), c=hash11(id+430.);
        float f=lane-ix-.5+.34*(a-.5)+(.14+1.84*loose)*sin(y*(6.+b*5.)+c*6.+flex);
        if(abs(f)>1.45) continue;
        float tip=1.19-.26*x+.29*(a-.5)-.64*smoothstep(.38,1.25,u);
        float lengthMask=veil(y-tip,.034)*veil(u-1.58-.48*b,.08);
        float taper=smoothstep(0.,.22,tip-y);
        float w=mix(.115+.23*c,.57,vane)*(.26+.74*taper);
        // Lens softens the receding, unzipped outer vane.
        float af=px*PITCH*.39+.22*smoothstep(.12,.57,eye);
        float density=mix(1.,.12+.88*smoothstep(.16,.59,b),loose);
        lengthMask*=density;
        // The angled rows of barbules skip, break and catch the strip light.
        float z=y*(203.+45.*c)-abs(f)*1.85+7.*x;
        float node=mix(valueNoise(vec2(id,z)),.5,smoothstep(.63,2.5,px*228.));
        float twig=.5+.5*cos(z*6.28318)*veil(px*218.-.46,.35);
        float fill=veil(abs(f)-w*(.68+.51*node+.15*twig),af)*lengthMask;
        float rib=veil(abs(f)-.092*taper,af)*lengthMask;
        float shift=.033*(a-.5)+.004*sin(z*.28)+.008*(node-.5);
        float hue=.5+.5*sin(glancing*5.+a+1.4*y);
        vec3 green=mix(vec3(.04,.103,.009),vec3(.002,.155,.094),hue);
        vec3 gold=mix(vec3(.32,.066,.012),vec3(.77,.45,.065),hue);
        vec3 teal=mix(vec3(.001,.17,.42),vec3(.005,.59,.39),hue);
        vec3 indigo=mix(vec3(.014,.004,.126),vec3(.001,.132,.66),hue);
        vec3 ink=vec3(.001,.0015,.012);
        vec3 pigment=mix(green,gold,veil(eye+shift,.033));
        pigment=mix(pigment,vec3(.095,.025,.007),veil(eye+.089+shift,.018));
        pigment=mix(pigment,teal,veil(eye+.121+shift,.014));
        pigment=mix(pigment,indigo,veil(pool+shift*.66,.026));
        float dark=veil(heart+shift*.48,.014);
        pigment=mix(pigment,ink,dark);
        float flash=bell(5.5*(glancing+.66*(c-.5)+.17*(node-.5)));
        float diffuse=(.12+.73*beam+1.64*flash)*(.36+1.2*b)*(.17+1.42*node+.17*twig);
        vec3 bar=pigment*diffuse;
        bar+=vec3(.48,.66,.48)*(.015+.72*flash)*rib*(1.-.974*dark)*(.15+node);
        bar+=gold*8.*bell(13.*(glancing+.43*(a-.5)))*sqr(node)*rib*(1.-vane);
        col*=1.-.54*lengthMask*veil(abs(f-.19)-w,af+.16);
        col=mix(col,bar,max(fill,rib));
    }
    float width=.003+.022*max(0.,-y-.35);
    float q=p.x/width;
    col*=1.-shaft*.72*bell((q-.88)*.58);
    vec3 quill=vec3(.34,.18,.048)*(.12+.85*bell((q+.35)*1.6)+.92*bell((q+.52)*9.));
    quill*=.71+.46*valueNoise(vec2(q*7.,y*17.));
    return mix(col,quill,shaft*veil(x-width,px));
}
vec3 exposure(vec2 uv,float t,float px){
    float r=TILT+SWAY*sin(t);
    vec2 p=mat2(cos(r),-sin(r),sin(r),cos(r))*uv;
    p.y+=.11;
    p.x-=.043*sin(t-2.*p.y)+.023*cos(5.*p.y);
    vec3 col=plume(p,t,px,train(uv,t));
    return tonemapAgX(col*1.32/(1.+.28*dot(uv,uv)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 col=vec3(0.);
    float px=2./iResolution.y;
    for(int i=0;i<9;i++){
        vec2 off=(vec2(i%3,i/3)-1.)/3.;
        col+=exposure((2.*(fragCoord+off)-iResolution.xy)/iResolution.y,6.2831853*mod(iTime,3.)/3.,px)/9.;
    }
    fragColor=vec4(linearToSrgb(col)+ditherTPDF(fragCoord,0),1.);
}
