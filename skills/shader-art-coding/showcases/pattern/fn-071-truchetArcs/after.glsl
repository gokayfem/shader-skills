// The Linden Express
// @render time=0.29
// Dimensions in cells. Wheel centers follow the rail gauge.
#define DEBUG_MODE 0 // 1 track distance | 2 normals | 3 material IDs
#define SAMPLES 16
const float aperture=.038;
const float gauge=.085;
const vec2 origin=vec2(3.);
const float quarter=1.570796327;
vec2 pos[3],dir[3];
float phase;
vec2 perpR(vec2 v){return vec2(-v.y,v.x);}
// The eight tangent arcs around lattice points (3,3) and (4,4).
vec2 route(float s){
    s=mod(s,8.);
    float a=s<1.?2.-s:s<4.?s-2.:s<5.?4.-s:s-4.;
    vec2 c=s<1.?vec2(1,0):s<4.?vec2(1):s<5.?vec2(0,1):vec2(0);
    return origin+c+.5*vec2(cos(a*quarter),sin(a*quarter));
}
void train(float t){
    phase=t*6.283185307;
    for(int i=0;i<3;i++){
        float s=8.*t-.69*float(i);
        // Chord between axles, so both wheelsets sit on the bends.
        vec2 front=route(s+.14),back=route(s-.14);
        pos[i]=.5*(front+back);
        dir[i]=normalize(front-back);
    }
}
float block(vec3 p,vec3 b,float r){
    vec3 d=abs(p)-b+r;
    return length(max(d,0.))+min(max(d.x,max(d.y,d.z)),0.)-r;
}
float drum(vec3 p,float r,float h){
    vec2 d=vec2(length(p.xy)-r,abs(p.z)-h);
    return min(max(d.x,d.y),0.)+length(max(d,0.));
}
void part(inout vec2 hit,float d,float id){
    if(d<hit.x)hit=vec2(d,id);
}
vec3 localCar(vec3 p,int i){
    vec2 v=p.xy-pos[i];
    return vec3(dot(v,dir[i]),dot(v,perpR(dir[i])),p.z);
}
vec2 scene(vec3 p){
    vec2 hit=vec2(p.z,1.);
    // Turned wooden firs in snow outside the right of way.
    vec2 tree=floor(p.xy+.5);
    float seed=hash12(tree+19.);
    vec2 v=p.xy-tree;
    float scale=.44+.65*hash12(tree+7.);
    if(all(equal(tree,vec2(4,3))))seed=0.;
    v+=.12*(hash22(tree+32.)-.5);
    float radius=length(v);
    if(seed>.33){
        if(radius<.29){
            float z=p.z/scale;
            float r=radius/scale;
            part(hit,scale*drum(vec3(v/scale,z-.09),.037,.09),2.);
            for(int j=0;j<3;j++){
                float y=z-.108-.103*float(j);
                float w=.19-.039*float(j);
                float d=(r-w+.76*y)*.79;
                part(hit,scale*(length(max(vec2(d,-y)+.009,0.))-.009),9.);
                part(hit,scale*(length(max(vec2(d-.009,.047-y)+.009,0.))-.009),10.);
            }
            part(hit,scale*(length(vec2(r,z-.48))-.032),11.);
            // Baubles follow the lathed edges. Fold around the local axis.
            float angle=atan(v.y,abs(v.x)<.000001?.000001:v.x)+seed*12.;
            float tier=clamp(floor((z-.065)/.103),0.,2.);
            float phi=mod(angle+1.1*tier,.785398)-.392699;
            vec2 bulb=r*vec2(cos(phi),sin(phi))-vec2(.176-.039*tier,0.);
            if(seed>.54)part(hit,scale*(length(vec3(bulb,z-.13-tier*.103))-.018),12.);
        }else hit.x=min(hit.x,radius-.218);
    }
    if(p.z<.19){
        float rail=truchetArcs(p.xy,gauge);
        float bank=.036*smoothstep(.046,.122,rail);
        part(hit,(p.z-bank)*.79-.001,10.);
        // Angular pitch only. Both running surfaces use the library field.
        vec2 edge=fract(p.xy);
        if(hash12(floor(p.xy))<.5)edge.x=1.-edge.x;
        edge=abs(edge-step(1.,edge.x+edge.y));
        float u=atan(min(edge.x,edge.y),max(.0001,max(edge.x,edge.y)));
        float tie=abs(fract(u*8./quarter+.5)-.5)*.09817;
        part(hit,block(vec3(rail+gauge,tie,p.z-.014),vec3(.143,.028,.014),.004),2.);
        part(hit,block(vec3(rail,0,p.z-.045),vec3(.007,.1,.017),.002),5.);
        part(hit,block(vec3(rail,0,p.z-.056),vec3(.012,.1,.006),.0035),3.);
        part(hit,block(vec3(rail,tie,p.z-.03),vec3(.026,.018,.004),.002),5.);
        part(hit,drum(vec3(rail-.023,tie,p.z-.034),.008,.004),3.);
    }else hit.x=min(hit.x,p.z-.071);
    for(int i=0;i<2;i++){
        vec2 a=pos[i]-.15*dir[i],d=pos[i+1]+.15*dir[i+1]-a;
        vec2 v0=p.xy-a;
        part(hit,length(vec3(v0-d*clamp(dot(v0,d)/dot(d,d),0.,1.),p.z-.153))-.012,5.);
    }
    for(int i=0;i<3;i++){
        vec3 q=localCar(p,i);
        float box=block(q-vec3(0,0,.21),vec3(.25,.154,.18),.0);
        if(box> .02){hit.x=min(hit.x,box);continue;}
        vec3 m=abs(q);
        part(hit,block(q-vec3(0,0,.156),vec3(.195,.106,.025),.006),4.);
        vec3 wheel=vec3(m.x-.109,q.z-.112,m.y-gauge);
        part(hit,drum(wheel,.05,.018),5.);
        part(hit,drum(wheel,.019,.026),3.);
        if(i==0){
            vec2 crank=.022*vec2(cos(20.*phase),-sin(20.*phase));
            part(hit,block(vec3(q.x-crank.x,m.y-.112,q.z-.112-crank.y),vec3(.113,.008,.009),.004),4.);
            part(hit,drum(vec3(abs(q.x-crank.x)-.109,q.z-.112-crank.y,m.y-.112),.011,.012),3.);
        }
        part(hit,drum(wheel,.041,.019),4.);
        part(hit,block(q-vec3(0,0,.173),vec3(.196,.107,.004),.002),3.);
        if(i==0){
            part(hit,drum((q-vec3(.052,0,.241)).yzx,.078,.139),5.);
            part(hit,drum(vec3(q.y,q.z-.241,abs(q.x-.05)-.081),.081,.008),3.);
            part(hit,drum(q-vec3(.121,0,.327),.033,.043),5.);
            part(hit,drum(q-vec3(.121,0,.36),.045,.011),3.);
            part(hit,drum(q-vec3(-.012,0,.317),.037,.024),3.);
            part(hit,drum(vec3(q.y,q.z-.241,q.x-.18),.08,.005),3.);
            part(hit,drum(vec3(q.y,q.z-.241,q.x-.161),.079,.013),5.);
            part(hit,drum((q-vec3(.198,0,.242)).yzx,.045,.009),3.);
            part(hit,drum((q-vec3(.21,0,.242)).yzx,.034,.006),8.);
            part(hit,drum(q-vec3(.121,0,.372),.031,.005),5.);
            q.x+=.126;
        }
        float l=i==0?.061:.174;
        part(hit,block(q-vec3(0,0,.246),vec3(l,.111,.082),.007),i==0?4.:6.);
        float roof=q.z-.353+1.65*q.y*q.y;
        part(hit,.90*block(vec3(q.xy,roof),vec3(l+.016,.125,.014),.007),5.);
        part(hit,block(vec3(q.x,abs(q.y)-.111,q.z-.215),vec3(l,.004,.004),.002),3.);
        if(i>0){
            part(hit,block(vec3(abs(q.x)-l,abs(q.y)-.085,q.z-.255),vec3(.004,.006,.07),.002),3.);
            part(hit,block(vec3(abs(q.x)-l,q.y,q.z-.26),vec3(.004,.043,.059),.003),4.);
            part(hit,block(vec3(abs(q.x)-l-.005,q.y,q.z-.278),vec3(.004,.026,.026),.002),7.);
            float rib=abs(q.x-.06*clamp(floor(q.x/.06+.5),-3.,3.));
            part(hit,.89*block(vec3(rib,q.y,roof-.014),vec3(.003,.12,.003),.002),5.);
            part(hit,drum(vec3(abs(q.x)-.09,q.y,q.z-.37),.023,.012),5.);
            part(hit,drum(vec3(abs(q.x)-.09,q.y,q.z-.381),.028,.004),3.);
        }
        float wx=i==0?q.x:mod(q.x,.08)-.04;
        part(hit,block(vec3(q.x,abs(q.y)-.114,q.z-.285),vec3(l,.004,.003),.002),3.);
        part(hit,block(vec3(wx,abs(q.y)-.11,q.z-.272),vec3(.031,.004,.038),.003)+max(abs(q.x)-l+.018,0.),3.);
        part(hit,block(vec3(wx,abs(q.y)-.111,q.z-.272),vec3(.027,.005,.033),.004)+max(abs(q.x)-l+.018,0.),7.);
    }
    return hit;
}
vec3 normalAt(vec3 p){
    vec2 e=vec2(.00045,0);
    return normalize(vec3(scene(p+e.xyy).x-scene(p-e.xyy).x,scene(p+e.yxy).x-scene(p-e.yxy).x,scene(p+e.yyx).x-scene(p-e.yyx).x)+vec3(0,0,.000001));
}
float shade(vec3 p,vec3 l){
    float a=.004,b=1.;
    for(int i=0;i<32;i++){
        float h=scene(p+l*a).x;
        b=min(b,4.*h/a);
        a+=max(.002,h);
        if(b<.01||p.z+l.z*a>.56)break;
    }
    return clamp(b,0.,1.);
}
vec3 shoot(vec2 uv,vec2 lens){
    vec2 x=normalize(vec2(1,1.12)),y=perpR(x);
    vec3 f=vec3(y*.82,-.57236),up=vec3(y*.57236,.82);
    vec3 center=vec3(origin+.5,.135);
    vec3 eye=center-f*6.;
    vec3 offset=aperture*(vec3(x,0)*lens.x+up*lens.y);
    eye+=offset;
    vec3 rd=normalize(f*6.+1.78*(vec3(x,0)*uv.x+up*uv.y)-offset);
    float t=(.56-eye.z)/rd.z;
    vec2 h;
    vec3 p;
    for(int i=0;i<130;i++){
        p=eye+t*rd;
        h=scene(p);
        if(h.x<.00025)break;
        t+=h.x*.86;
    }
    vec3 n=normalAt(p);
    vec3 light=normalize(vec3(-.19,1.,.76));
    float shadow=shade(p+n*.0018,light);
    float ao=clamp(.2+.8*scene(p+n*.052).x/.052,.2,1.);
    float id=h.y;
    vec2 wood=vec2(p.x+p.y*.47,p.y-p.x*.47);
    wood.y+=.032*fbm(wood*vec2(1.,4.),3);
    float grain=fbm(wood*vec2(3,65),3);
    float cut=valueNoise(wood*vec2(14,190));
    vec3 base=vec3(.074,.028,.013)*max(.17,.8+grain+.38*cut);
    if(id==2.)base=vec3(.05,.021,.012)*(1.+grain);
    if(id==3.)base=vec3(.9,.46,.117);
    if(id==4.)base=vec3(.59,.015,.006);
    if(id==5.)base=vec3(.014,.022,.034);
    if(id==6.)base=vec3(.006,.135,.107);
    if(id==7.)base=vec3(1.,.39,.066);
    if(id==9.)base=vec3(.009,.126,.069)*(1.+.24*sin(p.z*430.));
    if(id==10.)base=vec3(.68,.8,.98)*(.85+.3*valueNoise(p.xy*170.));
    if(id==11.)base=vec3(.91,.31,.045);
    if(id==12.)base=vec3(.78,.013,.002);
    if(id==10.){
        vec2 crystals=vec2(valueNoise(p.xy*145.),valueNoise(p.xy*171.+12.))-.5;
        n=normalize(n+vec3(crystals*.31,0.));
    }
    if(id==5.||id==3.){
        for(int i=0;i<3;i++){
            vec3 v=localCar(p,i);
            if(abs(v.x)<.22&&abs(v.y)<.14&&p.z>.09){
                float brushed=valueNoise(v.xy*vec2(19.,214.));
                base*=.58+.78*brushed;
                n=normalize(n+vec3(perpR(dir[i])*(brushed-.5)*.09,0.));
            }
        }
    }
    #if DEBUG_MODE == 1
    return vec3(.3+truchetArcs(p.xy,gauge));
    #elif DEBUG_MODE == 2
    return .5+.5*n;
    #elif DEBUG_MODE == 3
    return fract(vec3(.32,.57,.83)*id);
    #endif
    // Broad occlusion from each underframe, beyond the short normal probe.
    float contact=1.;
    for(int i=0;i<3;i++){
        vec3 car=localCar(p,i);
        vec2 outside=max(abs(car.xy)-vec2(.15,.083),0.);
        contact*=1.-.84*exp(-65.*dot(outside,outside))*(1.-smoothstep(.058,.107,p.z));
    }
    vec3 r=reflect(rd,n);
    float spec=pow(max(dot(light,r),0.),45.);
    float pool=exp(-.74*dot(p.xy-origin-.5,p.xy-origin-.5));
    vec3 sky=vec3(.34,.57,1.);
    vec3 warm=vec3(1.,.49,.15);
    vec3 col=base*(sky*(.15+.13*n.z)*ao+sky*(.32+pool*1.45)*shadow*max(0.,dot(n,light)));
    vec3 fill=normalize(vec3(.92,-.16,.52));
    col+=base*vec3(1.,.47,.16)*max(dot(n,fill),0.)*.37*ao;
    float stripe=dot(r,normalize(vec3(-.8,.94,.7)));
    float gloss=pow(max(stripe,0.),16.);
    float strip=exp(-70.*pow(abs(r.x+.27-.25*r.y),2.))*smoothstep(-.2,.4,r.z);
    vec3 env=sky*(gloss*2.+strip*.83+spec*4.)+warm*pow(max(0.,dot(r,normalize(vec3(.95,-.44,.5)))),12.)*2.6;
    col+=(id==3.||id==11.?base:vec3(id==10.?.009:id<=2.?.022:.19))*env*ao*(.3+.7*shadow);
    col*=contact;
    if(id==7.)col+=base*1.94;
    if(id==12.)col+=vec3(.38,.023,.002);
    if(id==11.)col+=vec3(2.8,1.02,.19);
    if(id==8.)col+=vec3(9,5,2);
    vec3 q=localCar(p,0)-vec3(.217,0,.242);
    float beam=smoothstep(.52,.96,q.x/max(.001,length(q)));
    if(beam>.01){
        vec3 lamp=vec3(pos[0]+.22*dir[0],.242);
        vec3 toward=normalize(lamp-p);
        beam*=.12+.88*max(0.,dot(n,toward));
    }
    col+=warm*beam*base*.59/(.02+dot(q,q));
    for(int i=0;i<3;i++){
        vec3 v=localCar(p,i);
        float win=length(vec3(max(abs(v.x)-(i==0?.04:.16),0.),abs(v.y)-.114,v.z-.27));
        col+=warm*.085*exp(-19.*win);
    }
    // Steam dissipates along the previous stack positions.
    for(int i=0;i<6;i++){
        float age=fract(phase*2./6.283185307+float(i)/6.);
        float s=8.*phase/6.283185307-age*.67;
        vec3 puff=vec3(route(s+.153),.38+.37*age);
        puff.xy+=vec2(-.063,.039)*age;
        vec3 delta=puff-eye;
        vec3 miss=delta-rd*min(dot(delta,rd),t);
        float size=.017+.092*age;
        float alpha=.58*exp(-dot(miss,miss)/(size*size))*smoothstep(0.,.17,age)*(1.-age);
        col=mix(col,vec3(.83,1.04,1.27),alpha);
    }
    return col*(.21+pool*1.47);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    train(fract(iTime/3.));
    vec3 col=vec3(0);
    for(int i=0;i<SAMPLES;i++){
        float a=2.39996*float(i);
        vec2 lens=sqrt((float(i)+.5)/float(SAMPLES))*vec2(cos(a),sin(a));
        vec2 uv=(fragCoord+(vec2(i%4,i/4)+.5)/vec2(4.,float(SAMPLES)/4.)-.5-.5*iResolution.xy)/iResolution.x;
        col+=tonemapAgX(shoot(uv*2.,lens)*1.45)/float(SAMPLES);
    }
    fragColor=vec4(linearToSrgb(col),1);
}
