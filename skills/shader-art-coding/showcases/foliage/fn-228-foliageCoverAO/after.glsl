// Between showers — a seven-spot tests the spring of a moss cushion.
// @render time=0.5
// @variant DEBUG_MODE=5
// @variant DEBUG_MODE=6
#define DEBUG_MODE 0 // 5 pressure | 6 ambient throughput
const float MIN_AO = .13;
const float MAG = 1.42;
float wave, lean;
mat2 turn(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}
float sq(float a){return a*a;}
float sat1(float x){return clamp(x,0.,1.);}
float gauss1(float x){return exp(-x*x);}
float ramp(float x,float w){return smoothstep(-w,w,x);}
vec2 anchor(float x){return vec2(x*116.+7.,109.-6.*x);}
float trail(vec2 p){
    float y=35.*sin(p.x*.016)+.17*p.x;
    float drift=16.*(valueNoise(p*.049)-.5)+26.*(valueNoise(p*.023)-.5);
    float width=86.+9.*lean*exp(-sq((p.x-32.)/80.));
    float pressure=(1.-smoothstep(11.,width,abs(p.y-y)+drift))*(1.-smoothstep(61.,165.+lean*12.,p.x));
    vec2 local=turn(-.32)*(p-vec2(55,9));
    local.y=abs(local.y);
    for(int i=-1;i<=1;i++){
        float x=float(i);
        float load=.68+.29*lean*x;
        float d=length(local-anchor(x))+.22*drift;
        pressure=max(pressure,load*(1.-smoothstep(2.,18.+14.*load,d)));
    }
    return pressure;
}
// One radial spray. Evaluate the nearest lanceolate leaf in polar coordinates.
// Midrib and cupped halves use the same longitudinal coordinate as the outline.
vec3 cushion(vec2 p,float ao,float blur){
    float patchiness=valueNoise(p*.022);
    float sun=smoothstep(.24,.76,valueNoise(.009*p+vec2(3,1)+.034*vec2(cos(wave),sin(wave))));
    vec3 c=vec3(.008,.018,.006)*(.5+valueNoise(p*.34));
    float grain=mix(valueNoise(p*1.18),.5,smoothstep(.16,.78,blur));
    for(int k=0;k<4;k++){
        float s=6.+5.8*float(k);
        vec2 g=turn(.78*float(k))*p/s+float(k)*31.;
        for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){
            vec2 id=floor(g)+vec2(i,j);
            vec3 r=hash32(id);
            vec2 v=g-id-.19-.62*r.xy;
            float d=length(v);
            if(d>1.18)continue;
            float size=.59+.51*r.z;
            if(k==3)size*=smoothstep(.22,.67,patchiness+.3*r.x);
            if(d>size+.07)continue;
            float count=6.+floor(r.x*5.);
            float stepA=6.2831853/count;
            float angle=atan(v.y,v.x+1.e-7)+r.z*6.28+d*(r.y-.5)*.91;
            float index=floor(angle/stepA+.5);
            vec3 seed=hash32(id+vec2(31.,17.)*mod(index,count));
            float span=size*(.51+.49*seed.x);
            float t=d/max(span,.001);
            float x=(angle/stepA-index)*2.;
            float halfWidth=(.52+.44*seed.y)*(1.-sq(1.65*(t-.37)))*(.95-.35*t);
            float edge=min((halfWidth-abs(x))*d*stepA*.5,span-d)*s;
            // Suppress subpixel polar detail beyond the focal strip.
            edge=mix(edge,(size*.62-d)*s-1.,.52*smoothstep(.4,1.23,blur));
            float aa=(.39+blur)/MAG;
            if(edge < -aa || t>1.14)continue;
            float u=x/max(.12,halfWidth);
            float rib=gauss1(u*5.);
            float side=sin(index*stepA-r.z*6.28+.78*float(k)-.8);
            float focus=1.-smoothstep(.23,.91,blur);
            float fold=mix(.68,.6+.39*side*tanh(u*4.)+.35*rib,focus);
            vec3 leaf=mix(vec3(.014,.086,.036),vec3(.22,.35,.026),sat1(.52*patchiness+.6*seed.z+.3*r.z-.22));
            leaf*= (.18+1.27*t*t)*fold*(.67+.65*grain);
            leaf+=vec3(.28,.32,.044)*pow(sat1(t),4.)*.5;
            float glint=gauss1((side+.41)*9.)*gauss1((u-.46)*4.)*seed.z;
            leaf+=vec3(.54,.73,.53)*glint*focus;
            c=mix(c,leaf,ramp(edge,aa)*smoothstep(1.,1.14,2.14-t));
        }
    }
    vec3 ambient=vec3(.19,.39,.62);
    c*=ambient+vec3(2.92,2.17,.98)*sun;
    // Condensation on the cushion. The raised cap collects a small
    // inverted sky image, with transmitted light focused at the far rim.
    vec2 grid=p/32.;
    vec3 drop=hash32(floor(grid)+137.);
    vec2 offset=grid-floor(grid)-.25-.5*drop.xy;
    float radius=.046+.116*pow(drop.z,9.);
    vec2 v=offset/radius;
    float dist=length(v);
    if(dist<2. && drop.z>.49){
        float penumbra=(.015+blur*.028)/radius;
        float visibility=1.-smoothstep(.14,.95,penumbra);
        c*=1.-visibility*.68*(1.-smoothstep(.54,1.32,length(v-vec2(.37,-.38))));
        vec3 wet=c*(.44+2.7*gauss1(length(v-vec2(.38,-.42))/.43));
        wet+=vec3(.45,.66,.91)*(.045+.4*gauss1((dist-.84)/.13))*sat1(.5+v.y);
        float spread=sqrt(.04+sq(penumbra));
        wet+=vec3(1,.97,.8)*(.18+sun)*(.29/sq(spread))*gauss1(length(v-vec2(-.33,.44))/spread);
        wet+=vec3(.73,.94,.18)*sun*gauss1(length(v-vec2(.45,-.5))/.24);
        c=mix(c,wet,visibility*ramp(1.-dist,penumbra));
    }
    return c*ao;
}
// Local segment distance and position along the bone
vec2 bone(vec2 p,vec2 a,vec2 b){
    vec2 v=b-a;
    float t=sat1(dot(p-a,v)/max(dot(v,v),.001));
    return vec2(length(p-a-v*t),t);
}
vec3 limb(vec3 c,vec2 p,vec2 a,vec2 b,float r,float endR){
    vec2 d=bone(p,a,b);
    float w=mix(r,endR,d.y);
    float h=bone(p+vec2(.5,-.62)*w,a,b).x;
    vec3 enamel=vec3(.008,.005,.003)+vec3(.13,.16,.19)*gauss1(h/(.29*w))*(.4+.6*sq(sin(7.*d.y)));
    return mix(c,enamel,ramp(w-d.x,.44));
}
// Sky gaps and warm leaf bounce reflected in the chitin
vec3 varnish(vec3 n,vec3 albedo,float rough){
    vec3 R=reflect(vec3(0,0,-1),n);
    float canopy=valueNoise(R.xy*4.+R.z*2.)*.65+.35*valueNoise(R.xy*14.);
    float window=ramp(R.y+.35-.62*canopy,rough);
    float panel=ramp(.18-abs(R.x+.47+.19*R.y),rough)*smoothstep(.12,.67,R.y);
    float fres=.036+.75*pow(1.-sat1(n.z),4.);
    vec3 sky=vec3(.57,.76,1.)*(.035+window*(.1+.86*canopy)*smoothstep(.18,.63,canopy)+panel*4.6*smoothstep(.29,.53,canopy));
    sky+=vec3(.32,.46,.12)*smoothstep(.36,.89,-R.y)*canopy;
    float sun=length(R-normalize(vec3(-.56,.79,.31)));
    sky+=vec3(1,.9,.69)*(78.*gauss1(sun/.088)+6.*gauss1(sun/.29));
    float diffuse=sat1(dot(n,normalize(vec3(-.48,.78,.64))));
    return albedo*(vec3(.118,.175,.23)+vec3(1.68,1.4,.96)*diffuse)+sky*fres;
}
vec3 beetle(vec2 p,vec3 c){
    vec2 shift=vec2(8.*lean,2.*sin(2.*wave));
    vec2 b=p-shift;
    float side=sign(p.y);
    vec2 q=vec2(b.x,b.y*side);
    float shadow=length((b-vec2(26,-33))/vec2(118,96));
    c*=.13+.87*smoothstep(.76,1.45,shadow);
    c*=.31+.69*smoothstep(.8,1.21,length(b/vec2(125,96)));
    for(int i=-1;i<=1;i++){
        float x=float(i);
        vec2 root=vec2(x*66.+19.,43.);
        vec2 joint=vec2(x*101.+9.,86.-3.*x+5.*lean*x);
        vec2 foot=anchor(x)-shift*vec2(1,side);
        vec2 toe=foot+vec2(11.*x+5.,11.);
        c*=.33+.67*smoothstep(0.,7.,bone(q,foot,toe).x);
        c*=.45+.55*smoothstep(0.,12.,bone(q-vec2(4,-5.*side),joint,foot).x);
        c=limb(c,q,root,joint,5.,3.4);
        c=limb(c,q,joint,foot,2.,3.);
        for(int j=1;j<=5;j++){
            vec2 barb=mix(joint,foot,.12*float(j)+.23);
            c=limb(c,q,barb,barb+vec2(4.,2.-x),.53,.09);
        }
        c=limb(c,q,foot,toe,2.,1.);
        vec2 claw=toe+vec2(4.*x+1.,3.);
        c=limb(c,q,toe,claw,1.34,.62);
        c=limb(c,q,claw,claw+vec2(2.,1.-x),.73,.26);
        c=limb(c,q,toe,toe+vec2(4.*x-1.,4.),.81,.24);
    }
    vec2 elbow=vec2(146,30.+6.*sin(2.*wave+side));
    vec2 tip=elbow+turn(.31*sin(2.*wave+side))*vec2(16,16);
    c=limb(c,q,vec2(126,14),elbow,1.7,.93);
    c=limb(c,q,elbow,tip,.88,1.18);
    c=limb(c,q,tip,tip+(tip-elbow)*.28,1.9,1.26);
    // Head, compound eyes, pronotum, then the two wing cases
    for(int k=0;k<4;k++){
        vec2 u=(b-vec2(119,0))/vec2(23,35);
        if(k==1)u=(q-vec2(129,24))/vec2(8,9);
        if(k==2)u=(b-vec2(77,0))/vec2(48,66);
        if(k==3)u=(b+vec2(6,0))/vec2(107,92);
        if(k==3)u.y*=1.+.09*u.x;
        float d=length(u);
        float aa=k==1?.066:(k==3?.005:.016);
        if(d>1.+aa)continue;
        vec3 n=vec3(u,sqrt(max(0.,1.-d*d)));
        if(k==1)n.y*=side;
        vec3 pigment=vec3(.005,.004,.004);
        vec3 pores=valueNoiseD(b*1.04);
        if(k==0&&length((q-vec2(134,11))/vec2(4,6))<1.)pigment=vec3(.63,.53,.31);
        if(k==2){
            float cream=length((q-vec2(110,48))/vec2(21,26))+.1*sin(q.y*.24)+.07*pores.x;
            pigment=mix(vec3(.86,.74,.49),pigment,ramp(cream-1.,.05));
        }
        if(k==3){
            float seam=b.y-3.*n.z-1.7*lean*n.z;
            vec2 m=vec2(b.x,abs(seam));
            float spot=min(min(length((m-vec2(-56,33))*vec2(1.04,.94))-17.,length((m-vec2(6,65))*vec2(.82,1.26))-16.),
                           min(length((m-vec2(38,32))*vec2(.95,1.01))-18.,length((m-vec2(79,0))*vec2(1.16,.91))-17.));
            spot+=1.8*(valueNoise(b*.25)-.5)+.6*sin(b.x*.46);
            vec3 red=mix(vec3(.42,.004,.001),vec3(1.25,.041,.002),.38+.31*valueNoise(b*.047)+.24*d);
            pigment=mix(pigment,red,ramp(spot,.94)*ramp(abs(seam)-.64,.54));
            n.y-=.16*sign(seam)*gauss1((abs(seam)-1.1)/.86);
            n.xy+=.008*valueNoiseD(b*.13).yz;
            pigment*=.87+.21*pores.x;
        }
        n=normalize(n+vec3(pores.yz*(k==3?.011:.05),.001));
        vec3 col=varnish(n,pigment,k==3?.095:.15);
        if(k==3){
            float groove=b.y-3.*sqrt(max(0.,1.-d*d))-1.7*lean*sqrt(max(0.,1.-d*d));
            col*=1.-.85*gauss1(groove/.68);
            col*=.38+.62*smoothstep(0.,.054,1.-d);
        }
        if(k==2)col*=.21+.79*smoothstep(.95,1.12,length((b+vec2(6,0))/vec2(107,89)));
        if(k<2)col*=.34+.66*smoothstep(.94,1.14,length((b-vec2(77,0))/vec2(48,66)));
        c=mix(c,col,ramp(1.-d,aa));
    }
    return c;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    wave=6.2831853*fract(iTime/3.);
    lean=sin(wave);
    vec2 screen=(fragCoord-.5*iResolution.xy)*540./iResolution.y;
    vec2 p=screen/MAG;
    float contactWeight=trail(p);
    float ao=foliageCoverAO(contactWeight,MIN_AO);
    // Integrate a disk footprint across the stationary ground plane.
    float blur=.37+3.5*smoothstep(26.,251.,abs(p.y-.36*p.x+22.));
    vec3 c=vec3(0);
    vec2 dir=vec2(.87,.493);
    for(int i=0;i<13;i++){
        vec2 samplePos=p+vec2(3.5*contactWeight,0.)+dir*blur*sqrt((float(i)+.5)/13.);
        c+=cushion(samplePos,ao,blur*.36);
        dir=turn(2.399963)*dir;
    }
    c/=13.;
    vec3 macroColor=vec3(0);
    for(int i=0;i<4;i++){
        vec2 pixel=turn(1.5707963*float(i))*vec2(.36,.13)*540./(MAG*iResolution.y);
        macroColor+=beetle(turn(-.32)*(p+pixel-vec2(55,9)),c);
    }
    c=.25*macroColor;
    c*=1.72*exp(-dot(screen,screen)*.000004);
    fragColor=vec4(linearToSrgb(c/(1.+c)),1.);
    if(DEBUG_MODE==5)fragColor=vec4(vec3(contactWeight),1.);
    if(DEBUG_MODE==6)fragColor=vec4(vec3(ao),1.);
}
