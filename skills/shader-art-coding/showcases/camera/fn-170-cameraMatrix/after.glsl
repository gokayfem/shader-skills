// Canopy crossing | Morpho, high-speed pursuit
// @render time=0.04
const float BANK = .195;
const float FOCAL = 3.5;
const float STROKE = .34;
const int AA = 4;
float sq(float x){return x*x;}
float bell(float x){return exp(-x*x);}

vec3 grove(vec2 p){
    vec2 q=mat2(.87,.49,-.49,.87)*p;
    float sun=bell((q.x+1.24)*.78)*bell((q.y-1.15)*.6);
    float v=valueNoise(q*1.5)+.49*valueNoise(q*3.3)+.24*valueNoise(q*6.);
    vec3 c=mix(vec3(.001,.005,.009),vec3(.026,.132,.105),smoothstep(.52,1.48,v));
    c+=sun*vec3(.51,.29,.06)*sq(v);
    for(int i=0;i<56;i++){
        vec3 h=hash32(vec2(float(i),25));
        vec2 center=(h.xy-.5)*vec2(5.9,3.75);
        float d=length(q-center);
        float radius=.032+.191*sq(h.z);
        float light=1.-smoothstep(radius*.72,radius+.045,d);
        c+=mix(vec3(.041,.077,.055),vec3(1.6,1.25,.53),sun)*light*(.1+sq(h.z));
    }
    // Defocused pinnae crossing the light, anchored behind the flight path.
    for(int i=0;i<2;i++){
        vec2 f=i==0?p-vec2(1.85,-.83):vec2(-p.x,p.y)-vec2(1.9,-1.06);
        f=mat2(.8,.6,-.6,.8)*f;
        f.x+=.21*f.y*f.y;
        float blade=abs(f.x);
        float u=f.y-.43*blade-.39*blade*blade;
        float k=floor(u*3.+.5);
        float len=(.82-.28*abs(k*.29))*(.75+.45*hash11(k+23.));
        float d=length(vec2((blade-.5*len)/max(.1,.5*len),(u-k/3.)/.115));
        float mask=(1.-smoothstep(.25,1.95,d))*(1.-smoothstep(1.,1.65,abs(u)));
        c=mix(c,vec3(.002,.018,.014),.86*max(mask,.87*bell(f.x/.077)));
    }
    return c;
}

// Catmull-Rom through control points of the polar outline.
float outline(float a,bool fore){
    const float f[13]=float[13](0.,0.,.22,.56,.91,1.23,1.43,1.58,1.39,.77,.28,0.,0.);
    const float h[13]=float[13](0.,0.,.45,.74,.88,.96,1.,1.03,.99,.85,.56,0.,0.);
    float u=clamp(fore?(a+.72)/1.81:(a+1.66)/2.1,0.,.99999)*10.;
    int k=int(u);
    vec4 b=fore?vec4(f[k],f[k+1],f[k+2],f[k+3]):vec4(h[k],h[k+1],h[k+2],h[k+3]);
    float x=fract(u);
    return mix(b.y,b.z,x*x*(3.-2.*x))+.5*x*(1.-x)*mix(b.z-b.x,b.y-b.w,x);
}

// Bowed sheet, z = -bend*x*x in local coordinates. Use the near root.
void wing(vec3 ro,vec3 rd,float side,bool fore,float beat,inout vec3 c,inout float depth){
    float tilt=.48+STROKE*sin(beat)+side*.045*cos(beat);
    vec3 span=vec3(side*cos(tilt),0,sin(tilt));
    vec3 n=vec3(-side*sin(tilt),0,cos(tilt));
    vec3 o=ro-vec3(side*.023,fore?.065:.041,fore?.062:-.016);
    float bend=.094*cos(beat)+.037;
    float ox=dot(o,span),dx=dot(rd,span),dz=dot(n,rd);
    float B=dz+2.*bend*dx*ox,C=dot(n,o)+bend*ox*ox;
    float disc=B*B-4.*bend*dx*dx*C;
    if(disc<=0.)return;
    float t=2.*C/max(.00001,-B+sqrt(disc));
    vec2 q=vec2(ox+t*dx,o.y+t*rd.y);
    if(q.x<0.||t>depth||t<0.)return;
    float a=atan(q.y,q.x+.00001),r=length(q);
    float rim=outline(a,fore);
    if(r>rim+.11)return;
    vec2 seed=q+vec2(3.*side,fore?0.:7.);
    float grain=valueNoise(seed*85.);
    float cloud=valueNoise(seed*12.);
    // Veins fan out from a closed discal cell, with slight curvature.
    vec2 axis=fore?vec2(.948,.318):vec2(.81,-.586);
    vec2 st=vec2(dot(axis,q),dot(vec2(-axis.y,axis.x),q));
    float l=fore?.67:.43;
    float w=st.y-.045*sin(5.*st.x);
    float cell=length(vec2((st.x-.47*l)/(.53*l),w/.107));
    float angle=atan(w,max(.045,st.x-.24*l));
    float fan=angle*(fore?5.15:3.8)+.36*sin(5.*a)+.45*sin(4.*r+2.*a);
    float phase=fract(fan+.5)-.5;
    float relief=cos(TAU*phase);
    float slope=(outline(a+.004,fore)-outline(a-.004,fore))/.008;
    float edgeScale=inversesqrt(1.+sq(slope/max(.2,rim)));
    // Keep edge wear a function of angle alone so it cannot detach.
    float wear=.006*(valueNoise(vec2(a*148.,side))-.5)+.013*(valueNoise(vec2(a*21.,side))-.5);
    float margin=(rim-r+wear+.012*relief)*max(.28,edgeScale);
    if(margin<=0.||r<.005)return;
    depth=t;
    float vein=min(abs(cell-1.)*.088,abs(phase)*(.07+.16*r)+max(0.,1.-cell)*.18);
    float ridge=bell(vein/.0055)*smoothstep(.04,.32,r);
    vec3 normal=normalize(n+span*(2.*bend*q.x+.029*relief)+vec3(0,.085*sin(TAU*phase)+.06*(cloud-.5),0));
    vec3 key=normalize(vec3(-.52,.65,.79));
    float light=max(dot(normal,key),0.);
    float flash=dot(normal,normalize(key-rd));
    float fibres=valueNoise(vec2(r*14.,a*126.));
    float gleam=bell((flash-.973+.04*(fibres-.5)-.053*r)/.11);
    float hue=smoothstep(.24,.97,flash+.076*cloud-.084*relief);
    vec3 blue=mix(vec3(.044,.007,.17),vec3(.002,.087,.57),hue);
    blue+=vec3(.009,.47,.56)*gleam*(.7+.6*cloud);
    blue*=(.42+light+.14*sin(TAU*phase))*(.71+.57*fibres);
    vec3 ink=vec3(.012,.006,.006)*(.53+light)+vec3(.006,.009,.018)*gleam;
    float border=margin-.065-.023*relief-.04*cloud-.031*grain;
    if(fore)border-=.092*smoothstep(.34,.53,a)*smoothstep(.5,1.25,r);
    c=mix(ink,blue,smoothstep(-.038,.036,border));
    float spots=fract(a*(fore?8.6:6.8)+.18*cloud)-.5;
    float dotRow=bell((margin-.049)/.017)*bell(spots/.156);
    if(fore)dotRow+=smoothstep(.31,.49,a)*bell((margin-.135)/.036)*bell((spots+.04)/.226);
    c+=vec3(1.,.85,.58)*dotRow*smoothstep(.68,1.,r)*smoothstep(.22,.59,edgeScale)*(.36+light);
    c=mix(c,ink,.82*ridge);
    c+=vec3(.35,.19,.075)*bell(margin/.012)*(.3+light);
    // Staggered imbricate scales, aligned with local growth.
    vec2 tile=vec2(r*159.,a*131.);
    tile.y+=.5*mod(floor(tile.x),2.);
    float scale=hash12(floor(tile)+side*123.);
    c*=.52+.53*scale+.39*grain+.088*sin(tile.x*TAU);
    c+=vec3(.7,.39,.14)*pow(max(0.,1.+dot(normal,rd)),4.)*(.24+scale);
    c*=.2+.8*smoothstep(.01,.34,r);
    if(!fore){
        // Project toward the soft key through the raised forewing.
        vec2 shadow=q+vec2(dot(key,span),key.y)*.078/max(.24,dot(n,key))-vec2(.078*sin(tilt),.024);
        float shade=outline(atan(shadow.y,max(.001,shadow.x)),true)-length(shadow);
        c*=.28+.72*(1.-smoothstep(-.16,.14,shade));
    }
}
void body(vec3 ro,vec3 rd,vec3 center,vec3 radius,inout vec3 c,inout float depth){
    vec3 o=(ro-center)/radius,d=rd/radius;
    float b=dot(d,o),k=dot(d,d),disc=b*b-k*(dot(o,o)-1.);
    if(disc<0.)return;
    float t=(-b-sqrt(disc))/k;
    if(t>depth)return;
    depth=t;
    vec3 n=normalize((o+t*d)/radius);
    vec3 pos=ro+t*rd;
    vec3 key=normalize(vec3(-.52,.65,.79));
    float lit=max(0.,dot(n,key));
    float rim=sq(1.-max(0.,dot(n,-rd)));
    float spec=max(dot(n,normalize(key-rd)),0.);
    vec2 hair=vec2(pos.x*310.,pos.y*68.+abs(pos.x)*55.);
    float fur=valueNoise(hair)+.46*hash12(hair*2.);
    float joint=bell(sin(55.*pos.y)/.28);
    vec3 russet=vec3(.098,.043,.015);
    vec3 coat=mix(russet,vec3(.011,.069,.114),smoothstep(.02,.07,abs(pos.x)));
    c=coat*(.19+lit)*sq(fur+.24)+vec3(.53,.31,.135)*rim*fur;
    c+=vec3(.085,.18,.24)*pow(spec,14.)*sq(fur);
    if(center.y<0.)c*=.45+.45*(1.-joint);
    if(radius.x<.04){
        c=vec3(.035,.016,.011)*(.31+lit)*(.68+.58*fur)+vec3(.13,.23,.27)*rim;
        c+=vec3(.72,.9,1.)*(.22*pow(spec,9.)+1.7*pow(spec,85.));
    }
}

// Clubbed antennae on a gently swept plane above the eyes.
void antenna(vec3 ro,vec3 rd,float side,float ph,inout vec3 c,inout float depth){
    float t=(.094-ro.z)/rd.z;
    vec2 p=ro.xy+t*rd.xy;
    float u=clamp((p.y-.266)/.48,0.,1.);
    float x=.023+.109*u+(.161+.021*sin(4.*ph+side))*u*u;
    float width=.005-.002*u+.009*bell((u-.974)/.046);
    float d=length(p-vec2(side*x,.266+.48*u));
    if(d>width||t>depth)return;
    depth=t;
    c=mix(vec3(.011,.007,.004),vec3(.69,.36,.097),.54*sq(d/width)+.42*smoothstep(.94,1.,u));
}

vec3 pursuit(vec2 uv,float ph){
    vec3 ro=vec3(.79*sin(ph),-.51+.30*cos(ph),4.62);
    vec3 target=vec3(0.,.092+.033*sin(2.*ph-1.),0.);
    mat3 cam=cameraMatrix(ro,target,.098+BANK*cos(ph));
    vec3 rd=normalize(cam*vec3(uv,FOCAL));
    vec3 c=grove((ro+rd*((-3.-ro.z)/rd.z)).xy*.65);
    float depth=100.;
    for(int s=-1;s<=1;s+=2){
        wing(ro,rd,float(s),false,ph*2.-1.,c,depth);
        wing(ro,rd,float(s),true,ph*2.-1.,c,depth);
        antenna(ro,rd,float(s),ph,c,depth);
        body(ro,rd,vec3(.049*float(s),.252,.045),vec3(.031,.043,.037),c,depth);
    }
    body(ro,rd,vec3(0,.242,.039),vec3(.062,.056,.061),c,depth);
    body(ro,rd,vec3(0,.082,.04),vec3(.086,.172,.10),c,depth);
    body(ro,rd,vec3(0,-.245,0),vec3(.057,.25,.054),c,depth);
    return tonemapACES(c*1.18/(1.+.18*dot(uv,uv)));
}

void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0.);
    for(int i=0;i<AA*AA;i++){
        vec2 jitter=(vec2(i%AA,i/AA)+.5)/float(AA)-.5;
        vec2 uv=(2.*(fragCoord+jitter)-iResolution.xy)/iResolution.y;
        c+=pursuit(uv,TAU*fract(iTime/3.))/float(AA*AA);
    }
    fragColor=vec4(linearToSrgb(c),1.);
}
