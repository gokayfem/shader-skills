// Rain court | eye of a peacock train
// @render time=0.25
const float SWEEP=.91;
const float DENSITY=58.0;
const float SCALE=1.18;
vec3 glint(vec3 n,vec3 l,float rough,vec3 tint){
    vec3 h=normalize(l+vec3(0,0,1));
    float nl=max(dot(n,l),0.0),nv=max(n.z,0.001);
    float a=rough*rough;
    float D=distributionGGX(clamp(dot(n,h),0.0,1.0),a);
    return PI*D*nl*visibilitySmithGGX(nv,nl,a)*fresnelSchlick(h.z,tint);
}
// Distant, out of focus train. Broader light at the top of frame.
vec3 backdrop(vec2 p,float t){
    vec2 a=mat2(.92,.39,-.39,.92)*p;
    float k=a.y+.14*sin(3.0*a.x+.06*sin(t))-.12*a.x;
    float b=valueNoise(vec2(a.x*2.0,k*12.0));
    float v=.18+.82*valueNoise(vec2(a.x,k*5.0+sin(t)*.05));
    vec3 c=mix(vec3(.006,.035,.039),vec3(.056,.084,.045),smoothstep(.3,1.,v));
    c*=v*(.18+b*b)*(.55+.38*sin(p.y*2.0+.15*cos(t)));
    for(int i=0;i<24;i++){
        vec2 h=hash22(vec2(i,19));
        vec2 d=p-(h-.5)*vec2(3.9,2.3)-.023*sin(t+h*4.);
        float radius=.038+.11*hash12(h*88.);
        c+=vec3(.96,.73,.34)*(.02+.11*h.y)*(1.-smoothstep(.5,1.12,length(d)/radius));
    }
    return c;
}
// Sessile caps are anchored in feather coordinates.
vec3 bead(vec2 p){
    vec3 hit=vec3(7.);
    for(int i=0;i<8;i++){
        vec3 b=vec3(-.48,.34,.128);
        if(i==1)b=vec3(-.72,.29,.055);
        if(i==2)b=vec3(-.41,.14,.029);
        if(i==3)b=vec3(.72,-.39,.077);
        if(i==4)b=vec3(.86,-.42,.027);
        if(i==5)b=vec3(-.91,-.21,.072);
        if(i==6)b=vec3(-.74,.43,.017);
        if(i==7)b=vec3(.19,.28,.034);
        vec2 d=(p-b.xy)/b.z;
        if(dot(d,d)<dot(hit.xy,hit.xy))hit=vec3(d,b.z);
    }
    return hit;
}
vec3 plume(vec2 uv,float t){
    vec2 p=mat2(.96,-.28,.28,.96)*uv*SCALE+vec2(.13,.055);
    p.y-=.048*p.x*p.x+.016*sin(t-1.5*p.x)*(p.x+2.);
    vec3 drop=bead(p);
    float rho=length(drop.xy);
    float height=sqrt(max(.0,1.-rho*rho));
    vec3 water=vec3(drop.xy,height);
    if(rho<1.){
        vec3 ray=refract(vec3(0,0,-1),water,.75);
        p.xy+=ray.xy*drop.z*(height+.31)/max(.3,-ray.z);
    }
    float x=p.x;
    p.y-=.009*sin(5.*x)+.002*sin(10.*x+.2*sin(t-x));
    float y=abs(p.y),s=p.y<0.?-1.:1.;
    vec3 l=normalize(vec3(SWEEP*sin(t),.24+.46*cos(t),1));
    vec3 rim=normalize(vec3(-.75,-1.3,.65));
    // Streamlines leave the quill and turn along the axis at the tip.
    vec2 delta=vec2(x+.22,y);
    float len=length(delta)+.001;
    float root=(len-delta.x)*.63+y*.96;
    vec2 grad=vec2(.63*(delta.x/len-1.),s*(.96+.63*y/len));
    float run=x+.794*root+.22;
    float group=valueNoise(vec2(root*8.,s*7.));
    float curl=valueNoise(vec2(root*17.,run*2.8+s*4.));
    float w=smoothstep(.0,.55,run);
    float u=root*DENSITY+w*smoothstep(.0,.14,root)*(1.35*group+.76*curl+.45*sin(9.*run+root*21.+.25*sin(t-run)));
    float id=floor(u);
    vec2 seed=hash22(vec2(id,s));
    float f=fract(u)-.5;
    float strand=valueNoise(vec2(id*3.+s,run*9.));
    float split=smoothstep(.57,.96,group)*smoothstep(.78,1.63,root)*w;
    float tip=1.57-.25*root+.32*(seed.x-.5)+.54*(group-.5);
    float extent=min(tip-x,.99+.085*seed.y+.27*group-y);
    float taper=smoothstep(-.025,.23,extent);
    float width=(.42+.1*seed.x)*(.96-.64*split)*sqrt(taper);
    float mask=(1.-smoothstep(width-.12,width+.11,abs(f)))*smoothstep(-.03,.025,extent);
    vec2 q=(p-vec2(.405,.01))*vec2(1.24,1.62);
    q.x+=.13*q.y*q.y;
    float grain=(seed.x-.5)*.066+(strand-.5)*.054+.024*sin(12.*x+q.y*4.);
    float r=length(q)+grain;
    float pupil=length(q+vec2(.23*exp(-54.*y*y)-.04,0))+grain*.55;
    float hue=.5+.5*sin(4.*dot(l,vec3(.7,.28,.1))+4.*r+seed.y);
    vec3 tint=vec3(.007,.003,.027);
    tint=mix(tint,mix(vec3(.008,.045,.48),vec3(.018,.19,.83),hue),smoothstep(.36,.39,pupil));
    tint=mix(tint,mix(vec3(.012,.36,.68),vec3(.015,.71,.48),hue),smoothstep(.50,.61,r));
    tint=mix(tint,vec3(.021,.11,.08),smoothstep(.67,.71,r));
    tint=mix(tint,vec3(.51,.20,.032),smoothstep(.708,.75,r));
    tint=mix(tint,vec3(.85,.49,.105),smoothstep(.83,.94,r));
    tint=mix(tint,vec3(.12,.054,.014),smoothstep(.92,.99,r));
    tint=mix(tint,mix(vec3(.012,.19,.15),vec3(.22,.35,.047),hue),smoothstep(.995,1.12,r));
    // Oblique rows of barbules on either side of the central ridge
    float rib=.5+.5*sin(280.*run-6.*abs(f)+seed.y*31.+strand*9.);
    float ridge=1.-smoothstep(.04,.17,abs(f+.07));
    tint*=.32+.58*seed.y+.46*strand+.45*rib+.23*ridge;
    float rough=.33+.12*seed.y+.085*strand-.101*smoothstep(.37,.51,pupil);
    vec2 slope=vec2(.38*(x-.28),p.y*.74+.12*s*(1.-smoothstep(-.5,.28,x)));
    slope+=normalize(grad)*(.53*f+.22*(seed.x-.5)+.23*(strand-.5));
    slope+=.12*sin(13.*root+2.*y)+.062*sin(t-x)+.089*rib-.06*ridge;
    vec3 n=normalize(vec3(slope,1));
    vec3 c=tint*.155+glint(n,l,rough,tint)*.39+glint(n,rim,rough,tint)*1.24;
    float shaft=.021*max(.0,-x-.12);
    c*=mix(1.,.34+.66*smoothstep(shaft,shaft+.037,y),smoothstep(.0,.003,shaft));
    if(y<shaft){
        float b=p.y/shaft;
        n=vec3(0,b,sqrt(max(.0,1.-b*b)));
        c=vec3(.26,.118,.034)*(.23+max(dot(n,l),.0))*(.81+.18*sin(29.*b+x))+glint(n,l,.32,vec3(.08));
        mask=1.;
    }
    vec3 bg=backdrop(uv,t);
    float cover=smoothstep(-.2,.17,extent)*(1.-split);
    c=mix(mix(bg,tint*.061,cover),c,mask);
    vec2 shadow=drop.xy+.49*l.xy;
    c*=.41+.59*smoothstep(.65,1.42,length(shadow));
    c*=.56+.44*smoothstep(.97,1.105,rho);
    if(rho<1.){
        float F=.021+.979*pow(1.-height,5.);
        vec3 reflected=reflect(vec3(0,0,-1),water);
        float sky=smoothstep(.03,.74,reflected.y);
        float caustic=exp(-7.*dot(shadow,shadow));
        c=c*(1.-F)*(.85+6.8*caustic)+F*mix(vec3(.03,.055,.062),vec3(.75,1.27,1.72),sky);
        c+=glint(water,l,.238,vec3(.021))*3.2+glint(water,rim,.25,vec3(.021));
    }
    return c;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 col=vec3(0);
    for(int j=0;j<9;j++){
        vec2 off=(vec2(j%3,j/3)-1.)/3.;
        vec2 uv=(2.0*(fragCoord+off)-iResolution.xy)/iResolution.y;
        col+=tonemapAgX(plume(uv,2.0*PI*fract(iTime/3.0)))/9.;
    }
    fragColor=vec4(linearToSrgb(col),1);
}
