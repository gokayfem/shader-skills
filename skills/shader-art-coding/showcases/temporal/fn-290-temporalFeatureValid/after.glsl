// Courtship | Indian peafowl
// @render time=0.25
#define DEBUG_MODE 0
// 4 bypasses the ID gate, 5 shows rejected samples in white.
const float lag=.16;
float bell(float x){return exp(-x*x);}
// Defocused fan behind the focal plume.
vec3 grove(vec2 p){
    vec3 c=vec3(.002,.005,.006);
    for(int i=0;i<3;i++){
        float j=float(i)-1.;
        vec2 q=p-vec2(j*1.67-.51,j*.25+.49);
        q.y+=.5*q.x;
        float d=length(q*vec2(1.48,1.));
        float strands=.3+.7*valueNoise(vec2(11.*(q.y-q.x*q.x),q.x*2.));
        c+=strands*(vec3(.004,.084,.061)*bell(d-1.)+
            vec3(.29,.112,.016)*bell((d-.64)*6.)+vec3(.0,.143,.27)*bell((d-.41)*7.));
    }
    for(int i=0;i<37;i++){
        vec2 k=hash22(vec2(float(i),13.));
        float d=length(p-(k-.5)*vec2(4.,2.4));
        float r=.026+.118*hash12(k*112.);
        c+=vec3(.6,.39,.14)*(1.-smoothstep(.65*r,1.55*r,d))*k.y*k.y*k.y;
    }
    return c*(.05+.44*valueNoise(2.*p));
}
vec2 localUV(vec2 p,float t){
    float a=.99+.048*sin(t);
    vec2 u=mat2(cos(a),sin(a),-sin(a),cos(a))*(p-vec2(.21+.056*sin(t),.045-.07*sin(t)));
    u.x-=.073*u.y*u.y+.021*sin(3.*u.y-t);
    return u*.93;
}
vec4 plume(vec2 u,float t,vec3 bg){
    float x=abs(u.x),y=u.y;
    float s=sign(u.x);
    float freeEnd=smoothstep(.55,1.,length(u));
    float bow=sqrt(x*x+.009)-.095;
    float wave=sin(7.*u.x-4.*y-t);
    float root=y-bow*(.84-.37*y)-.77*x*x;
    root+=.024*wave*x+.018*sin(10.*root+4.*x)*x;
    float wind=sin(t+.7);
    float tilt=u.x+.29*y+.17*wind+.038*wave;
    // Rachis, polished crown, darker longitudinal flutes
    float width=.026*clamp((-y-.19)*1.11,0.,1.6);
    if(x<width){
        float z=u.x/width;
        float grain=valueNoise(vec2(z*14.,y*12.));
        vec3 bone=mix(vec3(.054,.02,.006),vec3(.77,.49,.19),smoothstep(.28,1.18,-y));
        return vec4(bone*(.08+.66*bell((z+.33)*1.8)+.22*grain)+vec3(.49,.42,.28)*bell((z+.43+.08*wind)*9.)*grain,1.);
    }
    // Displace the family of curves together. Individual vanes then lift away.
    float track=root*33.+s*.26;
    track+=(.39+1.12*freeEnd)*valueNoise(vec2(track*.16,3.*x));
    track+=.16*sin(17.*x+.32*track)+.52*freeEnd*sin(4.*x+.42*track+t);
    float n=floor(track);
    vec2 key=vec2(n,s);
    vec2 h=hash22(key);
    float f=fract(track)-.5;
    float finish=.79+.34*h.x-.014*max(n,0.)+.088*sin(n*.4);
    finish*=1.-smoothstep(21.,34.+s,n);
    float tip=smoothstep(finish-.22,finish,x);
    float w=mix(.498,.14+.24*h.y,freeEnd)*(1.-tip);
    if(abs(f)>=w||finish<=0.)return vec4(bg,0.);
    float z=f/w;
    // Paired rows of angled, hooked barbules with independent glints
    float along=x+.48*x*x+.16*x*x*x;
    float phase=along*(49.+14.*h.y)+.21*valueNoise(vec2(12.*along,n))-abs(f)*1.3+h.y;
    float cell=valueNoise(vec2(phase,n*9.));
    float row=.5+.5*cos(6.2831853*phase);
    float rib=bell((z+.09)*5.);
    float shine=valueNoise(vec2(21.*along,n*3.));
    float lift=.19*(h.y-.5)+.18*(shine-.5)+.09*(cell-.5);
    float view=tilt+lift+.064*z;
    float band=bell(view*4.)+.56*bell((view-.57)*7.);
    float ring=length(vec2(x*1.19*(1.+.34*y),y+.018))+.041*(h.x-.5)+.023*(cell-.5)+.008*sin(8.*u.x+4.*y);
    float heart=length(vec2((u.x-.023)*1.14,y-.041))+.19*bell(11.*x)*smoothstep(.01,.21,-y)+.027*lift;
    float zone=step(.307,heart)+step(.502,ring)+step(.659,ring);
    vec3 c=mix(vec3(.002,.002,.014),vec3(.008,.016,.091),smoothstep(.14,.32,heart));
    c=mix(c,mix(vec3(.009,.056,.49),vec3(.004,.52,.75),smoothstep(.26,.52,ring+.22*view)),smoothstep(.298,.318,heart));
    c=mix(c,vec3(.017,.52,.32),smoothstep(.442,.487,ring));
    c=mix(c,vec3(.26,.062,.012),smoothstep(.496,.511,ring));
    c=mix(c,vec3(.94,.47,.086),smoothstep(.521,.622,ring-.05*view));
    c=mix(c,vec3(.097,.14,.012),smoothstep(.637,.668,ring));
    c=mix(c,vec3(.018,.32,.155),smoothstep(.68,.745,ring));
    c=mix(c,mix(vec3(.16,.071,.013),vec3(.009,.213,.136),h.x),smoothstep(.79,.87,ring));
    float shadow=.29+.71*smoothstep(width,width+.046,x+.044*smoothstep(-.53,-.19,y));
    float light=(.085+2.9*band+.24*bell((view+.56)*6.))*(.39+h.y);
    float relief=(.32+.68*sqrt(max(0.,1.-z*z)))*(.33+.66*row+.53*cell);
    c*=light*shadow*relief;
    float enamel=smoothstep(.26,.46,heart);
    c=mix(c,vec3(.13,.069,.018)*light,.41*rib*enamel);
    c*=.62+.38*enamel;
    c+=mix(vec3(.013,.028,.088),vec3(.94,.84,.49),enamel)*bell((view-.088)*16.)*(.36*rib+.65*pow(row*cell,4.));
    c+=vec3(.39,.63,.7)*bell((z+.47)*6.)*(.024+.12*band)*shine*(.14+.86*enamel);
    return vec4(c,8.*(n+200.+step(0.,u.x)*500.)+zone);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float t=6.2831853*fract(iTime/3.);
    vec3 col=vec3(0.);
    vec3 bg=grove((2.*fragCoord-iResolution.xy)/iResolution.y);
    for(int i=0;i<4;i++)for(int j=0;j<4;j++){
        // A fixed stratified aperture keeps the eye in focus as the far vanes fall away.
        vec2 lens=(vec2(i,j)-1.5+.45*(hash22(vec2(i,j)+4.)-.5))/4.;
        vec2 center=(2.*fragCoord-iResolution.xy)/iResolution.y;
        float blur=1.+4.*smoothstep(.72,1.86,length(center-vec2(.19,.05)));
        vec2 p=center+2.*lens*blur/iResolution.y;
        vec4 a=plume(localUV(p,t),t,bg);
        vec4 b=plume(localUV(p,t-lag),t-lag,bg);
        bool ok=temporalFeatureValid(a.a,b.a);
        vec3 c=mix(a.rgb,b.rgb,ok?.24:0.);
#if DEBUG_MODE == 4
        c=mix(a.rgb,b.rgb,.24); // intentionally unguarded history
#elif DEBUG_MODE == 5
        c=vec3(ok?0.:1.);
#endif
        col+=tonemapAgXPunchy(c*1.13*(1.-.18*length(p)));
    }
    fragColor=vec4(linearToSrgb(col/16.)+ditherTPDF(fragCoord,0),1.);
}
