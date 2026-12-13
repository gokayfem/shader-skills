// LINE IN • moving-coil programme meter
// @render time=1.14
const float glassDepth=.064;
const float cardZ=.067;
const vec2 windowSize=vec2(1.62,.79);
float ink(float d){return 1.-smoothstep(-.0026,.0026,d);}
float rect(vec2 p,vec2 b,float r){return sdBox(p,b-r)-r;}
vec2 turn(vec2 p,float a){return mat2(cos(a),sin(a),-sin(a),cos(a))*p;}
float sq(float x){return x*x;}
float pulse(float a){return .035+.49*sin(a-.6)+.145*sin(3.*a+.9)+.095*sin(5.*a)-.04*cos(8.*a);}
float grain(vec2 p){return valueNoise(p)-.5;}
float lineDist(vec2 p,vec2 a,vec2 b){
    vec2 v=b-a;
    return length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.,1.));
}
// Stroke numerals in cap-height units.
float numeral(vec2 p,int k){
    vec2 h=vec2(.28,.47);
    if(k==0)return abs(rect(p,h,.265));
    if(k==1)return min(lineDist(p,vec2(.06,-.47),vec2(.06,.47)),lineDist(p,vec2(.06,.47),vec2(-.18,.29)));
    if(k==2){
        float d=abs(length(p-vec2(0,.2))-.27);
        return min(max(d,-p.y+.06),min(lineDist(p,vec2(.237,.07),-h),lineDist(p,-h,vec2(.28,-.47))));
    }
    if(k==3){
        p.y=abs(p.y);
        return max(abs(length(p-vec2(-.04,.237))-.237),-p.x-.112);
    }
    float d=max(abs(length(p-vec2(-.02,-.16))-.31),min(-p.y-.05,-p.x));
    return min(d,min(lineDist(p,vec2(-.22,.47),vec2(.29,.47)),lineDist(p,vec2(-.22,.47),vec2(-.25,.05))));
}
float label(vec2 p,int k){
    int v=abs(k);
    float d=10.;
    if(k!=0){
        vec2 q=p+vec2(v>=10?.94:.52,0.);
        d=sdBox(q,vec2(.21,.018));
        if(k>0)d=min(d,sdBox(q,vec2(.018,.21)));
        p.x-=.30;
    }
    if(v>=10){
        d=min(d,numeral(p+vec2(.38,0.),v/10));
        p.x-=.38;
    }
    return min(d,numeral(p,v%10))-.069;
}
vec3 printDial(vec2 p){
    vec2 q=p+vec2(0,1.04);
    float r=length(q), t=atan(q.x,q.y);
    float mark=1.;
    const int db[10]=int[10](-20,-10,-5,-3,-2,-1,0,1,2,3);
    // Deflection proportional to voltage, 0 VU at reference.
    float ref=1.207;
    for(int i=0;i<10;i++){
        float theta=ref*exp2(float(db[i])*.1660964)-.91;
        float x=(t-theta)*r;
        mark=min(mark,sdBox(vec2(x,r-1.486),vec2(.009,.079)));
        if(abs(x)<.17 && r>1.565)
            mark=min(mark,.102*label(vec2(x,r-1.665)/.102,db[i]));
    }
    float span=max(-.79-t,t-.795);
    float j=clamp(floor((t+.91)/.06035+.5),2.,28.);
    float minorTick=sdBox(vec2((t+.91-j*.06035)*r,r-1.388),vec2(.0045,mod(j,2.)==0.?.034:.016));
    mark=min(mark,min(minorTick,max(span,abs(r-1.415)-.007)));
    mark=min(mark,max(max(.297-t,t-.795),abs(r-1.50)-.049));
    vec2 w=p-vec2(0,-.218);
    float v=lineDist(vec2(abs(w.x+.134),w.y),vec2(0,-.106),vec2(.081,.106));
    float u=abs(length(vec2(w.x-.118,min(w.y+.043,0.)))-.072);
    mark=min(mark,min(v,max(u,w.y-.106))-.018);
    // Reference diamonds and paired silk-screen rules.
    vec2 logo=vec2(abs(p.x)-.52,p.y+.224);
    mark=min(mark,sdBox(logo,vec2(.183,.005)));
    mark=min(mark,sdBox(turn(logo-vec2(.196,0),.7854),vec2(.021)));
    float patina=grain(p*105.)+.45*grain(p*250.);
    vec3 paper=vec3(1.,.562,.18)*(1.+.115*patina+.07*grain(p*6.));
    vec3 dye=t>.253&&r>1.42?vec3(.33,.012,.002):vec3(.012,.006,.003);
    return mix(paper,dye,ink(mark+.0013*patina));
}
vec3 studio(vec3 v){
    float top=smoothstep(.26,.8,v.y);
    vec3 light=vec3(.04,.055,.074)+top*vec3(.44,.61,.94);
    light+=vec3(6.,7.,8.)*exp(-sq((v.y-.51+.19*v.x)*14.));
    light+=vec3(5.,2.7,1.1)*exp(-sq((v.x-.69)*9.))*smoothstep(-.5,.3,v.y);
    light+=vec3(.55,.73,1.)*2.*exp(-sq((v.x+.58)*10.));
    return light;
}
// Recessed screwdriver slot and concentric lathe finish
vec3 adjust(vec2 p,vec3 base){
    float r=length(p), radius=.085;
    vec2 v=turn(p,.54);
    float slot=rect(v,vec2(.062,.013),.006);
    float b=exp(-sq((r-radius+.009)*103.));
    vec2 radial=p/max(.0001,r);
    float bands=.5+.46*sin(dot(radial,vec2(4.,2.))+b*3.+.21*sin(790.*r));
    vec3 metal=vec3(.7,.46,.21)*(.12+bands*bands*1.7);
    metal+=vec3(.84,.65,.36)*b*(.7+radial.y*.6);
    metal*=1.-.95*ink(slot);
    metal+=vec3(.6,.43,.22)*exp(-sq((slot-.003)*360.))*step(v.y,0.);
    base*=1.-.94*ink(r-radius-.015);
    base+=vec3(.21)*exp(-sq((r-radius-.018)*190.))*max(0.,-radial.y);
    return mix(base,metal,ink(r-radius));
}
vec3 insideMeter(vec3 o,vec3 rd,float a){
    vec2 p=o.xy+rd.xy*(cardZ-o.z)/rd.z;
    float edge=-rect(p,windowSize,.123);
    vec2 q=p+vec2(0,1.04);
    float angle=pulse(a);
    vec2 shadow=turn(q+vec2(.053,.031),angle);
    float pen=exp(-sq(shadow.x/.031))*smoothstep(1.58,1.65,3.22-shadow.y);
    float light=.19+4.5/(1.+sq((p.x+1.13)*2.)+sq((p.y-.55)*2.9))
                   +2.5/(1.+sq((p.x-1.23)*2.)+sq((p.y-.49)*3.));
    vec3 col=printDial(p)*light*(1.-.54*pen)*smoothstep(-.08,.23,edge);
    if(edge<0.){
        float wall=clamp(-edge/max(.001,-edge-rect(o.xy,windowSize,.123)),0.,1.);
        col=vec3(.31,.106,.024)*light*(.22+.68*wall+.09*grain(p*112.));
        col*=.28+.72*smoothstep(0.,.14,wall);
        col+=vec3(.23,.085,.025)*exp(-sq((wall-.85)*17.));
    }
    vec2 n=turn(q+rd.xy*.086/rd.z,angle);
    float width=.008+.009*(1.6-n.y);
    float needle=max(abs(n.x)-width,n.y-1.59);
    needle=min(needle,sdBox(n-vec2(0,.49),vec2(.037,.19)));
    col=mix(col,vec3(.004,.002,.001)+vec3(.095,.058,.03)*exp(-sq((n.x+width-.003)*480.)),ink(needle));
    float shield=length(q+rd.xy*.144/rd.z)-.474;
    col*=1.-.73*exp(-max(0.,shield)*14.);
    if(shield<0.){
        col=vec3(.019,.015,.012)*(.78+.38*grain(p*97.))+.24*exp(-sq((shield+.021)*130.));
        col=adjust(q+rd.xy*.144/rd.z-vec2(0,.313),col);
    }
    // Red overload jewel, driven by the same deflection with a short optical tail.
    vec2 lamp=p-vec2(1.233,-.359);
    float power=smoothstep(.28,.49,max(angle,.96*pulse(a-.19)));
    float rr=length(lamp);
    col+=vec3(1.,.065,.002)*power*1.7*exp(-rr*12.);
    if(rr<.096){
        col=vec3(.013)+vec3(.39,.23,.1)*exp(-sq((rr-.086)*210.))*(1.+lamp.y*10.);
        if(rr<.071){
            col=vec3(.19,.004,.001)*(1.-lamp.y*11.)+vec3(6.,.18,.006)*power*exp(-sq(rr*18.));
            col+=vec3(.76,.63,.48)*exp(-sq(length(lamp-vec2(-.023,.035))*89.));
        }
    }
    return col+power*vec3(.37,.028,.004)*exp(-sq(rr*8.));
}
// The lip, gasket, rolled nickel trim and case share a rounded footprint.
vec2 profile(vec3 p){
    float d=rect(p.xy,windowSize,.123);
    float back=rect(p.xy,vec2(1.94,1.105),.238);
    float body=rect(vec2(back+.3,p.z-.176),vec2(.3,.193),.055);
    body=max(body,-d);
    float lip=rect(vec2(d-.067,p.z-.26),vec2(.067,.179),.024);
    float trim=rect(vec2(d-.158,p.z-.371),vec2(.024,.022),.012);
    vec2 hit=vec2(body,1.);
    if(lip<hit.x)hit=vec2(lip,2.);
    if(trim<hit.x)hit=vec2(trim,3.);
    return hit;
}
vec3 shell(vec3 p,vec3 rd,float id){
    vec2 e=vec2(.00055,0.);
    vec3 n=normalize(vec3(profile(p+e.xyy).x-profile(p-e.xyy).x,
                          profile(p+e.yxy).x-profile(p-e.yxy).x,
                          profile(p+e.yyx).x-profile(p-e.yyx).x));
    vec2 q=p.xy+.47*p.z;
    float g=grain(q*122.);
    float scuff=grain(q*vec2(3,160));
    float d=rect(p.xy,windowSize,.123);
    float occ=.32+.68*smoothstep(0.,.12,d-.11);
    if(id==2.)occ=.31+.69*smoothstep(.27,.44,p.z);
    n=normalize(n+vec3(g,grain(q*127.),0.)*(id==3.?.021:.041));
    vec3 v=reflect(rd,n);
    vec3 env=studio(v);
    float coat=.059+.42*pow(1.-clamp(dot(n,-rd),0.,1.),5.);
    vec3 color=vec3(.018,.021,.024)*(.89+.55*g)+env*coat;
    if(id==3.)color=env*vec3(.78,.69,.53)*(1.+.37*scuff);
    // Edge wear follows the crown of the moulding.
    float wear=exp(-sq((d-.114)*295.))*smoothstep(.04,.39,grain(q*35.)+.4*g);
    color+=wear*vec3(.31,.23,.15)*smoothstep(.40,.438,p.z);
    return color*occ;
}
vec3 panel(vec2 p){
    float brush=grain(p*vec2(4.,197.))+.45*grain(p*vec2(24.,95.));
    float d=rect(p,vec2(1.94,1.105),.24);
    float vent=rect(vec2(abs(p.x)-2.44,mod(p.y+.073,.146)-.073),vec2(.176,.036),.039);
    vec3 c=vec3(.054,.083,.102)*(.87+.22*brush+.28*grain(p*3.))*(.19+.81*smoothstep(-.04,.30,d))*(1.+.48*p.y);
    c+=vec3(.081,.099,.108)*exp(-sq((vent-.009)*72.))*(.5-.5*sin(p.y*43.04));
    c*=.53+.47*smoothstep(-.1,.13,d);
    c+=vec3(.19,.28,.32)*exp(-sq((p.y-.57+.39*p.x)*3.))*smoothstep(0.,.21,d);
    return mix(c,vec3(.003),smoothstep(-.008,.028,-vent));
}
vec3 shot(vec2 uv,float a){
    vec3 ro=vec3(-2.28+.118*cos(a),1.19+.04*sin(a),7.28);
    vec3 f=normalize(vec3(0,0,.2)-ro), x=normalize(cross(f,vec3(0,1,0)));
    vec3 rd=normalize(f*5.27+x*uv.x+cross(x,f)*uv.y);
    vec2 body=iBox(ro-vec3(0,0,.23),rd,vec3(1.95,1.12,.23));
    if(body.y>=0.){
        vec3 b=vec3(windowSize,glassDepth*.5), o=ro-vec3(0,0,.32);
        vec2 hit=iBox(o,rd,b);
        float t=body.x, stop=hit.y>=0.?hit.x:body.y;
        for(int i=0;i<60;i++){
            vec3 p=ro+t*rd;
            vec2 h=profile(p);
            if(h.x<.00024)return shell(p,rd,h.y);
            t+=h.x;
            if(t>stop)break;
        }
        if(hit.y>=0.){
            vec3 g=o+hit.x*rd;
            vec3 ray=refract(rd,vec3(0,0,1),1./1.51);
            float travel=iBox(g+.0001*ray,ray,b).y+.0001;
            vec3 exitPoint=g+ray*travel+vec3(0,0,.32);
            vec3 col=insideMeter(exitPoint,rd,a)*exp(-travel*vec3(.75,.18,.38));
            vec3 v=reflect(rd,vec3(0,0,1));
            float F=.041+.959*pow(max(0.,1.+rd.z),5.);
            // A bank of high windows reflected in the cover. The second interface adds a weaker displaced reflection.
            vec2 w=turn(v.xy/v.z,.41);
            float pane=smoothstep(.051,.084,w.y)*(1.-smoothstep(.38,.41,w.y));
            pane*=smoothstep(.023,.044,abs(mod(w.x,.29)-.145));
            float ghost=turn((exitPoint.xy-g.xy)*.26,.41).y;
            float glare=.62*pane+.12*smoothstep(.047,.072,w.y+ghost);
            float dust=smoothstep(.80,.96,valueNoise(g.xy*151.));
            vec3 refl=studio(v)*.27+vec3(2.5,3.5,4.7)*glare;
            refl+=dust*(.42+glare*3.);
            return mix(col,refl,F*1.54);
        }
    }
    return panel(ro.xy-rd.xy*ro.z/rd.z);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0);
    for(int i=0;i<9;i++){
        vec2 uv=(2.*fragCoord-iResolution.xy+(vec2(i%3,i/3)-1.)*(2./3.))/iResolution.y;
        c+=(1./9.)*tonemapAgXPunchy(shot(uv,6.2831853*fract(iTime/3.))*(max(.12,1.22-.14*dot(uv,uv))));
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1);
}
