// Soundcheck — a zebra humbucker. One unit = string spacing.
// @render time=0.77
#define AA 4 // samples per axis at gallery resolution
const float aperture=.093;
const float focusDistance=13.35;
const float cycle=6.283185307;
float phase;
mat2 spin2(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}
float rectD(vec2 p,vec2 b,float r){return sdBox(p,b-r)-r;}
float solid(float a,float z,float fillet){
    vec2 d=vec2(a,z)+fillet;
    return min(max(d.x,d.y),0.0)+length(max(d,0.0))-fillet;
}
vec2 closerPart(vec2 a,float d,float id){return d<a.x?vec2(d,id):a;}
vec2 pole(vec2 p){return p-vec2(clamp(floor(p.x),-3.0,2.0)+.5,(p.y<0.?-.705:.705));}
vec2 map(vec3 p){
    vec2 u=p.xy;
    float hole=rectD(u,vec2(3.51,1.51),.39);
    vec2 h=vec2(max(p.z,-hole),1);
    float rim=max(rectD(u,vec2(4.32,1.91),.23),-hole);
    h=closerPart(h,solid(rim,abs(p.z-.15)-.17,.065),2.);
    h=closerPart(h,max(hole,p.z-.17),3.);
    // Recessed corner fasteners with a raised countersink lip.
    vec2 seat=abs(u)-vec2(4.01,1.59);
    float rad=length(seat);
    h.x=max(h.x,.16-rad);
    float head=solid(rad-.149,p.z-.345+.87*rad*rad,.013);
    vec2 cut=spin2(.57+sign(p.x)*1.48)*seat;
    h=closerPart(h,max(head,min(.021-abs(cut.x),p.z-.292)),9.);
    h=closerPart(h,max(rad-.18,p.z-.249),3.);
    vec2 q=pole(u);
    float r=length(q);
    float bob=rectD(vec2(u.x,abs(u.y)-.705),vec2(3.40,.695),.62);
    // Mould tooling holes, blind with a radiused opening.
    float bore=length(abs(u)-vec2(1.,.705));
    float shell=solid(max(bob,.253-r),p.z-.65,.045);
    shell=max(shell,.058-bore+.005*smoothstep(.638,.65,p.z));
    h=closerPart(h,shell,p.y>0.?4.:5.);
    h=closerPart(h,max(bore-.07,p.z-.54),3.);
    float cap=solid(r-.242,p.z-.716+(p.y>0.?.095:.76)*r*r,.034);
    if(p.y<0.){
        vec2 s=spin2(7.42*floor(p.x)+.4)*q;
        // A narrow chamfer along the slot catches the lamp.
        float slot=.031-abs(s.y)+.27*(p.z-.682);
        cap=max(max(cap,slot),.69*(cap+slot)+.005);
        cap=max(cap,p.z-.716);
        cap=min(cap,solid(r-.242,p.z-.637,.012));
    }
    h=closerPart(h,cap,6.);
    vec2 b=spin2(.45+sign(p.x)*.62)*(u-vec2((p.x<0.?-3.91:3.91),0.));
    float screw=solid(length(b)-.209,p.z-.424+.9*dot(b,b),.033);
    screw=max(screw,min(.035-min(abs(b.x),abs(b.y)),p.z-.35));
    return closerPart(h,screw,7.);
}
float stringX(float i,float y){
    float a=phase-i*.63;
    // Stroboscopic slow motion. Stagger the release and the sympathetic mode.
    float env=pow(.5+.5*cos(a),5.);
    return i-2.5+(.095-.009*i)*env*(sin(5.*a)+.21*sin(10.*a+.6))*cos(.11*y);
}
float gauge(float i){return .064-.009*i;}
float wire(vec3 p){
    float i=clamp(floor(p.x+3.),0.,5.);
    return length(vec2(p.x-stringX(i,p.y),p.z-1.06))-gauge(i);
}
float scene(vec3 p){return min(map(p).x,wire(p));}
vec3 normAt(vec3 p){
    vec2 e=vec2(.002,0);
    return normalize(vec3(scene(p+e.xyy)-scene(p-e.xyy),scene(p+e.yxy)-scene(p-e.yxy),scene(p+e.yyx)-scene(p-e.yyx))+vec3(0,0,1e-7));
}
// Integrate a strip light's angular width against the projected string.
float visibility(vec3 p,vec3 l,float width){
    float w=1.;
    if(p.z<.91){
        float t=(1.06-p.z)/l.z;
        vec2 q=p.xy+l.xy*t;
        float i=clamp(floor(q.x+3.),0.,5.);
        float size=width*t;
        for(int j=-1;j<=1;j++){
            float k=i+float(j);
            if(k<0.||k>5.) continue;
            float dx=q.x-stringX(k,q.y);
            float r=gauge(k)*length(vec2(1.,l.x/l.z));
            w-=smoothstep(-size,size,dx+r)-smoothstep(-size,size,dx-r);
        }
        w=max(w,0.);
    }
    float t=.009,s=1.;
    for(int i=0;i<42;i++){
        vec3 b=p+t*l;
        if(b.z>.72) break;
        float d=map(b).x;
        s=min(s,d/(width*t));
        if(s<.01) return 0.;
        t+=max(.91*d,.006);
    }
    return w*smoothstep(0.,1.,s);
}
vec3 film(vec2 uv,vec2 lens){
    vec3 eye=vec3(5.4+.28*sin(phase),-8.8,9.5);
    vec3 f=normalize(vec3(0,0,.025)-eye),x=normalize(cross(f,vec3(0,0,1)));
    uv=spin2(-.119)*uv;
    vec3 offset=aperture*(x*lens.x+cross(x,f)*lens.y);
    vec3 v=-normalize(f*4.20+uv.x*x+uv.y*cross(x,f)-offset*(4.20/focusDistance));
    eye+=offset;
    vec3 p=eye-v*((eye.z-1.14)/v.z);
    for(int j=0;j<100;j++){
        float d=scene(p);
        if(d<.0006)break;
        p-=v*(.91*d);
    }
    vec3 n=normAt(p);
    float id=wire(p)<map(p).x?8.:map(p).y;
    vec2 u=p.xy;
    // Curly maple: long pores run through flame bands across the grain.
    vec2 wood=vec2(abs(u.x),u.y);
    float wave=valueNoise(wood*vec2(1.5,.6));
    float fiber=wood.x+.09*wave+.026*valueNoise(wood*vec2(6,1));
    float grain=valueNoise(vec2(86.*fiber,u.y*3.));
    float flame=valueNoise(vec2(wood.x*.54,wood.y*4.1+wave*1.35));
    float stain=smoothstep(.8,5.9,wood.x+.38*wave+.1*u.y);
    vec3 a=mix(vec3(.65,.20,.032),vec3(.085,.011,.009),stain);
    a*=.15+.25*grain+.79*flame+.17*valueNoise(vec2(fiber*31.,u.y));
    float r=.315,m=0.;

    float pore=valueNoise(110.*u);
    float rub=valueNoise(u*vec2(5.,3.));
    float speck=valueNoise(45.*u);
    if(id==2.){
        a=vec3(.057,.042,.036);
        r=.365;
    }
    if(id==3.)a=vec3(.009,.007,.006);
    if(id==4.)a=vec3(.68,.485,.272)*(.89+.13*rub);
    if(id==5.)a=vec3(.027,.026,.029);
    // Hairline pick arcs centred beyond the bass side of the ring.
    float arc=length(u-vec2(-8.,6.));
    float scuff=smoothstep(.77,.99,valueNoise(vec2(arc*64.,u.y*3.7)));
    float scuff2=smoothstep(.82,.99,valueNoise(spin2(-.65)*u*vec2(81.,4.)));
    float scratch=(scuff+.55*scuff2)*smoothstep(.32,.8,rub);
    scratch*=id==1.?.13:id==2.?.34:.52;
    if(id<6.){
        r+=.045*(pore-.5)+.076*(rub-.5)+.24*scratch;
        a+=vec3(.075,.065,.05)*scratch;
        n=normalize(n+vec3(.009*(speck-.5)+scratch*.1,.01*(pore-.5),0));
    }else{
        // Cold nickel slugs, warmer plated screws, continuous winding.
        a=vec3(.56,.55,.52);
        m=1.;
        r=.26;
        if(id!=8.){
            vec2 q=pole(u);
            if(id==7.) q=abs(u)-vec2(3.91,0.);
            if(id==9.) q=abs(u)-vec2(4.01,1.59);
            float rings=valueNoise(vec2(94.*length(q),floor(u.x)+3.));
            float oxide=smoothstep(.55,.94,.36*pore+.32*rub+.32*speck);
            if(u.y<0.||id!=6.)a=vec3(.68,.36,.105);
            a*=1.-.42*oxide;
            r=.206+.14*rings+.235*oxide;
            n=normalize(n+vec3(q/(length(q)+.001)*.097*(rings-.5)+.047*(pore-.5),0));
        }else{
            float i=clamp(floor(u.x+3.),0.,5.);
            if(i<3.){
                float th=cycle*p.y/(.036-.003*i)+atan(n.x,n.z);
                float resolved=smoothstep(.40,1.,iResolution.y/540.);
                n=normalize(n+vec3(0,.37*sin(th)*resolved,0));
                a*=.76+.23*cos(th)*resolved;
                r=.37;
            }else{
                // Broaden the unresolved reflection on the plain steel strings.
                r=.35+.085*clamp(540./iResolution.y-0.5,0.,1.);
            }
        }
    }
    // Moving inspection lamp and a quieter blue strip on the right.
    vec3 l=normalize(vec3(-1.12+.77*cos(phase),.69+.24*sin(phase),.81));
    float shadow=visibility(p+.004*n,l,.215);
    float ao=clamp(.03+map(p+.052*n).x*6.1+map(p+.18*n).x*1.85+map(p+.49*n).x*.73,.08,1.);
    if(id==8.)ao=1.;
    float beam=exp(-.065*pow(abs(u.x-1.95*cos(phase)+u.y*.63),2.)-.085*u.y*u.y);
    vec3 c=shadePBR(n,v,l,a,r,m)*vec3(2.65,2.17,1.78)*shadow*(.24+beam);
    vec3 b=normalize(vec3(.97,.75,.49));
    c+=shadePBR(n,v,b,a,r,m)*vec3(.66,.93,1.49)*visibility(p+.004*n,b,.21);
    vec3 refl=reflect(-v,n);
    vec2 h=refl.xy+.082*u;
    float strip=smoothstep(.04,.24,.29-abs(h.x+.56+.1*h.y))*smoothstep(.03,.4,h.y);
    float cool=smoothstep(.53,.76,h.x-.22*h.y);
    vec3 room=vec3(.055,.064,.08)+vec3(2.7,2.48,2.31)*strip+vec3(.74,1.32,2.)*cool;
    room+=vec3(1.9,.86,.31)*smoothstep(.78,.98,-refl.y);
    c*=mix(.36,1.,ao);
    c+=ao*(vec3(.095,.076,.064)*a*(1.-m)+envBRDFApprox(mix(vec3(.04),a,m),max(dot(n,v),0.),r)*room);
    return tonemapAgXPunchy(c*exp(-.24*dot(uv,uv)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=cycle*fract(iTime/3.);
    vec3 color=vec3(0.);
    // Additional coverage samples for the subpixel steel strings in thumbnails.
    int count=iResolution.y<400.?AA+3:AA;
    for(int i=0;i<count;i++)for(int j=0;j<count;j++){
        vec2 pt=fragCoord+(vec2(i,j)+.5)/float(count)-.5;
        float k=float(i*count+j);
        vec2 lens=spin2(2.399963*k)*vec2(sqrt((k+.5)/float(count*count)),0);
        color+=film((2.*pt-iResolution.xy)/iResolution.y,lens);
    }
    fragColor=vec4(linearToSrgb(color/float(count*count))+ditherTPDF(fragCoord,0),1.);
}
