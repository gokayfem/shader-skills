// Peacock | The train
// @render time=0.48
const float span=3.65;
const float sway=.145;
const float roll=.54;

float bell(float x){return exp(-x*x);}
float inside(float x,float r,float w){return 1.-smoothstep(r-w,r+w,x);}

// Defocused canopy, a few bright openings between leaves.
vec3 field(vec2 p) {
    vec3 c=vec3(.001,.003,.009);
    for(int i=0;i<44;i++){
        vec2 h=hash22(vec2(i,7));
        vec2 q=p-(h-.5)*vec2(4.7,2.8);
        float a=hash12(vec2(i,3));
        float r=.06+.29*a;
        float k=length(q)/r;
        c+=mix(vec3(.002,.037,.033),vec3(.126,.057,.012),smoothstep(.56,1.,h.y))*
           (.5*bell(k)+.5*inside(k,1.,.13+.5*a)*(.4+.6*k))*a;
    }
    // A distant vane, resolved only as a wash of green and copper.
    float distanceToStem=p.y+.62*p.x+.57;
    c+=vec3(.014,.025,.008)*bell(distanceToStem*2.)*(1.+.45*sin(p.x*6.+p.y*4.));
    c+=vec3(.056,.026,.004)*bell(distanceToStem*9.);
    return c*.65;
}

// Structural colour bands broken into small groups of barbules.
vec3 pigment(float u,float v,float shift,float h){
    float d=length(vec2((u-.48)*.86,v*(1.+.15*(u-.48))))+.012*(h-.5);
    float heart=length(vec2((u-.48)*1.13+.113*bell(v*12.),v));
    vec3 jade=mix(vec3(.003,.21,.179),vec3(.34,.39,.034),shift);
    vec3 blue=mix(vec3(.006,.118,1.2),vec3(.002,1.05,1.65),shift);
    vec3 c=jade;
    c=mix(c,vec3(.013,.051,.034),inside(d,.593,.04));
    c=mix(c,jade*1.5,inside(d,.554,.016));
    c=mix(c,vec3(.12,.029,.008),inside(d,.527,.018));
    c=mix(c,mix(vec3(.77,.224,.026),vec3(1.48,.88,.165),shift),inside(d,.492,.044));
    c=mix(c,vec3(.013,.132,.083),inside(d,.396,.029));
    c=mix(c,blue,inside(d,.357,.025));
    c=mix(c,vec3(.008,.026,.22),inside(heart,.246,.026));
    return mix(c,vec3(.003,.002,.02),inside(heart,.21,.016));
}

vec3 plume(vec2 p,float t,float px,vec3 bg){
    vec3 axis=vec3(cos(.235),sin(.235),0);
    mat3 f=foliageWindFrame(axis,vec3(-axis.y,axis.x,0));
    vec3 root=-2.15*axis-vec3(0,.105,0);
    vec2 pose=vec2(sway*(sin(t)+.19*sin(2.*t-.55)),roll*cos(t-.34));
    float compression=.042*(1.-cos(t));
    // Orthographic scan across a deformed station. Recover its projected width
    // from a second point on the same cross section.
    float axial=dot(vec3(p,0)-root,axis);
    float z=axial>0. ? axial/(1.-.42*compression) : axial;
    float u=z-2.15;
    if(u>1.6)return bg;
    vec3 rest=root+axis*z+f[1]*(.081*sin(z*1.85));
    vec3 center=foliageDeformPoint(rest,root,f,span,pose,compression);
    vec3 rim=foliageDeformPoint(rest+f[1],root,f,span,pose,compression);
    float y=dot(vec3(p,0)-center,f[1])/dot(rim-center,f[1]);
    float v=abs(y);
    if(v>1.24)return bg;
    float side=sign(y);
    float tilt=center.z-rim.z;
    float fringe=smoothstep(.43,.9,v);
    float lift=sin(5.*u+side*2.+2.*t)*fringe;
    // A fan of curves that closes around the eye. Progressively loosen
    // the low barbs as they separate from their neighbours.
    float delta=.96-u;
    float arc=.84+.5*(delta+sqrt(delta*delta+.09));
    float slope=.5*(1.+delta/sqrt(delta*delta+.09));
    float baseV=sqrt(v*v+(.0016+.026*smoothstep(.8,1.48,u))*smoothstep(-.14,.22,u));
    float b=u-.42*baseV-1.41*v*v/arc;
    float loose=smoothstep(.43,1.06,v+.28*max(0.,-b));
    b+=.033*sin(8.*v+2.*u+side)*v+.042*lift;
    b+=loose*(.027*sin(9.*b+side*3.+v*6.+.5*sin(t))+.012*sin(18.*b+side+7.*v));
    float row=38.*b+.49*sin(23.*b+2.*y*(1.-smoothstep(.8,1.3,u)))+.09*sin(v*22.+13.*b);
    float d=length(vec2((u-.48)*.86,v));
    float open=smoothstep(.54,.85,d);
    float filterWidth=px*38.*length(vec2(1.-slope*1.41*v*v/(arc*arc),.42+2.82*v/arc));
    float phase=tilt*3.6+2.9*y+1.5*u+.44*sin(6.*v+u*4.);
    vec3 col=bg;
    // Adjacent barbs can flex over each other at the free tips.
    for(int j=-1;j<=1;j++){
        float strand=floor(row)+float(j);
        float id=strand+step(0.,y)*311.*(1.-step(37.,strand));
        vec2 seed=hash22(vec2(id,31));
        float h=seed.x;
        float tip=min(1.37+.165*seed.y-1.02*v*v-u,.71+.37*h-v);
        float taper=smoothstep(0.,.17,tip)*inside(b,1.195,.079);
        float wander=(.19+.44*loose)*sin(9.*v+seed.y*32.+.46*sin(2.*t+6.*h));
        float x=fract(row)-.5-float(j)+open*wander*smoothstep(0.,.66,v);
        float width=mix(.55,.075+.106*h,open)*taper;
        float blur=clamp(.43*filterWidth+.14*open*inside(u,-.86,.78),.035,.53);
        float a=inside(abs(x),width,blur)*min(1.,width/blur);
        if(a<.001)continue;
        float streak=v*(73.+24.*seed.y)+h*20.-abs(x)*.81;
        float teeth=.5+.5*cos(TAU*streak);
        float fleck=hash12(vec2(id,floor(streak)));
        float phi=phase+.9*(h-.5)+.19*sin(21.*v+seed.y*31.);
        float shift=.5+.48*cos(phi+.7);
        float light=.21+1.06*bell(phi-.71)+1.5*bell(1.64*(phi+2.1));
        float sparkle=bell(4.*(sin(phi+.7*fleck)+.38*x));
        vec3 fiber=pigment(u,v,shift,h)*light*(.42+1.09*h);
        fiber*=.32+.67*teeth+.68*fleck;
        fiber+=sparkle*teeth*fleck*vec3(.018,.046,.063);
        fiber*=.27+.91*bell((x+.088)*3.9);
        fiber+=vec3(.91,.76,.47)*bell((x+.052)*16.)*(.014+.16*sparkle);
        fiber*=1.-.79*bell(v*46.)*inside(u,-.08,.23);
        col=mix(col,fiber,a);
    }
    col*=1.-.52*bell((y+.019)*49.)*inside(u,-.24,.39);
    float shaft=clamp((.12-u)*.009,0.,.024);
    float q=y/max(shaft,.0001);
    vec3 bone=vec3(.47,.26,.068)*(.14+.86*bell((q-.28)*1.9))+
        vec3(1.,.85,.57)*bell((q-.37)*6.);
    return mix(col,bone,inside(v,shaft,px)*smoothstep(0.,.002,shaft));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0);
    float px=2.29/iResolution.y;
    vec2 p=(fragCoord-.5*iResolution.xy)*px;
    vec3 bg=field(p);
    for(int i=0;i<16;i++){
        // Focus at the ocellus, a wider reconstruction footprint near the quill.
        float coc=1.+2.6*inside(p.x,-1.35,.87);
        vec2 q=p+px*coc*((vec2(i%4,i/4)-1.5)/4.);
        c+=plume(q,TAU*mod(iTime,3.)/3.,px,bg)/16.;
    }
    c*=1.55/(1.+.23*dot(p,p));
    fragColor=vec4(linearToSrgb(c/(1.+.78*c)),1);
}
