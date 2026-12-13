// Rain court | Indian peafowl train, a side light through leaves
// @render time=1.35
#define DEBUG_MODE 0 // 5 barbule resolution
const float lens=2.4;
const float pitch=0.016;
float bell(float x){return exp(-x*x);}
vec3 garden(vec2 p,float t){
    vec2 q=p+vec2(0.038*cos(t),0.015*sin(t));
    float v=fbm(q*1.54,3);
    vec3 c=mix(vec3(0.002,0.005,0.009),vec3(.074,.145,.106),v*v);
    for(int i=0;i<63;i++){
        vec2 h=hash22(vec2(i,74));
        float d=length(q-h*vec2(4,2.6)+vec2(2,1.3));
        float radius=.04+.14*hash12(h*99.);
        float glint=bell((h.x-.87)*6.)+.23*bell((h.y-.97)*10.);
        c+=vec3(1.0,.74,.38)*glint*h.y*h.y*.28*(1.0-smoothstep(radius*.6,radius*1.34,d))*.64;
    }
    // Broad out-of-focus vanes behind the specimen
    for(int j=0;j<3;j++){
        float s=float(j);
        float y=q.y+.34*s-.24*q.x+.34*q.x*q.x-.18;
        float b=.5+.5*cos(42.*y+2.*sin(8.*y+s));
        c=mix(c,vec3(.007,.016,.014)+vec3(.034,.063,.026)*b,.41*bell(3.*y));
    }
    return c;
}
vec3 eyespot(vec2 p,float hue,float speck){
    float notch=bell(p.x*11.)*(1.-smoothstep(-.28,-.08,p.y));
    float iris=length(vec2(p.x*(1.0-.35*p.y),p.y+.073))+.14*notch;
    float r=length(vec2(p.x*(1.0-.27*p.y),p.y*.891));
    vec3 black=vec3(.0016,.001,.009)+vec3(.006,.004,.065)*smoothstep(.11,.268,iris);
    vec3 blue=mix(vec3(.008,.037,.42),vec3(.001,.4,.64),smoothstep(.225,.36,iris+.04*hue));
    vec3 col=mix(black,blue,smoothstep(.228,.246,iris));
    col=mix(col,vec3(.008,.49,.29),smoothstep(.345,.413,iris+.04*hue));
    col*=1.-.86*bell((r-.438)*58.);
    col=mix(col,vec3(.38,.105,.021),smoothstep(.431,.455,r));
    col=mix(col,vec3(.89,.51,.094),smoothstep(.45,.541,r+.025*hue));
    col=mix(col,vec3(.095,.033,.009),smoothstep(.535,.553,r));
    col=mix(col,mix(vec3(.28,.37,.025),vec3(.016,.25,.105),hue),smoothstep(.556,.585,r));
    col=mix(col,mix(vec3(.18,.095,.018),vec3(.012,.211,.105),speck),smoothstep(.625,.82,r));
    return col;
}
vec3 plume(vec2 p,float z,float t,vec3 bg){
    float px=1.0/projectedErrorPx(1.0,z,lens,iResolution.y);
    p.x+=.075*p.y*p.y+.028*sin(p.y*3.+t);
    float x=abs(p.x), side=sign(p.x);
    float join=smoothstep(.0,.12,x);
    float r=length(p*vec2(1.,.89));
    float freeEdge=smoothstep(.565,.96,r);
    float bend=.32*x+.58*x*x;
    float root=p.y-bend;
    // The rachis disappears inside the pennaceous vane
    root+=.27*x*smoothstep(-.46,.21,p.y);
    root+=.022*sin(root*10.+x*3.+side)*x+.036*freeEdge*sin(root*7.+side+sin(t+4.*x))*x;
    root+=.009*(valueNoise(p*8.)-.5);
    float row=root/pitch;
    float grad=length(vec2(1.,.32+1.16*x));
    float footprint=px*grad/pitch;
    float detail=smoothstep(.78,1.45,projectedErrorPx(.0055,z,lens,iResolution.y));
    float outer=smoothstep(.52,.79,r);
    vec3 col=bg;
    for(int i=-1;i<=1;i++){
        float id=floor(row)+float(i);
        vec2 seed=vec2(id,side*41.);
        vec2 rnd=hash22(seed);
        float phase=rnd.y*24.;
        rnd=mix(hash22(vec2(id,0.)),rnd,join);
        float u=row-id-.5+(rnd.x-.5)*(.24+.97*outer);
        u+=outer*.29*sin(10.*x+phase+.55*sin(t+4.*x));
        float dist=abs(u);
        if(dist>1.52)continue;
        float len=.89-.19*id*pitch+.18*sin(id*.17+side)+.33*(rnd.y-.55);
        len*=sqrt(max(0.,1.-smoothstep(-.02,.99,id*pitch)));
        float fade=1.-smoothstep(len-.14,len,x);
        float flank=mix(.57,.102+.075*rnd.y,outer)*fade;
        // An out-of-focus filament retains its integrated width.
        float blur=smoothstep(.73,1.74,r);
        float aa=.54*footprint+blur*.48;
        float cover=clamp((flank+aa-dist)/(2.*aa),0.,1.)-clamp((-flank+aa-dist)/(2.*aa),0.,1.);
        cover*=1.-smoothstep(1.0,1.5,abs(row-id-.5));
        if(cover<=0.)continue;
        // Alternating hooks meet the next barb. Filter the corrugation
        // according to the transverse error of replacing it with a sheet.
        float along=x+.16*x*x;
        float grain=valueNoise(vec2(along*27.,id*5.));
        float shaft=valueNoise(vec2(along*6.,id*2.));
        float hook=6.2831853*(x/.012-.76*dist+.4*grain+rnd.x);
        float tooth=cos(hook)*detail;
        float wave=sin(6.*p.x-3.*p.y+1.07*sin(t)+.53*sin(7.*p.y+side*join));
        float normal=wave+.68*(shaft-.5)+.45*(rnd.y-.5)+.22*(grain-.5);
        float tint=clamp(.53+.42*normal+.32*(rnd.x-.5),0.,1.);
        vec2 sampleP=vec2(p.x,p.y-u*pitch*.58)+(.011*rnd+.009*grain-.010);
        vec3 pigment=eyespot(sampleP,tint,shaft);
        float key=bell(1.85*(normal-.27));
        float sparkle=bell(5.3*(normal+.32+.11*tooth));
        float relief=.32+.68*smoothstep(.0,.23,dist)+.58*bell((u-.055)*14.);
        relief=mix(relief,.92,outer*.84);
        float intensity=(.19+key*1.82+sparkle*.84)*(.45+1.1*grain)*(.54+.81*rnd.y);
        vec3 light=pigment*intensity*relief*(1.+.39*tooth);
        light+=vec3(.87,.88,.6)*(.018+.19*outer)*bell((u-.03)*13.)*key;
        light+=vec3(.74,.52,.26)*outer*pow(max(0.,-normal*.74),4.)*.21;
        // The raised rib occludes a narrow strip of the barb underneath.
        float shadow=bell((u-.20)*3.3)*outer*fade/(1.+4.*aa);
        col=mix(col*(1.-.63*shadow),light,cover);
    }
    float rad=.007+.015*smoothstep(.36,1.9,-p.y);
    float shaftMask=1.-smoothstep(-.68,-.37,p.y);
    float h=p.x/rad;
    col*=1.-.86*shaftMask*bell((h-.69)*.65);
    vec3 stem=mix(vec3(.086,.037,.012),vec3(.91,.59,.21),bell(1.54*(h+.38)));
    stem+=vec3(.94,.74,.36)*bell((h+.45)*7.);
    stem*=.78+.22*valueNoise(vec2(h*8.,p.y*22.));
    col=mix(col,stem,shaftMask*(1.-smoothstep(rad-px,rad+px,x)));
#if DEBUG_MODE == 5
    col=mix(vec3(.03,.09,.38),vec3(1.,.27,.035),detail)*(.2+col);
#endif
    return col;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float t=6.2831853*fract(iTime/3.);
    float z=3.1+.39*cos(t);
    float a=1.015+.042*sin(t);
    vec3 sum=vec3(0);
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 bg=garden(uv,t);
    for(int k=0;k<9;k++){
        vec2 jitter=vec2(mod(float(k),3.),floor(float(k)/3.))-1.;
        vec2 p=(uv+.67*jitter/iResolution.y-vec2(.31,.061))*z/lens;
        p=mat2(cos(a),sin(a),-sin(a),cos(a))*p;
        float defocus=smoothstep(.74,1.83,length(p));
        p+=jitter*defocus*.007;
        vec3 c=plume(p,z,t,bg);
        sum+=tonemapAgX(c*1.17*(max(.25,1.-.15*dot(uv,uv))));
    }
    fragColor=vec4(linearToSrgb(sum/9.)+ditherTPDF(fragCoord,0),1);
}
