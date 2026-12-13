// Forest light | 3 second loop
const float zoomE=1.25;
const float lift=.29;
// zoomE sets vertical coverage. lift sets angular excursion in radians.
float phase;
float softE(float d,float w){return 1.-smoothstep(-w,w,d);}
float sqE(float x){return x*x;}
// k = 0 hind, 1 fore. The local x direction is the outward tangent.
float wing(vec3 ro,vec3 rd,float s,float k,out vec2 q,out vec3 n){
 float a=.39+lift*(.78*cos(phase)+.22*cos(2.*phase-.45))+.028*s*sin(phase)+k*(.042+.018*sin(phase));
 n=vec3(-s*sin(a),0,cos(a));
 vec3 base=vec3(0,.055*k,.14+.012*k);
 float t=iPlane(ro,rd,n,-dot(base,n));
 vec3 p=ro+t*rd-base;
 q=vec2(s*p.x/cos(a),p.y);
 return t;
}
// Polar fan. The outer scallops follow the ends of the radial veins.
vec4 outline(vec2 q,float k){
 float a=atan(q.y,max(.00001,q.x));
 float l=length(q);
 float v=mix(6.4*a+.57*l*l,8.6*a-.51*l*l,k)+.16*sin(8.*a+3.*l);
 float R=mix(.89+.21*cos(2.*a+1.35)-.38*smoothstep(-.58,.38,a)-.39*smoothstep(1.15,1.72,-a),
 1.69-.86*smoothstep(.4,.85,a)-.67*smoothstep(.66,1.62,a)-.85*smoothstep(-.44,.51,.41-a),k);
 R+=.013*cos(v*6.2831853)+.007*sin(42.*a);
 float d=max(l-R,max(-q.x,mix(q.y-.16,.39*(-q.x)-q.y-.11,k)));
 return vec4(d,l/R,v,a);
}
vec3 membrane(vec4 f,vec2 q,vec3 n,vec3 rd,vec3 L,float k,float s){
 float r=f.y;
 float u=f.z;
 float grit=valueNoise(q*210.+s*15.);
 float mott=valueNoise(q*34.);
 float j=.029*(grit-.5)+.045*(mott-.5);
 float v=abs(fract(u+.25)-.5);

 float vein=(.5-v)*length(q)*.13;
 // The long discal cell interrupts the radial ribs
 float centre=abs(f.w-mix(-.74,.17,k)+.12*r)-.215;
 vec2 border=vec2(centre*length(q),length(q)-mix(.44,.73,k)+.08*sin(5.*f.w))+.078;
 float edge=length(max(border,0.))+min(0.,max(border.x,border.y))-.078;
 vein=min(abs(edge),max(vein,-edge));
 float band=.84-.17*k*smoothstep(.08,.52,f.w)+.055*cos(9.*f.w)+.04*cos(6.28*u)+j;
 float ink=smoothstep(band-.06,band+.01,r);
 ink=max(ink,softE(vein-.007-j*.09,.004));
 float speck=length(vec2(v*.152,(r-.918+.016*sin(15.*f.w))*1.12));
 float spots=softE(speck-.015-.009*sin(floor(u+.25)*7.7)-j*.33,.004);
 spots+=k*softE(length(vec2(v*.126,(r-.738)*.65))-.031-j*.38,.005)*smoothstep(.19,.36,f.w);
 float incidence=clamp(dot(n,normalize(L-rd)),0.,1.);
 vec3 blue=mix(vec3(.026,.024,.31),vec3(.003,.48,.76),smoothstep(.68,1.06,incidence+.08*cos(6.28*u)+j+.085*sin(6.*r+3.*f.w)));
 blue*=.48+.62*incidence+.24*cos(4.*f.w+3.*r)+.14*sin(18.*u);
 vec3 black=vec3(.017,.011,.011)*(.6+.8*mott);
 vec3 c=mix(blue,black,ink)+spots*vec3(.82,.72,.5);
 c=mix(c,vec3(.016,.012,.008),softE(r-.18-j,.145));
 // Narrow rows of scales radiating from the hinge
 float rows=valueNoise(vec2(f.w*370.,length(q)*66.)+s);
 c*=.28+.29*mott+.58*grit+.56*rows;
 c*=.55+.48*smoothstep(.12,.67,r);
 c+=vec3(.02,.095,.12)*pow(rows,5.)*incidence*(1.-.76*ink);
 c+=vec3(.17,.11,.046)*pow(rows,4.)*ink;
 c*=.28+max(dot(n,L),0.);
 c+=vec3(.32,.4,.45)*pow(incidence,24.)*(.02+grit*.04);
 c+=vec3(.35,.26,.15)*softE(abs(f.x)-.003,.003)*grit;
 return c;
}
float leaf(vec2 p){
 float x=p.x-.52*p.y+.12*sin(2.*p.y);
 float y=p.y+.53*p.x;
 float a=y-.66*abs(x)-.23*x*x+.04*sin(7.*x+3.*y);
 float ribs=abs(fract(2.8*a+.15*sin(5.*a))-.5);
 float fine=abs(fract(18.*a+.34*valueNoise(p*11.))-.5);
 return .045*exp(-24.*abs(x))+.004*exp(-11.*ribs)+.00048*exp(-8.*fine)+.002*valueNoise(p*47.)+.011*valueNoise(p*6.);
}
vec3 foliage(vec2 p,vec3 L){
 float h=leaf(p);
 vec3 n=normalize(vec3(h-leaf(p+vec2(.006,0)),h-leaf(p+vec2(0,.006)),.009));
 float light=.15+max(0.,dot(L,n));
 float m=valueNoise(p*3.)+.32*valueNoise(p*13.);
 vec3 c=mix(vec3(.004,.033,.026),vec3(.081,.15,.021),m*m);
 c+=vec3(.24,.23,.035)*smoothstep(.016,.055,h);
 c*=light*(.23+1.1*smoothstep(.25,.8,valueNoise(p*1.6+3.)));
 return c*vec3(.61,.78,.85)+.022*pow(max(0.,dot(n,normalize(L+vec3(0,0,1)))),13.);
}
float segE(vec2 p,vec2 a,vec2 b){
 vec2 d=b-a;
 return length(p-a-d*clamp(dot(p-a,d)/dot(d,d),0.,1.));
}
// Water beads: cap normal, refracted lamina, skylight, and light concentrated at the far rim.
vec3 wetLeaf(vec2 p,vec3 L){
 vec3 c=foliage(p,L);
 for(int i=0;i<2;i++){
   float pitch=i==0?.54:.215;
   vec2 id=floor(p/pitch);
   vec2 seed=hash22(id+float(i)*18.);
   float radius=pitch*(.028+.14*pow(hash12(id+11.),3.));
   vec2 center=(id+.29+.42*seed)*pitch;
   if(length(center)<.54||hash12(id+46.)<.69)continue;
   vec2 v=(p-center)/radius;
   v.y*=1.05;
   float r=length(v);
   if(r>1.7)continue;
   float blur=min(.65,.009/radius);
   c*=1.-.69*softE(length(v+.71*L.xy)-.93,.34+blur);
   vec3 normal=normalize(vec3(v,sqrt(max(.001,1.-dot(v,v)))));
   vec3 lens=foliage(center-.58*radius*v,L)*(.39+.57*r);
   lens+=vec3(.33,.49,.17)*exp(-7.*sqE(length(v+L.xy)-.14))*smoothstep(.4,.9,r);
   lens+=vec3(.12,.17,.18)*pow(1.-normal.z,3.);
   lens+=vec3(1.7,1.57,1.24)*pow(max(0.,dot(normal,normalize(L+vec3(0,0,1)))),86./(1.+4.*blur));
   c=mix(c,lens,softE(r-1.,blur));
   if(r<1.3)break;
 }
 return c;
}
vec3 insect(vec3 c,vec3 ro,vec3 rd,vec3 L){
 vec2 p=(ro+rd*iPlane(ro,rd,vec3(0,0,1),-.19)).xy;
 if(abs(p.x)>.55||abs(p.y)>.84)return c;
 float s=sign(p.x);
 p.x=abs(p.x);
 float y=clamp((p.y-.285)/.48,0.,1.);
 vec2 thread=vec2(.026+y*(.16+.125*y+.032*sin(phase+s)),.285+.48*y);
 float d=length(p-thread)-.004-.008*smoothstep(.88,.99,y);
 c=mix(c,vec3(.017,.009,.004),softE(d,.002));
 for(int i=0;i<3;i++){
   float j=float(i)-1.;
   vec2 a=vec2(.04,.12+j*.063),b=vec2(.148,.13+.19*j),e=vec2(.21+.055*j,.16+.31*j);
   float leg=min(segE(p,a,b)-.009,segE(p,b,e)-.005);
   c=mix(c,vec3(.013,.009,.007),softE(leg,.002)*smoothstep(.31,.39,p.y));
 }
 float best=100.;
 for(int i=0;i<4;i++){
   vec3 centre=vec3(0,.105,.186),radius=vec3(.085,.161,.08);
   if(i==0){centre=vec3(0,-.21,.17);radius=vec3(.054,.263,.057);}
   if(i==2){centre=vec3(0,.273,.185);radius=vec3(.065,.063,.062);}
   if(i==3){centre=vec3(.051*s,.28,.21);radius=vec3(.032,.043,.035);}
   vec3 o=(ro-centre)/radius,v=rd/radius;
   float b=dot(o,v)/dot(v,v);
   vec3 m=o-b*v;
   float disc=1.-dot(m,m);
   if(disc<=0.)continue;
   float t=-b-sqrt(disc/dot(v,v));
   if(t>=best) continue;
   best=t;
   vec3 z=o+t*v,n=normalize(z/radius);
   float hairs=valueNoise(p*vec2(410,81));
   float joint=abs(fract(17.*p.y+.19*z.z+.056*hairs)-.5);
   float stripe=softE(joint-.052,.064)*(.2+.78*abs(z.x));
   float dots=softE(length(vec2(p.x-.047,mod(p.y,.051)-.025))-.011,.004);
   vec3 fur=vec3(.027,.018,.014)*(.25+2.*hairs)+vec3(.73,.64,.43)*(i==0?.21*stripe:dots*(.51+.6*hairs));
   if(i==0)fur*=.52+.74*smoothstep(.08,.21,joint);
   if(i==3) fur=vec3(.021,.012,.007);
   c=fur*(.26+max(dot(n,L),0.)) +vec3(.46,.61,.72)*pow(max(0.,dot(n,normalize(L-rd))),i==3?38.:9.)*(i==3?1.3:.19*hairs);
 }
 return c;
}
// Trace the leaf to the key light and the eye to each moving panel.
// Keep the closest camera hit, then account for forewing occlusion.
vec3 shot(vec2 uv){
 uv=mat2(.985,-.173,.173,.985)*uv*zoomE+vec2(.045,.083);
 vec3 ro=vec3(0,-2.4,7),rd=normalize(vec3(uv.x,uv.y*.946+2.4,uv.y*.324-7.));
 float t=iPlane(ro,rd,vec3(0,0,1),0.);
 vec3 p=ro+t*rd,L=normalize(vec3(-.86,.48,1));
 vec3 col=wetLeaf(p.xy,L);
 float shade=1.;
 vec3 front=vec3(0);
 bool hit=false;
 for(int i=0;i<4;i++){
    float s=i<2?-1.:1.,k=float(i%2);
    vec2 q;vec3 n;
    float st=wing(p,L,s,k,q,n);
    if(st>0.) shade=min(shade,1.-.81*softE(outline(q,k).x,.02+.17*st));
    float wt=wing(ro,rd,s,k,q,n);
    vec4 f=outline(q,k);
    if(wt>0.&&wt<t&&f.x<0.){
        front=membrane(f,q,n,rd,L,k,s);
        t=wt;hit=true;
        if(k<.5){
          vec3 pos=ro+rd*wt;
          float dt=wing(pos,L,s,1.,q,n);
          if(dt>0.)front*=1.-.73*softE(outline(q,1.).x,.014+.22*dt);
        }
    }
 }
 col*=shade*(1.-.76*exp(-7.*length(p.xy*vec2(1,.48))));
 float bodyShadow=exp(-9.*length((p.xy+L.xy*.19)*vec2(1.,.35)));
 col*=1.-.92*bodyShadow;
 return insect(hit?front:col,ro,rd,L);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
 phase=6.2831853*fract(iTime/3.);
 vec3 total=vec3(0);
 for(int i=0;i<4;i++){
    vec2 uv=(2.*(fragCoord+vec2(i%2,i/2)*.5-.25)-iResolution.xy)/iResolution.y;
    total+=tonemapAgX(shot(uv)*1.48*exp(-.34*dot(uv,uv)));
 }
 fragColor=vec4(linearToSrgb(total*.25)+ditherTPDF(fragCoord,0),1);
}
