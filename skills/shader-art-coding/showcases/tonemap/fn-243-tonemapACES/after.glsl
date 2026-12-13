// Canopy light | Morpho
// @render time=1.2
const float exposure = 1.6;
float sq(float a){return a*a;}
float g(float a){return exp(-a*a);}
float fillShape(float d){return 1.-smoothstep(-.002,.002,d);}
float grain(vec2 p){return valueNoise(p)-.5;}
float lineSeg(vec2 p,vec2 a,vec2 b){
    vec2 v=b-a;
    return length(p-a-v*clamp(dot(v,p-a)/dot(v,v),0.,1.));
}
vec3 forest(vec2 p,float t){
    vec2 q=p+.028*vec2(sin(t),cos(t));
    float n=valueNoise(q*1.8)+.48*valueNoise(q*5.)+.15*valueNoise(q*11.);
    vec3 col=mix(vec3(.004,.013,.022),vec3(.072,.18,.135),n*n*.45);
    for(int i=0;i<38;i++){
        vec2 id=vec2(float(i),39.);
        vec2 c=(hash22(id)-.5)*vec2(4.,2.4);
        float r=.024+.14*hash12(id+2.);
        float b=length(q-c)/r;
        col+=vec3(1.,.64,.22)*sq(hash12(id+8.))*(1.-smoothstep(.72,1.21,b)+.17*g((b-.85)*8.))*.93*smoothstep(-.4,1.5,c.x+c.y);
    }
    return col;
}
// Water beads cast a soft shadow and concentrate skylight at the far rim.
vec3 dew(vec3 leaf,vec2 p,float radius){
    vec2 z=p/radius;
    z.y*=1.1;
    float r=length(z);
    if(r>2.2)return leaf;
    vec2 L=vec2(.76,.65);
    vec3 base=leaf*(1.-.73*g(length(z+.55*L)*1.21));
    float h=sqrt(max(0.,1.-r*r));
    vec3 wet=leaf*(.22+.62*h-.2*dot(z,L));
    wet+=vec3(.38,.54,.55)*pow(1.-h,3.);
    wet+=vec3(.67,.89,.21)*g(length(z+.56*L)*3.7);
    wet+=vec3(5.,4.7,3.9)*g(length(z-.43*L)*6.7);
    wet+=vec3(.58,.77,.86)*g((r-.75)*11.)*smoothstep(.28,.76,dot(z,L));
    return mix(base,wet,fillShape((r-1.)*radius));
}
// Lanceolate leaf with a folded lamina. Vein coordinates follow the rib.
vec3 perch(vec3 bg,vec2 p,float tilt){
    vec2 q=mat2(.57,-.822,.822,.57)*p;
    q.y+=.075*sq(q.x)+.05;
    float w=.46+.1*cos(2.*q.x)-.13*q.x;
    float edge=abs(q.y)-w+.016*grain(q*24.)+.004*grain(q*136.);
    if(edge>.01)return bg;
    float x=q.x-abs(q.y)*(.98+.43*q.x)-.49*sq(q.y);
    float k=7.*x+.21*grain(vec2(4.*x,0.))+.038*grain(q*19.);
    float vein=fract(k+.5)-.5;
    float fine=grain(vec2(197.*x,q.y*14.));
    float rib=g(q.y*54.);
    float a=.36*grain(q*9.)+.24*grain(q*37.)+.13*grain(q*154.)+.31*fine;
    a+=.21*g(vein*12.)-.28*g((vein-.09)*9.)+.12*cos(6.283*vein);
    vec3 col=mix(vec3(.028,.086,.037),vec3(.17,.28,.052),smoothstep(-.08,.25,q.y));
    col*=exp(a);
    col+=vec3(.22,.36,.21)*g((q.y-.23+.07*sin(q.x*9.)+.09*fine)*7.)*exp(2.*a);
    col=mix(col,vec3(.41,.49,.103)*(.8+.4*grain(q*63.)),rib);
    col+=vec3(.31,.26,.068)*g(edge*160.);
    // Project the two lobes away from the high right key.
    float pen=.045+abs(p.x)*sin(tilt)*.32;
    vec2 s=p+vec2(.11,.16)*(.39+abs(p.x)*sin(tilt)*2.);
    float wing=length(vec2((abs(s.x)-.52*cos(tilt))/.89,(s.y-.04)/.63));
    float shadow=1.-smoothstep(.79-pen,1.+pen,wing);
    col*=1.-.83*shadow;
    col*=1.-.84*g((p.x+.023)*14.)*g(p.y*3.);
    col=dew(col,p-vec2(-.798,-.83),.058);
    col=dew(col,p-vec2(-.866,-.78),.019);
    col=dew(col,p-vec2(-.69,-.865),.012);
    col=dew(col,p-vec2(.492,.842),.037);
    col=dew(col,p-vec2(.58,.888),.017);
    return mix(bg,col,1.-smoothstep(-.005,.005,edge));
}
// Each wing has a discal cell, a set of curved ribs and a dark scalloped margin.
vec3 fan(vec3 bg,vec2 p,float shine,float side,bool fore){
    p.y-=fore?.085:.025;
    float a=atan(p.y,max(.00001,p.x)),r=length(p);
    float u=fore?(a+.39)/1.11:(a+1.46)/1.52;
    if(u<=0. || u>=1. || r<.012)return bg;
    float cell=u*(fore?10.:9.)+.39*sin(5.*u+1.8*r)+.53*r+.14*sin(9.*u-2.*r);
    float v=fract(cell)-.5;
    float R=fore?1.01+.82*smoothstep(.02,.88,u):.68+.415*sin(2.83*u);
    R*=pow(1.-pow(abs(2.*u-1.),fore?4.:2.6),fore?.41:.35);
    R-=(fore?.012:.031)*cos(6.283185*cell);
    vec2 seed=p+side*4.;
    float micro=grain(seed*170.);
    float m=grain(seed*17.);
    float d=r-R+.008*micro+.018*m;
    if(d>.003)return bg;
    float f=r/max(.01,R);
    float tex=grain(vec2(74.*r,320.*a+side*41.));
    float center=u-(fore?.68:.55)+.048*sin(5.*r);
    float end=fore?.74:.47;
    float dc=length(vec2((r-.14)/end,center/.185))-.87;
    float dist=min(abs(dc)*.22,max((.5-abs(v))*r*.116,-dc*.22));
    float vein=g(dist*200.);
    float relief=sin(6.283*v)*smoothstep(-.14,.04,dc);
    float scales=grain(vec2(146.*r+sin(83.*a),258.*a+side*71.));
    float pigment=f+.087*m+.062*tex+.045*micro+.16*v*v;
    float limit=fore?.84-.19*smoothstep(.62,.91,u):.83;
    float band=1.-smoothstep(limit-.086,limit+.026,pigment);
    float angle=shine+.52*(u-.57)-.17*f+.075*relief+.062*m;
    float light=g(angle*4.8);
    vec3 blue=mix(vec3(.003,.004,.49),vec3(.002,.47,1.28),smoothstep(.04,.65,u+.17*relief+.22*m));
    blue=mix(blue,vec3(.004,.012,2.55),g((u-.38+.045*m+.014*tex)*5.4));
    vec3 ink=vec3(.023,.016,.014)+vec3(.028,.021,.016)*f*f;
    vec3 col=mix(ink,blue*(.24+4.2*light)*(.79+.21*cos(6.283*v)),band);
    // Broken ivory subapical windows and the much smaller marginal lunules.
    float spot=length(vec2((v+.045)/.29,(f-.81+.055*v)/.038));
    float spots=fore?(1.-smoothstep(.63,1.14,spot+.43*tex+.31*m))*smoothstep(.56,.74,u):0.;
    spots+=.73*(1.-smoothstep(.54,1.19,length(vec2(v/.24,(d+.075+.052*abs(v))/.014))+.6*tex));
    col=mix(col,vec3(.99,.81,.52)*(.4+.71*light),spots);
    col*=exp(.72*tex+.88*m+.98*scales+.43*micro)*(1.-.92*vein)*(1.-.43*g(dist*52.));
    col+=vec3(.05,.104,.14)*g((dist-.006)*420.)*light;
    col+=vec3(.74,.45,.17)*g(d*234.)*(.57+.41*cos(cell*6.28)+.41*tex);
    col*=smoothstep(.01,.43,r);
    if(!fore)col*=1.-.88*smoothstep(-.54,-.27,a);
    return mix(bg,col,fillShape(d));
}
vec3 insect(vec3 col,vec2 p,float side,float t){
    float x=p.x,y=p.y;
    float h=clamp((y-.17)/.43,0.,1.);
    float wire=x-.023-(.32+.039*sin(t+.7*side))*h*h-.046*h;
    float tip=.004+.008*g((h-.96)*26.);
    float antenna=length(vec2(wire*.69,y-.17-.43*h))-tip;
    col=mix(col,vec3(.012,.009,.006)+vec3(.51,.34,.14)*g((wire-side*.004)*600.),fillShape(antenna));
    float leg=min(lineSeg(p,vec2(.021,.088),vec2(.113,.205)),lineSeg(p,vec2(.113,.205),vec2(.155,.29)));
    float foot=lineSeg(p,vec2(.155,.29),vec2(.186,.299));
    col*=1.-.57*g(foot*90.)-.31*g(leg*51.);
    col=mix(col,vec3(.021,.014,.009)+vec3(.28,.17,.05)*g((leg-.004)*720.),fillShape(min(leg,foot)-.006));
    float hair=grain(vec2(240.*x,169.*y-62.*x));
    float segment=fract(18.*y+.12*sq(x*19.));
    float w=.041*sqrt(max(0.,1.-sq((y+.153)/.326)))*(.97+.07*sin(6.28*segment));
    float z=x/max(w,.001);
    vec3 shell=vec3(.012,.014,.02)+vec3(.04,.11,.147)*g((z-.6)*4.)*(.61+.38*sin(6.283*segment));
    shell+=vec3(.34,.24,.105)*g((z-.81)*9.)*g((segment-.32)*5.);
    col=mix(col,shell*exp(.65*hair),fillShape(x-w+.004*hair)*smoothstep(.0,.009,w));
    float fur=grain(vec2(x*313.-abs(y)*44.,y*37.))+hair;
    float chest=length(vec2(x,(y-.042)*.56))-.07-.019*fur;
    vec3 fluff=vec3(.015,.019,.024)+vec3(.023,.107,.146)*g((x-.039)*68.);
    fluff+=vec3(.49,.27,.084)*g((chest+.009)*166.)*(.6+.35*side);
    col=mix(col,fluff*exp(1.81*fur),fillShape(chest));
    col=mix(col,vec3(.024,.028,.026)*exp(fur),fillShape(length(p-vec2(0.,.173))-.046-.005*hair));
    vec2 eye=(p-vec2(.037,.179))/.029;
    vec3 lens=vec3(.011,.008,.007)+vec3(.064,.054,.034)*g((length(eye)-.83)*6.);
    lens+=vec3(1.31,1.17,.98)*g(length(eye-vec2(.31*side,.36))*5.);
    return mix(col,lens,fillShape((length(eye)-1.)*.029));
}
vec3 scene(vec2 p,float t){
    vec3 col=forest(p,t);
    p.y+=.104;
    p=mat2(.9968,.080,-.080,.9968)*p;
    float side=sign(p.x);
    float tilt=.535+.315*cos(t+.18*sin(t));
    col=perch(col,p,tilt);
    p.x=abs(p.x);
    float angle=tilt+.023*side;
    vec2 q=vec2(p.x/cos(angle),p.y);
    q.y-=q.x*.054*sin(angle);
    float shine=angle-.46+side*.125;
    vec2 hind=q;
    hind.x*=1.+.033*sin(t);
    col=fan(col,hind,shine+.07-.04*sin(t),side,false);
    col=fan(col,q,shine,side,true);
    return insect(col,p,side,t);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float t=6.2831853*fract(iTime/3.);
    vec3 sum=vec3(0.);
    for(int i=0;i<9;i++){
        vec2 p=(2.*(fragCoord+(vec2(i%3,i/3)-1.)/3.)-iResolution.xy)/iResolution.y;
        vec3 hdr=scene(1.12*p,t)*exp(-.28*dot(p,p));
        sum+=tonemapACES(exposure*hdr);
    }
    fragColor=vec4(linearToSrgb(sum/9.)+ditherTPDF(fragCoord,0),1.);
}
