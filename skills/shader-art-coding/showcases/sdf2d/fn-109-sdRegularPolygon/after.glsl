// Rime • stellar dendrite on the outside of a window
// @render time=1.84
const float radius=.98;
const int AA=2;
vec2 spin(vec2 p,float a){
    return mat2(cos(a),sin(a),-sin(a),cos(a))*p;
}
float hex(vec2 p,float r){return sdRegularPolygon(p,r,6);}
// Long prism with 60 degree cuts at both ends.
float prism(vec2 p,float l,float w){
    w=min(w,l*.49);
    p.y-=clamp(p.y,w,l-w);
    return hex(p,w);
}
float ridge(float d,float w){return 1.-smoothstep(0.,w,abs(d));}
// Distance, height of the upper interface, buried air, basal plate
vec4 ice(vec2 p){
    float a=floor(atan(p.x,dot(p,p)>0.?p.y:1.)*3./PI+.5);
    vec2 q=spin(p,a*PI/3.);
    float side=q.x<0.?-1.:1.;
    q.x=abs(q.x);
    float core=hex(p,.277);
    float d=min(core,prism(q,.984,.045));
    float vein=prism(q-vec2(0,.115),.81,.012);
    d=min(d,hex(q-vec2(0,.914),.086));
    d=min(d,hex(q-vec2(0,.402),.104));
    float pocket=abs(hex(q-vec2(0,.91),.046));
    for(int i=0;i<8;i++){
        float k=float(i);
        vec2 seed=hash22(vec2(k,side*(mod(a+3.,6.)+2.)));
        float y=.232+.09*k+.024*(seed.x-.5);
        float l=min(y-.015,1.02-y)*(.62+.33*seed.y);
        if(i==1||i==5)l*=.47;
        float w=.020+.022*seed.x;
        l=min(l,y-.082); // Keep terminal plates inside the 60 degree sector.
        vec2 v=spin(q-vec2(0,y),PI/3.);
        d=min(d,prism(v,l,w));
        vein=min(vein,prism(v,l-.026,.007));
        if(i==2||i==3||i==4){
            vec2 b=spin(v-vec2(0,l*.62),-PI/3.);
            d=min(d,prism(b,l*.34,.016));
            d=min(d,hex(v-vec2(0,l-.044),.044+.025*seed.x));
            pocket=min(pocket,abs(hex(v-vec2(0,l-.044),.027)));
        }
    }
    // A broad second growth terrace and radial inclusions at the seed.
    float inset=hex(p,.161);
    float bead=hex((q-vec2(0,.202))*vec2(1.86,1.),.043);
    float rim=max(0.,-d);
    float h=.012*smoothstep(0.,.017,rim)+.003*ridge(rim-.023,.006);
    h+=.004*ridge(vein,.006)+.005*ridge(q.x,.034);
    h+=.008*smoothstep(.0,.016,-core)+.004*ridge(core+.022,.009);
    h+=.011*smoothstep(0.,.027,-inset)+.005*ridge(inset+.067,.013);
    h+=.006*ridge(inset+.103,.009)-.007*ridge(bead,.009);
    h+=.006*ridge(abs(.866025*q.x-.5*q.y),.020)*smoothstep(.0,.04,-core);
    h+=.002*ridge(rim-.038,.009);
    h+=.0027*valueNoise(p*21.)+.00048*valueNoise(p*86.);
    h-=.004*ridge(pocket,.006);
    float air=min(min(abs(vein),pocket),abs(bead));
    return vec4(d,h,air,core);
}
// Out-of-focus trees and points of sunlight
vec3 windowLight(vec2 p,float t){
    vec2 s=p-vec2(1.14+.18*cos(t),.49+.15*sin(t));
    float sun=exp(-2.08*length(s));
    float tree=fbm(p*vec2(1.7,.83)+.025*sin(t),4);
    vec3 c=mix(vec3(.002,.005,.014),vec3(.024,.102,.154),smoothstep(-.61,.64,tree+.27*p.y));
    c*=.49+.51*smoothstep(-.9,1.,p.y);
    c+=vec3(3.9,1.54,.5)*sun*sun*(1.2+tree);
    for(int i=0;i<62;i++){
        vec2 u=hash22(vec2(i,72));
        float r=.022+.156*hash12(vec2(i,36));
        vec2 pos=(u-.5)*vec2(4.,2.6);
        pos+=.032*vec2(sin(t+u.y*8.),cos(t+u.x*5.));
        float d=length(p-pos)/r;
        vec3 hue=mix(vec3(.09,.28,.52),vec3(2.,1.03,.28),smoothstep(.12,1.,pos.x));
        float blur=.105+.35*hash12(vec2(i,13));
        c+=hue*(1.-smoothstep(1.-blur,1.+blur,d))*(.08+.37*hash12(vec2(i,2)))*(.35+sun);
    }
    return c;
}
vec3 photo(vec2 uv,float t){
    vec2 p=spin(uv+vec2(.196,.015),.38)/radius;
    p.y*=1.04;
    vec3 bg=windowLight(uv,t);
    if(dot(p,p)>1.21)return bg;
    vec2 warp=vec2(valueNoise(p*38.),valueNoise(p*38.+7.))-.5;
    p+=.003*warp;
    vec4 f=ice(p);
    vec2 offset=vec2(.005,.014);
    vec4 back=ice(p+offset);
    float shade=smoothstep(-.036,.046,ice(p+offset*2.).x);
    bg*=.52+.48*shade;
    float wall=1.-smoothstep(-.002,.002,back.x);
    vec3 rim=vec3(.28,.67,.91)*(.032+1.5*ridge(back.x,.004)+.54*ridge(back.x+.009,.003));
    bg=mix(bg,rim,wall);
    if(f.x>.003)return bg;
    vec2 e=vec2(.002,0);
    vec2 slope=vec2(ice(p+e.xy).y-ice(p-e.xy).y,ice(p+e.yx).y-ice(p-e.yx).y)/.004;
    slope+=.10*warp+.016*valueNoiseD(p*114.).yz;
    vec3 n=normalize(vec3(spin(-slope,-.38),1.));
    vec3 v=reflect(vec3(0,0,-1),n);
    vec2 r=refract(vec3(0,0,-1),n,.763).xy;
    vec3 trans=windowLight(uv+1.85*r,t);
    float internal=ridge(back.x,.011)+.68*ridge(back.z,.005)+.43*ridge(back.w+.066,.008);
    trans*=mix(vec3(.72,.9,1.),vec3(.03,.085,.16),min(1.,internal));
    vec3 sun=normalize(vec3(.59+.53*cos(t),.25+.38*sin(t),.62));
    float flash=exp(-28.*max(0.,1.-dot(v,sun)));
    float sky=smoothstep(.29,.82,v.y+.22*sin(t))*smoothstep(-.52,.04,v.z);
    float softbox=exp(-22.*abs(v.x+.52+.29*cos(t)+.38*v.y));
    vec3 spec=vec3(.48,.84,1.)*(sky*2.25+softbox*5.2)+vec3(26.,11.,2.8)*flash;
    // Fine air inclusions trapped between the two plates
    vec2 cell=p*43.;
    vec2 drop=fract(cell)-.5-.46*(hash22(cell)-.5);
    float size=.173*hash12(floor(cell)+11.);
    float bubble=ridge(length(drop)-size,.081)*smoothstep(.077,.14,size);
    trans*=1.-.85*bubble;
    spec+=vec3(.83,1.4,1.7)*bubble*max(0.,-.18+6.*dot(drop,sun.xy));
    vec3 c=trans+spec+vec3(.16,.41,.54)*(.023+internal*.22+ridge(f.z,.003)*.68);
    return mix(c,bg,smoothstep(-.0015,.0015,f.x));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0.);
    for(int i=0;i<AA;i++)for(int j=0;j<AA;j++){
        vec2 pos=fragCoord+(vec2(i,j)+.5)/float(AA)-.5;
        vec2 uv=(2.*pos-iResolution.xy)/iResolution.y;
        c+=tonemapAgX(photo(uv,2.*PI*fract(iTime/3.))*1.23*exp(-.33*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(c/float(AA*AA))+ditherTPDF(fragCoord,0),1.);
}
