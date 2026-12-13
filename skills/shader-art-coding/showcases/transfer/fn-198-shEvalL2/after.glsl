// Lantern walk • single pass
// @render time=0.15
const float LOOP=6.2831853;
const float SWING=.075;
const float KEY=2.5;
float bell(float x){return exp(-x*x);}
float coat(float x,float w){return 1.-smoothstep(-w,w,x);}
vec2 tilt(vec2 p,float a){return mat2(cos(a),sin(a),-sin(a),cos(a))*p;}

vec3 alley(vec2 p,float t){
    vec3 c=mix(vec3(.001,.004,.009),vec3(.014,.094,.16),smoothstep(-.5,1.2,p.y));
    float street=abs(p.x-.65);
    float roof=p.y-.96*street+.14;
    c*=.09+.91*smoothstep(-.08,.08,roof);
    c+=vec3(.012,.041,.056)*bell((roof+.06)*14.);
    // Distant eaves, window slats and two sagging cables
    c+=vec3(.11,.032,.009)*bell(7.*(roof+.49))*(.54+.36*cos(38.*p.x));
    c*=1.-.6*bell(37.*(p.y-.45-.17*p.x*p.x));
    c*=1.-.45*bell(25.*(p.y-.31-.21*p.x*p.x));
    for(int j=0;j<10;j++){
        float i=float(j);
        float s=1./(1.+.36*floor(i*.5));
        float side=mod(i,2.)*2.-1.;
        vec2 q=(p-vec2(.65,-.27))/s-vec2(side*2.16,1.08+.04*sin(t+i));
        q=tilt(q,.08*sin(t+i));
        float r=length(q*vec2(1.25,1.));
        float a=coat(r-.49,.13/s);
        c=mix(c,vec3(.18,.009,.001)+vec3(2.4,.29,.018)*bell(3.4*r),a);
        c+=vec3(.14,.013,.001)*bell(r*1.6);
    }
    for(int i=0;i<54;i++){
        vec2 h=hash22(vec2(i,17));
        float x=h.x*4.-2.;
        vec2 q=p-vec2(x,-.33+(h.y-.58)*(.54+abs(x-.55)*.48));
        float size=.016+.074*hash12(vec2(3,i));
        float r=length(q)/size;
        vec3 hue=mix(vec3(.075,.53,.76),vec3(1.,.47,.16),step(.44,h.y));
        c+=hue*(.09+.63*h.x)*(.15*bell(.66*r)+.69*coat(r-.9,.21));
    }
    return .49*c;
}
// A brushed bamboo spray in unwrapped paper coordinates
float leaf(vec2 p,vec2 v){
    float u=clamp(dot(p,v)/dot(v,v),0.,1.);
    float w=u*(1.-u);
    return length(p-u*v-.68*w*vec2(-v.y,v.x))-.41*w*length(v);
}
float bamboo(vec2 p){
    float h=p.y+.74;
    float x=p.x+.68-.34*h-.08*h*h;
    float d=abs(x)-.033+.016*h-.009*bell(sin(10.*h)*7.);
    for(int i=0;i<5;i++){
        float k=float(i);
        float a=.31416*(k+1.);
        float side=1.-2.*mod(k,2.);
        vec2 q=vec2((x+(h-a)*(.34+.16*a))*side,h-a);
        float len=.48+.105*cos(4.*k);
        float u=clamp(q.x/len,0.,1.);
        float slope=.38+.23*sin(4.7*k+.6);
        float rise=len*u*(slope-.24*u);
        d=min(d,length(q-vec2(len*u,rise))-.011+.007*u);
        for(int j=0;j<6;j++){
            float f=float(j)*.137+.315;
            vec2 b=q-len*vec2(f,f*(slope-.24*f));
            float dy=mod(float(j),2.)*2.-1.;
            vec2 v=vec2(.048+.155*f,dy*(.15+.069*cos(k*7.+f*20.))-.085*f);
            float jitter=hash12(vec2(k,j));
            v=tilt(v,.68*(jitter-.5))*(.71+.59*hash12(vec2(j,k+9.)));
            d=min(d,leaf(b,v));
        }
    }
    return d;
}
vec3 lacquer(vec2 p,float u,float v){
    float grain=valueNoise(p*vec2(30.,310.));
    float rim=bell((abs(v-.04)-.033)*410.);
    float spec=.05+.85*bell((u+.62)*9.)+.29*bell((u-.37)*6.)+bell((abs(u)-.93)*26.);
    vec3 c=vec3(.007,.004,.003)+vec3(.07,.11,.14)*spec*(.4+.6*grain);
    c+=vec3(1.,.28,.046)*bell((v-.002)*135.)*(.91-.8*u*u);
    c+=vec3(1.,.47,.13)*rim*(.09+spec*1.7)*(.5+grain);
    return c;
}
vec3 shade(vec2 p,float t,vec3 bg){
    float u=p.x/.385;
    float edge=sqrt(max(0.,1.-u*u));
    float y=p.y-.041*edge;
    float v=abs(y)-.68;
    if(abs(u)<1. && v>=0. && v<.08)return lacquer(p,u,v);
    if(y>.74 || y<-.68){
        if(y<-.76 && y>-.76-.082*edge && abs(u)<1.){
            float r=length(vec2(u,(p.y+.76)/.041));
            float ring=bell((r-.84)*39.);
            return vec3(.63,.16,.029)*(.025+.36*ring+.44*bell(2.3*r))
                 +vec3(.06,.026,.01)*bell((r-.97)*56.);
        }
        float cord=abs(p.x)-.013;
        if(y<0.){
            float dx=p.x+.024*sin(5.*(y+.76))*sin(t-.7);
            cord=abs(dx)-.015;
            vec2 knot=vec2(dx,p.y+.85)/vec2(.044,.049);
            if(length(knot)<1.){
                float nz=sqrt(max(0.,1.-dot(knot,knot)));
                return vec3(.55,.034,.005)*(.04+.7*nz*(.75+.53*knot.y))
                     +vec3(.86,.48,.18)*bell(5.*length(knot-vec2(-.41,.48)));
            }
            if(abs(p.y+.901)<.009 && abs(dx)<.026)
                return vec3(.83,.32,.06)*(.21+bell((dx+.013)*158.));
        }
        return mix(bg,vec3(.095,.026,.009)*(.65+.32*sin(260.*p.y+p.x*88.)),coat(cord,.002));
    }
    float w=sqrt(max(.01,1.-1.47*p.y*p.y));
    float x0=clamp(p.x/(.66*w),-1.,1.);
    float z0=sqrt(max(0.,1.-x0*x0));
    float h=p.y-.071*w*z0;
    float phase=LOOP*(17.*h+.025*sin(13.*p.x+7.*h)+.012*sin(49.*h-8.*p.x));
    float radius=.66*w+.003*cos(phase);
    if(abs(p.x)>radius)return bg;
    float x=clamp(p.x/radius,-1.,1.);
    float phi=asin(x);
    float z=sqrt(max(0.,1.-x*x));
    vec2 uv=vec2(.65*phi+.08,h);
    float pulp=valueNoise(uv*31.)-.5;
    float fiber=valueNoise(uv*vec2(87.,329.)+pulp)-.5;
    float grain=valueNoise(uv*242.)-.5;
    float fleck=valueNoise(uv*vec2(230.,49.)+pulp)-.5;
    float density=.25*pulp+.41*fiber+.32*grain+.23*fleck;
    float seam=bell(11.*sin(phi*5.+.83+.07*pulp));
    float rib=bell(4.3*sin(.5*phase));
    float fold=.19*sin(phase)+.07*sin(phase*2.);
    vec3 n=normalize(vec3(x,.97*p.y/w+fold,z)+.06*vec3(fleck,fiber,pulp));
    vec3 d=normalize(vec3(.91*cos(t),.61*sin(t),.62));
    vec4 c0,c1; float c2;
    // Analytic per-point coefficients, fixed in the frame of the paper.
    shProjectLambertL2(n,c0,c1,c2);
    float tr=shEvalL2(d,c0,c1,c2);
    float light=(.14+KEY*max(tr,0.))*(.15+.85*w*z);
    float ink=bamboo(uv+.006*vec2(grain,fiber));
    float sun=length(uv-vec2(.25,.13))-.286+.005*density;
    vec3 dye=mix(vec3(1.,.395,.098),vec3(.66,.013,.002),coat(sun,.003));
    dye=mix(dye,vec3(.009,.004,.003)*(1.+1.7*abs(density)),coat(ink,.003));
    float ao=1.-.83*bell((abs(y)-.68)*21.);
    vec3 c=dye*light*(1.-.61*rib)*(1.-.31*seam)*exp(density)*ao;
    c+=vec3(.014,.044,.06)*pow(max(0.,-x),5.)*(1.+density);
    return c;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float t=LOOP*fract(iTime/3.);
    vec3 bg=alley(p,t);
    vec3 col=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 offset=tilt(vec2(float(i%2),float(i/2))-.5,.46);
        vec2 q=tilt(p+offset/iResolution.y+vec2(.42,-1.14),SWING*sin(t)-.04)+vec2(0.,1.11);
        vec3 c=shade(q,t,bg)+vec3(.046,.009,.001)*bell(length(q)*1.44);
        col+=.25*tonemapAgX(c*max(.2,1.31-.19*dot(p,p)));
    }
    fragColor=vec4(linearToSrgb(col),1.);
}
