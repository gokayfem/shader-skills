// After rain | macro study of a peacock train
// @render time=0.4
const float cycle = 6.2831853;
const float density = 61.;
float sq(float a){return a*a;}
float bell(float a){return exp(-a*a);}
vec2 orient(vec2 v,float a){return mat2(cos(a),sin(a),-sin(a),cos(a))*v;}
vec3 pigment(vec2 p,float jitter,float view){
    vec2 q=p*vec2(1.065,0.91);
    float r=length(q)+jitter;
    float heart=length(vec2(q.x,q.y+.045-.112*bell(q.x*12.)))+jitter;
    vec3 c=mix(vec3(.007,.004,.034),vec3(.022,.014,.10),smoothstep(.16,.265,heart));
    c=mix(c,mix(vec3(.017,.052,.36),vec3(.008,.195,.56),view),smoothstep(.25,.27,heart));
    c=mix(c,vec3(.018,.38,.36),smoothstep(.29,.39,r));
    c=mix(c,vec3(.009,.056,.04),smoothstep(.382,.41,r));
    c=mix(c,vec3(.36,.108,.018),smoothstep(.415,.46,r));
    c=mix(c,mix(vec3(.61,.32,.055),vec3(.52,.52,.076),view),smoothstep(.48,.545,r));
    c=mix(c,vec3(.095,.26,.039),smoothstep(.54,.60,r));
    c=mix(c,vec3(.008,.12,.077),smoothstep(.61,.67,r));
    c=mix(c,mix(vec3(.24,.14,.025),vec3(.015,.26,.175),view),smoothstep(.67,.73,r));
    return c;
}
// Soft neighboring plumage, outside the plane of focus
vec3 ground(vec2 p,float t){
    vec3 bg=vec3(.009,.025,.024);
    for(int i=0;i<3;i++){
        float k=float(i);
        vec2 q=orient(p-vec2(-1.65+1.66*k,.69-.99*k),.78+.46*k);
        q.x+=.022*sin(t+k)-.16*q.y*q.y;
        float bands=.53+.21*sin(53.*q.x+sin(34.*q.x))+.17*sin(39.*q.x+3.*q.y);
        float r=length(q);
        vec3 hue=mix(vec3(.014,.045,.14),vec3(.29,.19,.039),smoothstep(.28,.57,r));
        hue=mix(hue,vec3(.021,.112,.11),smoothstep(.52,.77,r));
        bg=mix(bg,hue*(.14+.29*bands)*(.72+.32*sin(4.*q.x+k)),1.-smoothstep(.48,1.3,abs(q.x)));
    }
    // Defocused sunlit points beyond the rear vanes.
    for (int j=0;j<24;j++){
        vec3 b=uintToUnit(pcg3d(uvec3(j,77,41)));
        vec2 delta=p-(b.xy-.5)*vec2(3.9,2.2);
        float r=length(delta)/(.026+.15*b.z);
        bg+=vec3(.96,.75,.4)*(.016+.09*b.x)*(1.-smoothstep(.64,1.25,r))*(.75+.24*sin(t+float(j)));
    }
    return bg;
}
vec3 train(vec2 uv,float t,float px){
    vec3 col=ground(uv,t);
    vec2 p=1.085*orient(uv-vec2(.155,-.026),.98+.028*sin(t));
    px*=1.085;
    p.x-=.054*sin(t-1.37*p.y)+.036*p.y*p.y;
    // Dew in material coordinates. Bend the lookup ray through a spherical
    // cap before evaluating the individual barbules below it.
    vec3 spots[7]=vec3[7](vec3(-.413,-.132,.088),vec3(-.402,-.288,.026),
        vec3(-.361,-.304,.012),vec3(.324,-.389,.052),vec3(.397,-.373,.016),
        vec3(.183,.337,.032),vec3(-.174,-.635,.019));
    vec3 reflection=vec3(0.);
    float transmission=1.;
    vec2 sun=vec2(-cos(.98),sin(.98))*.72+vec2(-.47,-.47);
    sun=normalize(sun+vec2(.1*sin(t),.04*cos(t)));
    for(int k=0;k<7;k++){
        vec3 drop=spots[k];
        vec2 local=(p-drop.xy)/drop.z;
        local.y*=1.05;
        float r=length(local);
        if(r>2.4)continue;
        float height=sqrt(max(0.,1.-r*r));
        float cover=1.-smoothstep(1.-px*.5/drop.z,1.+px*.5/drop.z,r);
        float shadow=length(local+.44*sun);
        transmission*=1.-.82*(1.-smoothstep(.65,1.32,shadow));
        transmission+=1.7*bell(length((local+sun*1.18)*vec2(6.,3.)));
        transmission=mix(transmission,.08+.9*height,cover);
        vec3 ray=refract(vec3(0.,0.,-1.),normalize(vec3(local,height)),.75);
        p+=cover*ray.xy*drop.z*(.38+.68*height);
        float shine=bell(length(local-sun*.48)*8.);
        float window=bell(length((local-sun*.55-vec2(.03,.17))*vec2(16.,6.)));
        float rim=bell((r-.93)*21.);
        reflection+=cover*(vec3(1.,.95,.8)*(6.*shine+1.8*window)
            +vec3(.43,.68,.8)*(.32*rim+.1*bell((r-.71)*4.))*max(0.,dot(local,sun)+.35)
            +vec3(.92,.77,.46)*1.25*bell(length(local+sun*.71)*4.));
    }
    float x=abs(p.x), y=p.y;
    // Inverse growth coordinates. The root index increases outwards
    // and towards the calamus. Each side opens up towards its tip.
    float base=max(-y-.12,0.);
    float root=(sqrt(x*x+.000225)-.015)*(1.-.19*y)-.335*y+.14*base*base;
    root+=x*(.038*sin(4.*y+3.*x)+.018*sin(y*7.+2.*x+t));
    float spread=smoothstep(.60,.91,root);
    root+=spread*(.029*sin(4.*y+8.*x+.5*sin(t))+.009*sin(15.*x+4.*y));
    float s=root*density+32.;
    float aa=px*density*.58;
    for(int i=-2;i<=3;i++){
        float id=floor(s)+float(i);
        if(id<0.)continue;
        uvec3 h=pcg3d(uvec3(int(id),int(sign(p.x))+2,81));
        vec3 v=uintToUnit(h); // position, structural color, facet inclination
        float arc=y+.45*x;
        float d=s-id-.5-(v.x-.5)*.39-(.11+.68*spread)*sin(4.*arc+cycle*v.y+.28*sin(t-arc*4.));
        float f=(id-32.)/density;
        float gap=smoothstep(.56,.84,f);
        // Solve the approximate intersection of x=f+.335*y with
        // the tapered outer envelope, then fray the cut ends.
        float tip=(-.335*f+sqrt(max(.001,.83-1.05*f*f)))/1.15
                 +.125*(v.x-.5)+.026*sin(id*.43);
        tip+=.067*bell((f+.26)*11.);
        tip=mix(tip,1.19-1.08*f+1.16*(v.y-.5),gap);
        float w=(.53+.17*v.z)*(1.-(.27+.49*v.x)*gap)*smoothstep(0.,.15+.21*gap,tip-y);
        if(abs(d)>w+aa+.05||w<=0.)continue;
        float u=d/max(.02,w);
        float barb=arc*(54.+33.*v.x)+v.y*12.-abs(d)*(.86+.6*v.z)
                   +sin(arc*25.+v.z*cycle)*.51+.19*sin(94.*arc+v.x*cycle);
        float tooth=cos(cycle*barb)*(1.-smoothstep(.004,.011,px));
        float alpha=(1.-smoothstep(w-aa,w+aa,abs(d)+.048*tooth))*smoothstep(0.,aa,w);
        float tilt=.44*sin(t-p.y*1.7)+.75*p.x+.55*(v.z-.5)+.115*sin(10.*arc+v.x*8.);
        tilt+=gap*(.24*sin(11.*arc+6.*v.y)+.23*sin(18.*f+t));
        float glint=bell((u*.67+tilt+.095*tooth)*3.);
        // Overlapping pennules occlude the trailing edge. Their narrow
        // lobes sweep across the vane as its angle to the light changes.
        float shade=.72+.28*smoothstep(-1.,.1,u);
        float light=shade*(.36+1.52*bell(tilt*2.5)+1.48*glint);
        light*=.82+.31*v.x+.11*sin(arc*(18.+9.*v.z)+v.y*24.);
        light+=.75*bell((tilt+.04)*9.)*bell((u+.24)*6.);
        vec3 c=pigment(p,(v.y-.5)*.034+.005*tooth,.5+.5*sin(tilt*4.+v.y));
        c*=light*(.88+.12*tooth)*(.62+.38*bell(u*1.48));
        c+=vec3(.018,.024,.023)*bell((d+.06)*10.)*(.28+glint);
        col=mix(col,c,alpha);
    }
    float shaft=.021*clamp(-p.y-.27,0.,2.);
    col*=1.-.7*bell((p.x-shaft)/(.006+shaft))*smoothstep(.28,.5,-y);
    float crossSection=p.x/max(shaft,.001);
    float fibre=.94+.06*sin(19.*crossSection+sin(12.*y));
    vec3 keratin=vec3(.58,.39,.17)*fibre*(.14+.82*bell((crossSection+.32)*1.7)
        +.42*bell((crossSection+.58)*8.)+.22*bell((crossSection-.84)*12.));
    col=mix(col,keratin,(1.-smoothstep(shaft,shaft+px,x))*smoothstep(.26,.5,-p.y));
    return (col*transmission+reflection)*max(.13,1.-.16*dot(uv,uv));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float px=2./iResolution.y;
    vec3 c=vec3(0.);
    for(int j=0;j<4;j++){
        vec2 offset=vec2(.125,.375);
        offset=orient(offset,1.5707963*float(j));
        vec2 uv=(2.*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        c+=tonemapACES(train(uv,cycle*fract(iTime/3.),px)*1.24)*.25;
    }
    fragColor=vec4(linearToSrgb(c),1.);
}
