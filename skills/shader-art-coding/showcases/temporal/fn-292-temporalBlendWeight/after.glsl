// Winter radio — Tromsø blue hour
// @render time=1.2
const float FLOOR_ALPHA=0.12;
const float TAU_W=6.2831853;
float grain(vec2 p){
    return valueNoise(p)*.54+valueNoise(p*2.17)*.26+valueNoise(p*4.63)*.13+valueNoise(p*9.4)*.07;
}
float stars(vec2 p,float density){
    vec2 q=p*density, id=floor(q);
    float b=hash12(id+123.);
    vec2 r=fract(q)-.2-.6*hash22(id);
    float w=density*1.3/iResolution.y;
    return pow(b,19.)*exp(-dot(r,r)/(w*w))*min(1.,.15/w);
}
// Rebuild exposure from a sliding window of regularly spaced observations.
vec2 exposure(float x,float t){
    vec2 h=vec2(0.);
    for(int j=0;j<=20;j++){
        float sampleTime=t-float(20-j)/90.;
        // End the pulse before wrap so the full window returns to rest.
        float s=clamp(sampleTime*1.32,0.,1.);
        float a=s*TAU_W;
        float v=sin(a*.5); v*=v;
        vec2 signal=vec2(.15*sin(4.*x+a)+.06*sin(9.*x-2.*a),
                         .32+valueNoise(vec2(x*8.-4.*s,a)))*v;
        float alpha=temporalBlendWeight(min(float(j+1),1.+max(sampleTime,0.)*90.),FLOOR_ALPHA,j>0,s<=0.);
        h=mix(h,signal,alpha);
    }
    return h;
}
// Integrate through folded sheets. Slanted field lines converge above the frame.
vec3 lights(vec2 p,float t){
    float x=(p.x+.45)/(1.+.26*p.y)-.45;
    vec2 h=exposure(x,t);
    vec3 L=vec3(0.);
    for(int i=0;i<64;i++){
        float z=float(i)/64.;
        float u=x*(1.+.52*z)+h.x*1.14;
        float bend=sin(3.3*u+z*5.+.6*sin(5.*u-3.*z));
        float y=.13+.24*u+.34*z+.075*h.y+.14*bend+.045*sin(8.*u+11.*z);
        float d=p.y-y;
        float rays=.18+grain(vec2(46.*u+16.*z,3.*z));
        float v=exp(-max(d,0.)*6.)*smoothstep(-.034,.018,d);
        float power=exp(-7.*(z-.37)*(z-.37))*(.54+.46*sin(5.*z-u*3.));
        L+=power*v*rays*rays*mix(vec3(.024,1.,.49),vec3(.46,.12,.84),smoothstep(.06,.38,d));
    }
    return L*(.068+.26*h.y);
}
float massif(vec2 p){
    float x=p.x,z=p.y;
    float h=.23+.16*abs(x-.27)+.24*exp(-6.*(x+.66)*(x+.66));
    h-=.65*abs(z-.65-.15*sin(x*4.));
    vec2 q=p*2.3+vec2(2.,3.);
    float amp=.29;
    for(int j=0;j<7;j++){
        float n=abs(valueNoise(q)*2.-1.);
        h+=amp*(.38-n);
        q=mat2(1.68,1.27,-1.27,1.68)*q+4.8;
        amp*=.49;
    }
    return h;
}
vec3 alps(vec2 p,vec3 sky){
    if(p.y>.94)return sky;
    float z=0.,h=0.;
    bool found=false;
    for(int j=0;j<85;j++){
        z=float(j)*.015;
        h=massif(vec2(p.x,z));
        if(h>=p.y){found=true;break;}
    }
    if(!found)return sky;
    float stepZ=.015;
    for(int j=0;j<5;j++){
        stepZ*=.5;
        if(massif(vec2(p.x,z-stepZ))>p.y)z-=stepZ;
    }
    vec2 q=vec2(p.x,z),e=vec2(.004,0.);
    vec3 n=normalize(vec3(massif(q-e)-massif(q+e),2.*e.x,massif(q+e.yx)-massif(q-e.yx)));
    float sun=max(0.,dot(n,normalize(vec3(-.9,.47,.29))));
    float shadow=1.;
    for(int i=1;i<9;i++){
        float l=.006*exp2(.76*float(i));
        shadow=min(shadow,smoothstep(-.18,.15,(p.y+.52*l-massif(q-vec2(l,.32*l)))/l));
    }
    float rock=grain(p*vec2(115.,68.)+z*39.);
    float snow=smoothstep(.38,.62,n.y+.45*(rock-.5)+.42*(p.y-.33));
    vec3 albedo=mix(vec3(.095,.12,.16)*(.45+rock),vec3(.75,.88,1.),snow);
    vec3 c=albedo*(vec3(.045,.104,.19)*(.45+.55*n.y)+vec3(.56,.81,1.)*shadow*sun);
    return c+vec3(.047,.097,.14)*z*z;
}
// The near bank is a stand of firs. The height envelope hides their roots.
float firs(vec2 p,float freq,float seed){
    float id=floor(p.x*freq);
    float height=(1.3+2.9*hash12(vec2(id,seed)))/freq;
    float y=p.y/height;
    float branch=.64+.36*valueNoise(vec2(id,y*16.));
    float d=abs(fract(p.x*freq)-.31-.38*hash12(vec2(id,seed+1.)))-.60*branch*(1.-y);
    return 1.-smoothstep(-.09,.09,d);
}
vec3 port(vec2 p,float depth,float wave){
    vec3 c=vec3(0.);
    for(int i=0;i<42;i++){
        vec2 r=hash22(vec2(i,35));
        float row=floor(float(i)/14.);
        float lot=mod(float(i),14.)-6.5;
        float x=.65+lot*(.055+.013*row)+.028*(r.x-.5)+.04*row;
        if(row>0. && r.y<.42)continue;
        vec2 q=p-vec2(x,.021+.032*row+.012*(r.y-.5)+.012*sin(x*12.)*row);
        q*=.93+.22*row+.23*r.x;
        vec2 drift=(q+vec2(0.,.015))*vec2(28.,158.);
        c+=vec3(.083,.112,.154)*exp(-dot(drift,drift));
        float wall=1.-smoothstep(.012,.015,max(abs(q.x),abs(q.y+.002)));
        c+=vec3(.095,.043,.024)*wall;
        float b=hash12(vec2(i,51));
        vec3 lamp=mix(vec3(1.,.32,.05),vec3(1.,.76,.38),b*b);
        float d=length(q);
        float roof=q.y+abs(q.x)*.64;
        float tile=smoothstep(.009,.012,roof)*(1.-smoothstep(.015,.018,roof));
        c+=vec3(.085,.117,.151)*tile*(1.-smoothstep(.013,.018,abs(q.x)));
        float pane=1.-smoothstep(.001,.004,max(abs(abs(q.x)-.005),abs(q.y)));
        float lum=2.9*pane+.34*exp(-178.*d)+.053*exp(-57.*d)+.003*exp(-16.*d);
        if(depth>0.){
            float dx=q.x+wave*.064;
            lum+=exp(-abs(dx)*150.-depth*6.)*smoothstep(.08,.31,abs(wave))*1.6;
        }
        c+=lamp*lum*(.17+1.55*b*b);
    }
    return c;
}
vec3 landscape(vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y,p=uv;
    float t=fract(iTime/3.), a=t*TAU_W;
    float depth=-.265-p.y,w=0.;
    if(depth>0.){
        vec2 q=vec2(p.x*9.,-63.)/(depth+.45);
        w=grain(q+vec2(cos(a),sin(a)))-.5;
        w+=.36*(valueNoise(q*vec2(2.,3.)+vec2(sin(a),cos(a)))-.5);
        p.y+=2.*depth+w*(.033+.43*depth);
        p.x+=w*.13*depth;
    }
    vec3 c=mix(vec3(.14,.217,.34),vec3(.001,.004,.022),smoothstep(-.34,.61,p.y));
    c+=vec3(.72,.81,1.)*(.58*stars(p,23.)+.155*stars(p,59.))*smoothstep(-.22,.5,p.y);
    c+=lights(p,t);
    p.y+=.265;
    c=alps(p,c);
    float shore=.024+.145*grain(vec2(4.*p.x,43.))+.085*abs(p.x-.65)+.013*valueNoise(vec2(173.*p.x,29.));
    vec2 bank=vec2(p.x,p.y-shore);
    float forest=max(firs(bank,83.,3.),firs(bank-vec2(.02,.014),122.,7.));
    c=mix(c,vec3(.006,.013,.024)*(.7+.48*grain(p*37.)),max(forest,smoothstep(-.003,.003,-bank.y)));
    float nearShore=.055+.067*grain(vec2(p.x*6.,11.))+.14*max(-p.x-.34,0.);
    vec2 nearBank=vec2(p.x,p.y-nearShore);
    float trees=max(firs(nearBank,41.,21.),firs(nearBank+vec2(.06,.025),32.,41.));
    c=mix(c,vec3(.001,.003,.007),max(trees,smoothstep(-.003,.003,-nearBank.y))*smoothstep(.07,.5,-p.x));
    float spit=.017+.022*grain(p*vec2(13.,175.));
    c+=vec3(.044,.076,.105)*exp(-3.*(p.x-.68)*(p.x-.68))*
        smoothstep(.0,.012,p.y)*(1.-smoothstep(.01,spit+.01,p.y));
    c+=port(p,depth,w);
    if(depth>0.)c=c*(.61-.23*depth)+vec3(.001,.006,.008)*(.7+w);
    c*=1.32-.185*dot(uv,uv);
    return c/(1.+c);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0.);
    vec2 offset=vec2(.125,.375);
    for(int i=0;i<4;i++){
        c+=.25*landscape(fragCoord+offset);
        offset=vec2(offset.y,-offset.x);
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.);
}
