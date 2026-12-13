// Argus — a breeze across a train feather
// @render time=0.35
const float HUE_SWING = .54; // radians
const float EXPOSURE = 1.65;
const float TAU_F = 6.283185307;
vec3 dye(vec3 rgb){return linearSrgbToOklab(srgbToLinear(rgb));}
vec3 plumage(float d,float shift){
    vec3 lab=dye(vec3(.046,.036,.134));
    lab=mix(lab,dye(vec3(.03,.24,.84)),smoothstep(.30,.34,d));
    lab=mix(lab,dye(vec3(.01,.86,.88)),smoothstep(.34,.50,d));
    lab=mix(lab,dye(vec3(.035,.29,.18)),smoothstep(.49,.54,d));
    lab=mix(lab,dye(vec3(.95,.57,.19)),smoothstep(.53,.61,d));
    lab=mix(lab,dye(vec3(.39,.14,.056)),smoothstep(.61,.72,d));
    lab=mix(lab,dye(vec3(.18,.64,.31)),smoothstep(.72,.80,d));
    lab=mix(lab,dye(vec3(.048,.26,.19)),smoothstep(.82,1.2,d));
    float c=cos(shift),s=sin(shift);
    lab.yz=mat2(c,s,-s,c)*lab.yz;
    return max(vec3(0),oklabToLinearSrgb(lab));
}
// Defocused highlights through leaves
vec3 garden(vec2 p,float t){
    vec3 sun=vec3(1.,.65,.21);
    float light=exp(-1.25*dot(p+vec2(1.2,-.86),p+vec2(1.2,-.86)));
    vec3 c=mix(vec3(.002,.011,.016),vec3(.032,.107,.069),valueNoise(p*2.1));
    c+=light*sun*.14;
    for(int i=0;i<48;i++){
        vec2 id=vec2(i,14);
        vec2 a=hash22(id)*vec2(4.,2.6)-vec2(2.,1.3);
        vec2 r=hash22(id+25.);
        a.x+=.032*sin(t+r.x*6.);
        float d=length(p-a)/(.037+.21*r.x);
        c+=(1.-smoothstep(.76,1.16,d))*(.74+.3*smoothstep(.64,.95,d))*r.y*r.y*(light*sun*.64+vec3(.014,.07,.066));
    }
    return c*.32;
}
vec3 vane(vec2 p,float t,vec3 bg){
    float x=abs(p.x);
    float y=p.y;
    float roll=sin(t-.93*y+.58*p.x);
    float open=smoothstep(.60,1.25,length(p*vec2(1.32,1.)));
    float u=sqrt(p.x*p.x+.015);
    float flow=y-.55*u-.86*x*x+.014*sin(11.*y+4.*p.x)+.042*sin(y*6.+p.x*3.);
    flow+=open*(.042*sin(8.*flow+.35+2.*p.x)+.014*sin(14.*p.x+flow*4.+.7));
    // Strands arch more languidly as they leave the dense eye.
    float root=flow+.288*(length(vec2(flow+.96,.18))-flow-.96);
    root+=open*.008*sin(46.*root+5.*p.x+.41*sin(15.*p.x));
    float v=(root+.052*sin(root*3.8)+.007*sin(root*24.+p.x*3.))/.022;
    float row=floor(v);
    vec2 id=vec2(row,12.);
    vec2 r=hash22(id);
    float f=fract(v);
    float dist=length(vec2(p.x*(1.20-.13*y),y-.06));
    float loose=1.-smoothstep(-1.29,-.61,flow);
    dist=mix(dist,x*1.05+.16*y,loose);
    float reach=.89+.205*r.x+.28*pow(r.y,5.);
    reach-=.105*smoothstep(.26,.81,flow);
    reach-=loose*.16*(1.-r.y);
    float ends=1.-smoothstep(reach-.24,reach,dist);
    float width=mix(.99,.22+.49*r.x,open)*sqrt(ends);
    width*=mix(1.,.33+.49*r.y,loose);
    float k=clamp((f-.5)/max(.01,width),-.5,.5);
    // Integrate narrow barb coverage across the pixel footprint.
    float footprint=(1.+1.45*x)*2./(iResolution.y*.022);
    float span=max(.14*width,.36*footprint);
    float mask=smoothstep(-span,span,f-.5+.5*width)-smoothstep(-span,span,f-.5-.5*width);
    float spine=exp(-68.*(k+.12)*(k+.12));
    float back=exp(-36.*(k-.06)*(k-.06));
    // Oblique interlocking barbules and small local changes in tilt.
    float s=(p.x+.48*p.x*x)*172.+row*.72+abs(k)*1.5;
    float teeth=valueNoise(vec2(s,row));
    float patchiness=valueNoise(vec2(p.x*17.,row));
    float d=length(vec2(p.x*(1.23-.23*y),y+.185*exp(-67.*x*x)*smoothstep(.01,.27,-y)));
    d+=.048*(patchiness-.5)+.026*(r.x-.5)+.007*k;
    float angle=HUE_SWING*roll+.39*sin(4.*p.x+2.*y)+.43*(patchiness-.5)+.14*k;
    vec3 pigment=plumage(d,angle);
    pigment=mix(pigment,vec3(.06,.125,.039),loose*.63);
    float flash=exp(-7.*angle*angle);
    float lit=(.44+2.23*flash)*(.55+.8*r.y)*(.35+teeth*1.18);
    vec3 c=pigment*(.61+.53*sin(f*3.14159)-.58*back)*lit;
    c+=spine*(.2+flash)*(.16+teeth)*mix(vec3(.032,.05,.1),vec3(.48,.54,.26),smoothstep(.27,.72,d));
    c*=.38+.62*smoothstep(.0,.21,min(f,1.-f));
    c+=loose*vec3(.23,.115,.03)*r.x*r.x*exp(-33.*(k+.32)*(k+.32));
    c=mix(bg,c,mask*ends);
    // Tapered rachis, longitudinal fibres and cast shadow.
    float radius=.024*max(0.,-.24-y);
    float q=p.x/max(radius,.00001);
    float taper=smoothstep(.0,.003,radius);
    c*=1.-.8*exp(-.8*abs(q-1.))*taper*mask;
    float grain=valueNoise(vec2(q*10.,y*14.));
    vec3 shaft=vec3(.62,.35,.115)*(.08+.76*exp(-2.8*(q+.54)*(q+.54)))*(.6+.65*grain);
    shaft+=vec3(.74,.65,.43)*exp(-66.*(q+.65)*(q+.65))*grain;
    return mix(c,shaft,(1.-smoothstep(radius-.001,radius+.001,x))*taper);
}
vec3 scene(vec2 uv,float time){
    vec3 bg=garden(uv,time);
    vec2 p=uv-vec2(.17,-.045);
    p=mat2(.565,.825,-.825,.565)*p*1.12;
    p.x+=.052*sin(time-p.y*1.3)+.065*p.y*p.y;
    p.x+=.021*smoothstep(.5,1.35,length(p))*sin(2.*time-4.*p.y+2.*p.x);
    p.y+=.026*cos(time-.8*p.x);
    vec3 c=vane(p,time,bg);
    for(int i=0;i<4;i++){
        vec3 drop=vec3(-.39,-.30,.12);
        if(i==1)drop=vec3(-.35,-.48,.035);
        if(i==2)drop=vec3(.26,.51,.052);
        if(i==3)drop=vec3(-.57,-.33,.018);
        vec2 q=(p-drop.xy)/drop.z;
        float d=length(q);
        vec2 l=normalize(vec2(-1.,-.17)+vec2(.14*sin(time),0));
        c*=1.-.76*(1.-smoothstep(.49,1.39,length(q+.45*l)));
        c+=vec3(.55,.29,.075)*exp(-38.*dot(q+1.06*l,q+1.06*l));
        if(d<1.04){
            float z=sqrt(max(0.,1.-d*d));
            vec3 n=normalize(vec3(q,z));
            vec3 b=vane(drop.xy+q*drop.z*(1.02+.80*z),time,bg);
            vec3 env=vec3(.48,.72,.85)*smoothstep(.15,.9,dot(q,l)*2.*z);
            b=b*(.06+.76*z*z)+env*(.33+.65*pow(1.-z,3.));
            b+=vec3(1.,.84,.55)*7.*pow(max(0.,dot(n,normalize(vec3(l,.95)))),185.);
            b+=vec3(.64,.95,1.)*pow(max(0.,-dot(q,l)),5.)*exp(-190.*(d-.76)*(d-.76))*3.3;
            c=mix(c,b,1.-smoothstep(.96,1.035,d));
        }
    }
    return c*exp(-.21*dot(uv,uv));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 col=vec3(0);
    for(int i=0;i<8;i++){
        vec2 offset=(vec2(i,(3*i)%8)+.5)/4.-1.;
        vec2 uv=(2.*fragCoord+offset-iResolution.xy)/iResolution.y;
        col+=.125*tonemapAgX(EXPOSURE*scene(uv,TAU_F*fract(iTime/3.)));
    }
    fragColor=vec4(linearToSrgb(col)+ditherTPDF(fragCoord,0),1);
}
