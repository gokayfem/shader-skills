// Last light | a safety match in a cross-draught
// @render time=0.35
const float HEAT = 1.0;
const float HISTORY = 0.45;
const float PERIOD = 6.28318530718;
float bell(float x){return exp(-x*x);}
float sq(float x){return x*x;}
float grain(vec2 p){return fbm(p,4);}

// Optical path through a hollow, tapered reaction sheet.
vec3 fire(vec2 p,float t){
    float h=(p.y+.14)/(1.405+.112*sin(2.*t)+.043*sin(5.*t));
    vec2 flow=vec2(p.x*3.,h*3.)+vec2(cos(t),sin(t));
    float eddy=grain(flow);
    float x=p.x-h*h*(.36+.31*sin(t-4.*h)+.09*cos(3.*t-7.*h));
    x+=.11*h*eddy;
    float r=.414*sqrt(max(.0,1.-sq(max(.0,1.-h*3.6))))*pow(max(.0,1.-h),.85);
    r*=1.+.10*eddy;
    float d=abs(x)-r;
    float wall=.009+.086*smoothstep(.27,.68,h+.19*eddy);
    float outer=max(0.,r*r-x*x);
    float inner=max(0.,sq(max(0.,r-wall))-x*x);
    float path=sqrt(outer+.00025)-sqrt(inner+.00025);
    float fuel=smoothstep(.23,.64,h+.115*eddy+.36*abs(x));
    float tip=1.-smoothstep(.82,1.,h);
    vec3 hot=mix(vec3(4.,.36,.016),vec3(23.,8.,1.04),fuel);
    vec3 base=vec3(.04,.46,3.8)*bell((h-.17)*6.5);
    vec3 edge=vec3(1.74,.29,.014)*bell(d*46.)*fuel;
    return HEAT*tip*(edge+path*7.*(hot*fuel+base))*smoothstep(.0,.15,h);
}

// Crack separation and individual islands of carbonized binder.
vec3 crust(vec2 q){
    vec2 p=q*17.+vec2(1.4*grain(q*10.),grain(q*14.+8.));
    vec2 cell=floor(p);
    float a=8.,b=8.,id=0.;
    for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){
        vec2 k=cell+vec2(i,j);
        vec2 delta=k+.09+.82*hash22(k)-p;
        float s=dot(delta,delta);
        if(s<a){b=a;a=s;id=hash12(k+76.);}
        else b=min(b,s);
    }
    float gap=sqrt(b)-sqrt(a);
    float grit=grain(q*65.);
    float z=.014*smoothstep(.0,.29,gap)+.009*id+.014*grit+.018*grain(q*18.);
    return vec3(z,gap,id);
}
vec3 timber(vec2 q,vec3 bg,float t,float px){
    float streak=grain(q*vec2(7.,112.));
    float fibre=valueNoise(q*vec2(18.,370.));
    float y=q.y+.009*streak;
    float sd=max(q.x,abs(y)-.112);
    if(sd>px)return bg;
    float face=smoothstep(.030,.041,y);
    float rim=bell((y-.034)*170.)+bell((y+.106)*165.);
    float charred=q.x+.21*streak+.034*fibre;
    float flameLight=1.+.16*cos(t*3.+.7);
    vec3 c=vec3(.52,.204,.051)*(.59+.95*streak+.29*fibre);
    c*=.26+face*.95+rim*.44;
    c=mix(c,vec3(.021,.012,.009)*(.73+.52*streak+face+rim),smoothstep(-.87,-.49,charred));
    c*=.09+.91*smoothstep(.325,.56,-q.x+.02*streak);
    c*=.78+.28*bell((y-.029)*23.)+.13*grain(q*vec2(22.,65.));
    c+=vec3(.036,.065,.103)*bell((y+.109)*250.)*(.64+.52*fibre);
    c+=vec3(.51,.08,.004)*bell((charred+.51)*21.)*(.2+face)*flameLight;
    c+=vec3(.16,.066,.014)*face*bell((q.x+.52)*5.)*flameLight;
    return mix(bg,c,1.-smoothstep(-px,px,sd));
}
vec3 sulphur(vec2 q,vec3 bg,float t,float px){
    vec2 e=q/vec2(.392,.278);
    e.y*=1.-.17*e.x;
    float dist=(length(e)-1.)*.28+.036*grain(q*14.)+.012*grain(q*51.);
    if(dist>px)return bg;
    vec3 relief=crust(q);
    float eps=.0028;
    vec2 slope=(vec2(crust(q+vec2(eps,0.)).x,crust(q+vec2(0.,eps)).x)-relief.x)/eps;
    vec3 N=normalize(vec3(e.x*.76,e.y,sqrt(max(.012,1.-dot(e,e)))));
    vec3 n=normalize(N+vec3(-.42*slope,.0));
    vec3 L=normalize(vec3(.5+.22*sin(t),.88,.26));
    float key=max(.0,dot(n,L))*smoothstep(-.34,.47,dot(N,L));
    float ash=grain(q*7.)+.41*relief.z+.22*grain(q*90.);
    float occlusion=.22+.78*smoothstep(.0,.18,relief.y);
    vec3 c=mix(vec3(.025,.016,.012),vec3(.46,.31,.2),smoothstep(.09,.61,ash));
    c*=occlusion*(.16+2.35*key);
    c+=vec3(.046,.077,.109)*max(.0,dot(n,vec3(-.86,-.46,.18)))*occlusion;
    float fireline=grain(q*5.+17.)+.33*e.y+.11*e.x+.10*sin(3.*t+6.*q.x)+.13*grain(q*47.);
    float glow=smoothstep(-.23,.38,fireline);
    float fissure=exp(-relief.y*13.);
    c+=vec3(1.7,.076,.001)*glow*(.12+.64*glow);
    c+=vec3(10.,1.18,.018)*fissure*glow*glow;
    return mix(bg,c,1.-smoothstep(-px,px,dist));
}
vec3 studio(vec2 p){
    vec3 c=vec3(.008,.036,.061)*(.76+.49*grain(p*1.45))*bell(p.x+1.);
    for(int i=0;i<17;i++){
        vec2 k=hash22(vec2(i,23));
        vec2 a=(k-.5)*vec2(4.5,1.85)+vec2(.0,.59);
        float r=.035+.183*hash12(vec2(i,47));
        float d=length(p-a)-r;
        c+=mix(vec3(.024,.076,.11),vec3(.17,.059,.014),step(.56,k.x))*
           (.14+bell(d*32.)*.058)*(1.-smoothstep(-.093,.093,d));
    }
    return c;
}
vec3 shot(vec2 p,float t,float px){
    vec3 bg=studio(p);
    // Stationary camera. Re-evaluate a sample 1/60 second back,
    // bound it by the current horizontal footprint, then decode once.
    vec3 a=temporalToneCompress(fire(p,t));
    vec3 l=temporalToneCompress(fire(p-vec2(px,0.),t));
    vec3 r=temporalToneCompress(fire(p+vec2(px,0.),t));
    vec3 prev=clamp(temporalToneCompress(fire(p,t-PERIOD/180.)),min(a,min(l,r)),max(a,max(l,r)));
    vec3 flame=temporalToneExpand(mix(a,prev,HISTORY));
    vec2 q=mat2(.935,-.355,.355,.935)*p;
    vec3 c=timber(q,bg+flame,t,px);
    c=sulphur(q,c,t,px);
    vec2 v=p-vec2(.11+.095*sin(t-2.),.658+.068*sin(2.*t));
    c+=HEAT*vec3(.171,.039,.005)*bell(length(v*vec2(1.94,2.6)))*(1.+.17*sin(3.*t));
    c+=HEAT*vec3(.025,.008,.002)*bell(length(v)*1.11);
    // Local scatter from the incandescent rim.
    c+=HEAT*vec3(.088,.016,.001)*bell(length((p-vec2(.08,.20))*vec2(3.4,6.)));
    return tonemapAgXPunchy(c);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float px=2./iResolution.y;
    vec2 p=(fragCoord-.5*iResolution.xy)*px+vec2(.16,.526);
    vec3 col=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 offset=vec2(float(i%2),float(i/2))*.5-.25;
        col+=.25*shot(p+offset*px,PERIOD*fract(iTime/3.),px);
    }
    fragColor=vec4(linearToSrgb(col)+ditherTPDF(fragCoord,0),1.);
}
