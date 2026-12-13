// Pelagia | under the thermocline
// @render time=0.65
const float cycle = 6.283185307;
const vec3 coral = vec3(1.0,.202,.046);
float pulse(float x){return exp(-x*x);}
// Four focal planes of suspended plankton in a shaft of daylight.
vec3 sea(vec2 p,float a){
    float k=(p.x-1.48)/(2.6-p.y);
    float beam=valueNoise(vec2(6.0*k,.4*sin(a)))+.38*valueNoise(vec2(28.0*k,.2*cos(a)));
    vec3 col=vec3(.001,.009,.023)+vec3(.006,.145,.183)*exp(1.18*p.y-.5*abs(p.x-1.))* (.09+.47*beam)*(.57+.72*valueNoise(2.2*p));
    for(int j=0;j<4;j++){
        float s=float(j);
        vec2 q=p*(4.+6.*s)+.19*vec2(sin(a+s),cos(a+s));
        vec2 id=floor(q);
        float r=hash12(id+32.);
        float d=length(fract(q)-.24-.52*hash22(id));
        col+=smoothstep(0.,.13,min(min(fract(q.x),fract(q.y)),min(1.-fract(q.x),1.-fract(q.y))))*vec3(.25,.65,.8)*pow(r,10.)*pulse(d/(.066+.11*pulse(s)))*(.21-.19*pulse(s))*(.2+beam);
    }
    return col;
}
// Each phase is a normalized quintic velocity profile, peak at phase 1/2.
vec3 muscle(float t){
    return quinticFadeDeriv(fract(t-vec3(0.,.12,.24)))/1.875;
}
float hem(float b){return .041*cos(24.*b+.4*sin(7.*b))+.016*sin(9.*b);}
vec3 bell(vec3 col,vec2 p,float w,float h,float tilt,float side,float px){
    float H=length(vec2(h,tilt));
    vec2 q=p/vec2(w,H);
    float disc=1.-dot(q,q);
    if(disc< -2.*px)return col;
    float z=side*sqrt(max(0.,disc));
    vec3 n=vec3(q.x,(h*q.y-tilt*z)/H,(tilt*q.y+h*z)/H);
    float v=n.y;
    float b=atan(n.z,n.x+1e-6);
    float lip=v+hem(b);
    if(lip< -2.*px)return col;
    float grain=valueNoise(n*87.);
    float cells=valueNoise(n*31.+grain*.45);
    float cloud=valueNoise(n*8.+cells*.37);
    float mottling=.46*cells+.31*grain+.23*cloud;
    float phase=8.*b+1.3*sin(3.*b+v*3.)*.22+.65*(cloud-.5);
    float meridian=abs(sin(phase));
    float radial=smoothstep(.06,.41,length(n.xz));
    float fork=abs(meridian-.56*smoothstep(.0,.55,.59-v));
    float vein=(pulse(fork*14.)+.4*pulse(meridian*32.))*radial;
    float stripe=pulse(meridian/(.12+.48*max(0.,v)+.23*cloud))*radial;
    float fringe=pulse(lip*16.);
    float frill=.5+.5*sin(148.*b+lip*32.+.72*sin(b*32.));
    float rim=pulse(lip*85.)+fringe*(.16+.84*frill);
    float fleck=smoothstep(.69,.85,mottling);
    // Grazing light through thicker mesoglea, with a cool reflected skylight.
    float path=1./sqrt(.035+z*z);
    float density=.15+.24*cloud+.34*stripe+.44*fringe+.19*cells;
    float alpha=1.-exp(-path*density);
    vec3 N=normalize(vec3(q.x/w,q.y/H,z)+.074*(cells-.5)+.032*(grain-.5)
                    +.055*sin(phase*2.)*vec3(-sin(b),0.,cos(b))*radial);
    float sun=max(0.,dot(N,normalize(vec3(-.59,.77,.24))));
    float shine=max(0.,dot(N,normalize(vec3(-.58,.53,.62))));
    float edge=pulse(z*4.);
    float tissue=.47+1.12*mottling+.19*sin(2.*phase)*radial;
    vec3 amber=mix(vec3(1.,.31,.057),vec3(.51,.031,.009),stripe);
    vec3 skin=amber*tissue*(.19+1.79*sun*sun+.33*v+.56*edge);
    skin+=vec3(1.,.57,.23)*(vein*.78+rim*2.3+fleck*2.2+.27*pulse(lip*31.-3.));
    skin+=vec3(.48,.88,1.)*(.24*edge+1.1*pow(shine,38.)+3.4*pow(shine,275.));
    float coverage=smoothstep(-1.5*px,1.5*px,disc)*smoothstep(-px,px,lip);
    return mix(col,skin,alpha*coverage);
}
// Flexible tentacles trail the contraction with increasing delay.
vec3 filaments(vec3 col,vec2 p,float t,float tilt,float side,float px){
    for(int i=0;i<12;i++){
        float id=float(i)+12.*step(0.,side);
        float seed=hash12(vec2(id,7.));
        float b=side*(float(i)+.5)*cycle/24.;
        float d=tilt*sin(b)-hem(b)-p.y;
        if(d<-.05)continue;
        float u=max(0.,d)/(1.58+1.57*seed);
        if(u>1.)continue;
        float phase=3.7*d-cycle*t+28.*seed;
        float w=1.06-.20*muscle(t-.115*d).z;
        float x=w*cos(b)*(1.-.69*u)-.31*d*u;
        x+=u*(.25*sin(phase)+.05*sin(phase*2.+seed)+.13*cos(b));
        float r=(.003+.006*seed+.011*pulse(d*8.))*(1.-u*u);
        float dist=abs(p.x-x);
        float opacity=smoothstep(-.026,.005,d)*(1.-smoothstep(.8,1.,u));
        float blur=px*(1.23+.5*u-.37*side);
        float thread=smoothstep(-blur,blur,r-dist)*min(1.,r/blur);
        float bead=.64+.36*sin(95.*d+phase);
        vec3 silk=mix(vec3(1.,.24,.045),vec3(2.8,1.47,.65),seed*bead);
        col=mix(col,silk,opacity*thread*(.51+.28*side)*(.45+.55*smoothstep(.0,.24,d)));
        col+=coral*.12*opacity*pulse(dist/.018)*(1.-u);
    }
    return col;
}
// Layered, fluted margins of four oral arms.
vec3 arms(vec3 col,vec2 p,float t,float px){
    for(int i=0;i<4;i++){
        float k=float(i);
        float d=.39-p.y;
        float u=d/(2.49+.16*k);
        if(u<0.||u>1.)continue;
        float phase=d*4.3-cycle*t+4.5*k;
        float x=(k-1.5)*.153*(1.-.42*u)-.74*u*u+.22*u*sin(phase);
        float spread=smoothstep(.0,.18,u)*(1.-u*u);
        float local=p.x-x;
        if(abs(local)>.39)continue;
        vec2 st=vec2(local,d)+k*13.;
        float crimp=valueNoise(st*vec2(10.,18.));
        float lace=valueNoise(st*vec2(28.,52.)+.4*crimp);
        float twist=phase*2.+1.35*crimp+.24*sin(32.*d+k);
        float width=(.139+.051*sin(twist)+.054*(lace-.5))*spread;
        float dist=abs(local+.044*sin(twist)*spread);
        float edge=pulse((dist-width)*87.);
        float pleat=.5+.5*sin(40.*d+15.*local+4.*crimp+2.*lace);
        float fold=.5+.5*cos(26.*local+twist+.7*pleat);
        float shade=(.09+1.41*fold*fold+.5*pleat*pleat)*(.33+.92*lace);
        shade*=.25+.75*smoothstep(.18,.93,d);
        vec3 silk=mix(vec3(.7,.083,.022),vec3(1.7,.96,.48),crimp);
        silk*=shade;
        silk+=vec3(1.,.59,.29)*(edge*(.3+pleat)+.45*pulse((local+.035*sin(twist))*70.));
        float mask=smoothstep(-px,px,width-dist)*smoothstep(.0,.08,u)*(1.-smoothstep(.89,1.,u));
        // Cast a soft, amber shadow on the ribbons behind this fold.
        float shadow=pulse(max(0.,dist-width)/.042)*spread;
        col*=1.-vec3(.24,.44,.53)*shadow;
        col=mix(col,silk,mask*.83);
    }
    return col;
}
vec3 jelly(vec2 p,float t,vec3 col,float px){
    vec3 stroke=muscle(t);
    p.y+=.079*sin(cycle*t);
    float w=1.06-.20*stroke.z;
    float h=.75+.23*stroke.x;
    float tilt=.24+.11*stroke.y;
    col=bell(col,p,w,h,tilt,-1.,px);
    col=filaments(col,p,t,tilt,-1.,px);
    col=arms(col,p,t,px);
    col=filaments(col,p,t,tilt,1.,px);
    return bell(col,p,w,h,tilt,1.,px);
}
// Rotated four-sample pixel footprint for the thin canals and ruffles.
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float t=fract(iTime/3.);
    vec3 sum=vec3(0.);
    vec2 offset=vec2(.375,.125);
    for(int j=0;j<4;j++){
        vec2 uv=(2.*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        vec3 col=sea(uv,t*cycle);
        vec2 p=mat2(.414,.910,-.910,.414)*(uv-vec2(.63,.076))/.65;
        col=jelly(p,t,col,2.25/iResolution.y);
        sum+=tonemapAgXPunchy(max(col,0.));
        offset=vec2(-offset.y,offset.x);
    }
    fragColor=vec4(linearToSrgb(sum*.25)+ditherTPDF(fragCoord,0),1.);
}
