// Moro | cut light
// @render time=0.15
const float bend=.38;
const float scatterPower=4.5;
const float turn=6.2831853;
mat2 spin2(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}

// Nearest juice sac, wall clearance and seed variation
vec4 sac(vec2 p){
    vec2 f=fract(p);
    float a=8.0,b=8.0,h=0.0,h2=0.0;
    vec2 offset=vec2(0);
    for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){
        vec2 id=vec2(i,j);
        vec2 seed=hash22(floor(p)+id);
        vec2 d=f-id-0.1-0.8*seed;
        float t=dot(d,d);
        if(t<a){b=a;h2=h;a=t;offset=d;h=seed.x;}
        else if(t<b){ b=t; h2=seed.x; }
    }
    float gap=sqrt(b)-sqrt(a);
    // Short diffusion length across adjacent vesicles.
    return vec4(offset,gap,mix(.5*(h+h2),h,smoothstep(0.0,.22,gap)));
}

// Air-water interface. A dark band of total reflection between the
// transmitted centre and the two reflections of the overhead strip.
vec3 pearl(vec3 c,vec2 d,float blur,vec3 glint){
    float r=length(d);
    float b=blur+.035;
    float cover=1.0-smoothstep(1.0-b,1.0+b,r);
    float rim=smoothstep(.47-b,.84+b,r);
    float edge=smoothstep(.82-b,.99+b,r);
    float key=length((d-vec2(-.36,.5))*vec2(1,1.35));
    float low=length((d-vec2(.28,-.61))*vec2(.73,1.6));
    vec3 glass=c*(.75-.71*rim)+glint*(.06+.43*edge+
        (4.0*exp(-key*key/(.041+b*b))+1.7*exp(-low*low/(.026+b*b)))/(1.0+25.0*b*b));
    return mix(c,glass,cover/(1.0+b));
}

// Projected streams wrap above and below the gate. Random phases are
// constant per stream, and lateral sway closes at the same time.
vec3 fizz(vec3 c,vec2 uv,float t,int layer){
    for(int i=0;i<92;i++){
        vec2 id=vec2(i,layer);
        vec2 seed=hash22(id+16.0);
        vec2 a=hash22(id+43.0);
        float rad=.005+.062*pow(a.x,5.0);
        if(layer==1)rad*=.55;
        float y=mod(seed.y*2.6+t/turn*2.6,2.6)-1.3;
        float x=3.8*(seed.x-.5)+.04*sin(t*2.0+6.0*a.y)+.05*y;
        vec2 d=(uv-vec2(x,y))/rad;
        if(dot(d,d)<6.0){
            float blur=layer==0?.13+.76*a.y:.055+.08*a.y;
            c=pearl(c,d,blur,vec3(.55,.9,1.0)*(.24+.75*a.y));
        }
    }
    return c;
}

vec3 slice(vec2 p,vec3 light,vec3 view,float bevel,float flux){
    vec3 fine=valueNoiseD(p*138.0);
    float grain=fine.x;
    float stain=fbm(p*5.0,4);
    float r=length(p)+0.047*stain+0.005*grain;
    vec2 q=p+vec2(.054,-.026)*(1.0-r);
    float theta=atan(q.y,q.x+float(dot(q,q)==0.0))+.088*sin(3.0*q.x+q.y)+.045*stain;
    float u=theta*11.0/turn;
    float sector=mod(floor(u),11.0);
    float angle=(sector+0.5)*turn/11.0;
    vec2 local=spin2(-angle)*q;
    float seam=length(q)*sin((0.5-abs(fract(u)-0.5))*turn/11.0);
    float radial=min(.896-r,length(q)-.056);
    // Ease segment corners back from the membrane.
    float dist=min(seam,radial)-.025*pow(max(0.0,1.0-abs(seam-radial)/.1),2.0)
        +.009*(grain-.5);
    float flesh=smoothstep(.004,.017,dist);
    float peel=smoothstep(.941,.973,r);
    vec2 tissue=local*vec2(12,29)+sector*13.0;
    tissue.y+=2.3*local.y*sin(local.x*6.0)+.47*valueNoise(p*15.0);
    vec4 cell=sac(tissue+.2*valueNoise(p*39.0));
    float wall=1.0-smoothstep(.0,.13,cell.z);
    float red=smoothstep(-.29,.29,stain+.29*(cell.w-.5)-.17*local.y+.08*p.x);
    vec3 pulp=mix(vec3(1,.226,.005),vec3(.245,.002,.008),red);
    pulp*=.78+.34*grain+.27*wall;
    vec3 pith=vec3(1,.71,.41)*(.48+.64*grain+.18*stain);
    float groove=1.0-smoothstep(.0,.005,abs(dist-.005));
    vec3 base=mix(mix(pith,vec3(.87,.115,.001),peel),pulp,flesh);
    // Optical thickness, independent of the geometric cut depth.
    float thick=mix(.815+.176*peel,.075+.56*cell.w+.20*wall+.12*red,flesh);
    vec2 slope=spin2(angle)*(cell.xy*vec2(.42,.79))*flesh+.048*fine.yz;
    vec3 n=normalize(vec3(slope+p*bevel,1));
    float tr=translucency(n,view,light,bend,scatterPower,thick);
    vec3 halfV=normalize(view+normalize(vec3(-.55,-.28,.78)));
    float spec=pow(max(dot(n,halfV),0.0),226.0);
    float sheen=pow(max(dot(n,normalize(vec3(.25,-.15,1))),0.0),65.0);
    vec3 c=base*(mix(.29+.19*p.y,.034,flesh)+flux*tr)*(1.0-.62*groove);
    c+=vec3(.72,.86,1)*(.035+.91*flesh)*(2.35*spec+.088*sheen);
    // Torn, recessed navel and broken filaments within the albedo.
    float pit=length(q)+.012*sin(theta*7.0)+.014*grain;
    c*=.12+.88*smoothstep(.022,.057,pit);
    float fiber=valueNoise(vec2(25.0*local.x,170.0*local.y)+stain*3.0);
    c*=1.0+(fiber-.5)*(.52-.25*flesh);
    // Nucleation on the cut surface
    vec2 pos=p*12.0;
    vec2 seed=hash22(floor(pos));
    vec2 d=fract(pos)-.23-.54*seed;
    float radius=.035+.19*pow(seed.y,5.0);
    if(seed.x>.56 && r<.995){
        c*=1.0-.46*exp(-dot(d+vec2(-.026,.043),d+vec2(-.026,.043))/(radius*radius));
        c=pearl(c,d/radius,.045,vec3(1,.92,.75));
    }
    return c;
}

vec3 shot(vec2 uv,float t){
    vec2 wave=vec2(sin(t),cos(t));
    float rays=fbm(vec2(uv.x-.41*uv.y,uv.y*.19)*3.1+.21*wave,4);
    vec3 c=vec3(.005,.085,.097)*exp(2.15*uv.y-.59*pow(abs(uv.x+.6),2.0)+1.05*rays)
        +vec3(.002,.011,.017)*exp(-uv.y);
    // Backscatter from the illuminated water around the fruit
    vec2 halo=uv-vec2(.61*wave.x,.23);
    c+=vec3(.29,.21,.056)*exp(-2.6*dot(halo,halo));;
    c=fizz(c,uv,t,0);
    float tilt=.76+.084*sin(t+.5);
    float cs=cos(tilt),sn=sin(tilt);
    vec2 center=vec2(-.24+.04*cos(t),.067+.041*sin(t));
    vec2 screen=spin2(-.42-.05*sin(t))*(uv-center)/1.024;
    vec2 p=screen/vec2(1,cs);
    float radius=1.0+.009*sin(5.0*p.x)+.003*cos(13.0*p.x);
    float depth=.173;
    float sideY=-sqrt(max(0.0,radius*radius-p.x*p.x));
    float z=(screen.y-sideY*cs)/sn;
    vec3 view=vec3(0,sn,cs);
    vec3 light=normalize(vec3(.44*wave.x,-sn+.16*wave.y,-cs));
    float beam=uv.x+.34*uv.y-.64*wave.x;
    float flux=1.12+8.9*exp(-3.5*beam*beam+uv.y*.64);
    if(length(p)<radius){
        c=slice(p,light,view,smoothstep(radius-.019,radius,length(p)),flux);
    }else if(abs(p.x)<radius && z<0.0 && z>-depth){
        vec2 st=vec2(atan(p.x,-sideY+.00001),z);
        vec3 pores=valueNoiseD(st*80.0);
        vec4 pits=sac(st*39.0);
        vec2 relief=.18*pores.yz+.33*pits.xy;
        vec3 n=normalize(vec3(p.x,sideY,0)+vec3(-sideY,p.x,0)*relief.x+
            vec3(0,0,relief.y+smoothstep(-.024,0.0,z)-1.2*smoothstep(depth-.02,depth,-z)));
        float key=max(0.0,dot(n,normalize(vec3(-.82,-.37,.26))));
        vec3 rind=vec3(.91,.145,.002)*(.55+.64*pores.x)*(.52+.48*smoothstep(.05,.3,length(pits.xy)));
        c=rind*(.042+1.04*key+.12*flux*exp(-34.0*abs(depth+z)));
        c+=vec3(.58,.83,1)*pow(max(dot(n,normalize(vec3(-.51,-.75,.42))),0.0),55.0);
    }
    // A line of gas beads clinging to the rough upper shoulder.
    for(int k=0;k<72;k++){
        vec2 seed=hash22(vec2(k,111));
        if(seed.x<.32)continue;
        float a=.18+2.7*(float(k)+.52*seed.x)/72.0;
        vec2 dir=vec2(cos(a),sin(a));
        float rr=1.0+.009*sin(5.0*dir.x)+.003*cos(13.0*dir.x);
        float size=.0025+.012*seed.y*seed.y;
        vec2 delta=screen-dir*vec2(1,cs)*(rr+.43*size);
        if(dot(delta,delta)<size*size*1.4)
            c=pearl(c,spin2(.42)*delta/size,.06,vec3(.67,.95,1));
    }
    return fizz(c,uv,t,1);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float t=turn*fract(iTime/3.0);
    vec3 c=vec3(0);
    for(int i=0;i<4;i++){
        vec2 sub=(vec2(i%2,i/2)-.5)*.5;
        vec2 uv=(2.0*(fragCoord+sub)-iResolution.xy)/iResolution.y;
        c+=.25*tonemapAgXPunchy(shot(uv,t));
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1);
}
