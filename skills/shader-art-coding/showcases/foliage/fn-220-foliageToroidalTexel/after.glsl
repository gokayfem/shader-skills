// Wild fruit • hanging at the woodland edge
// @render time=1.2
const float turn = 6.28318530718;
float clampUnit(float x){return clamp(x,0.,1.);}
mat2 swivel(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}
float radiusAt(float y){
    return .80*sqrt(max(0.,1.-y*y))*(1.+.35*y);
}
// Each latitude has its own circumference. Signed columns straddle the
// front meridian and signed rows straddle the equator.
vec4 skin(vec3 p,float twist){
    float lon=atan(p.x,p.z+.000001)/turn+twist;
    float lat=asin(clamp(p.y,-1.,1.))*5.;
    float pit=0.,seed=1.,tint=0.;
    for(int k=-1;k<=1;k++){
        int row=int(floor(lat+.5))+k;
        if(row < -7 || row>6) continue;
        float radius=radiusAt(sin(float(row)*.2));
        int count=max(3,int(26.*radius+.5));
        float u=lon*float(count)+.5*float(row)+.2*sin(float(row)*4.);
        for(int j=0;j<=1;j++){
            int col=int(floor(u))+j;
            ivec2 slot=foliageToroidalTexel(ivec2(col,row),ivec2(count,14));
            vec2 h=hash22(vec2(slot)+13.);
            vec2 q=vec2(u-float(col),lat-float(row))+(h-.5)*.36;
            q=swivel((h.y-.5)*.55)*q;
            float d=dot(q,q);
            pit+=exp(-10.*d);
            q.x*=1.+.85*q.y;
            float s=length(q*vec2(1.8,1.))-.188-.058*h.x;
            if(s<seed){seed=s;tint=h.y;}
        }
    }
    float offset=length(p.xz)-radiusAt(p.y);
    float flesh=offset+.060*pit;
    float pip=length(vec2((seed+.21)*.14,offset+.039))-.027;
    return vec4(min(flesh,pip),pit,flesh-pip,tint);
}
// Backlit gaps between leaves, projected through a wide aperture.
vec3 canopy(vec2 uv,float a){
    vec2 p=uv+.025*vec2(cos(a),sin(a));
    float shade=fbm(p*1.54,3);
    float sun=exp(-1.5*dot(p+vec2(1.,-.86),p+vec2(1.,-.86)));
    vec3 c=vec3(.003,.009,.014)+vec3(.022,.068,.052)*smoothstep(-.32,.38,shade);
    c+=vec3(.17,.19,.062)*sun;
    for(int i=0;i<68;i++){
        vec3 h=hash33(vec3(float(i)+7.,1.,11.));
        vec2 d=p-(h.xy-.5)*vec2(4.3,2.6)+.02*vec2(sin(a+h.z*8.),0.);
        d.x+=d.y*.14;
        float r=.055+.20*h.z;
        float b=length(d)/r;
        float glow=(1.-smoothstep(.38+.46*h.z,1.24,b))*(.72+.32*smoothstep(.5,.92,b));
        c+=glow*(.05+.95*h.z*h.z)*mix(vec3(.004,.017,.014),vec3(1.2,1.,.35),sun*sun*sun);
    }
    return c;
}
// Curled calyx blades. Project a shadow footprint down the fruit before
// compositing the overlapping folds, ribs and translucent margins.
vec3 crown(vec3 c,vec2 p,float a){
    vec2 s=p-vec2(0,.934);
    float x=s.x+.33*s.y*s.y+.075*s.y;
    if(s.y>0. && abs(x)<.048){
        float v=x/.048;
        c=mix(vec3(.011,.029,.004),vec3(.38,.52,.058),pow(.5-.5*v,2.))
          *(.85+.18*sin(26.*v+1.5*sin(s.y*16.))+.12*gradientNoise(s*86.));
    }
    vec4 top=vec4(0.);
    for(int i=0;i<9;i++){
        float f=float(i);
        float ang=(i==0? -1.31:i==1?1.64:i==2?-1.06:i==3?1.48:i==4?-.79:i==5?1.05:i==6?-.50:i==7?.61:.055);
        vec3 h=hash33(vec3(f,8.,2.));
        float span=i==0?.47:i==1?.55:i==3?.41:.44+.31*h.x+(i<4?.12:0.);
        mat2 rot=swivel(ang+.12*h.z);
        vec2 q=rot*s;
        float t=clamp(-q.y/span,0.,1.);
        float curl=(h.z-.5)*.42+.045*sin(a*2.+f);
        float bend=t*t*curl+.033*sin(6.*t+f)*t;
        q.x+=bend;
        float w=(.075+.07*h.y)*pow(max(0.,sin(3.14159265*t)),.84)*(1.25-.55*t);
        w+=.036*(1.-smoothstep(.0,.22,t));
        float v=q.x/max(.0001,w);
        vec2 shadow=rot*(s-vec2(.039,-.061)*(.44+t));
        float dist=max(abs(shadow.x+bend)-w,max(shadow.y,-shadow.y-span));
        if(i>=2)c*=.38+.62*smoothstep(-.034,.018+.065*t,dist);
        if(q.y>.022 || q.y< -span || abs(v)>1.23)continue;
        float veins=abs(fract(t*10.-abs(v)*.62+.15*sin(t*29.+f))-.5);
        float rib=exp(-abs(q.x)*206.);
        float edge=abs(v)+.055*veins+.031*gradientNoise(q*82.);
        float fold=.54+.28*sin(v*4.+t*5.+f)+.19*sin(v*2.-t*7.)+.19*v;
        float grain=fbm(q*vec2(85.,36.),3);
        vec3 leaf=mix(vec3(.027,.078,.005),vec3(.16,.31,.019),clampUnit(fold+.43*grain));
        leaf*=.75+.4*smoothstep(.0,.16,veins)+.25*grain;
        leaf+=vec3(.25,.29,.046)*(rib+.83*smoothstep(.83,1.,edge));
        leaf*= (.22+.93*smoothstep(.0,.78,t))*(.29+.91*clampUnit(.4-ang*.5));
        leaf+=vec3(.6,.64,.16)*smoothstep(.92,1.,edge)*clampUnit(-ang+.2)*t;
        float alpha=1.-smoothstep(-.0016,.0016,(edge-1.)*w);
        top=mix(top,vec4(leaf,1.),alpha);
    }
    return c*(1.-top.a)+top.rgb;
}
vec3 fruit(vec3 pos,float twist,vec4 hit){
    vec2 e=vec2(.0014,0.);
    vec3 n=normalize(vec3(skin(pos+e.xyy,twist).x,skin(pos+e.yxy,twist).x,skin(pos+e.yyx,twist).x)-hit.x);
    vec3 st=pos;
    st.xz=swivel(-twist*turn)*st.xz;
    vec4 rough=gradientNoiseD(st*51.);
    vec4 fine=gradientNoiseD(st*112.);
    vec3 bump=.071*rough.yzw+.049*fine.yzw;
    bump.xz=swivel(twist*turn)*bump.xz;
    n=normalize(n+bump);
    vec3 macro=normalize(vec3(pos.x,-radiusAt(pos.y)*(radiusAt(pos.y+.001)-radiusAt(pos.y-.001))*500.,pos.z));
    vec3 l=normalize(vec3(-1.,.46,.19));
    float facing=dot(macro,l);
    float direct=clampUnit(dot(n,l)*.86+.21)*smoothstep(-.47,.1,facing);
    float wrap=clampUnit(.52+.52*facing);
    float pit=clampUnit(hit.y);
    float gold=smoothstep(-.001,.001,hit.z);
    float m=fbm(st*6.,4,2.01,.5)+.18*rough.x+.13*fine.x;
    float stain=clampUnit(.43+.75*m+.31*pos.y);
    vec3 red=mix(vec3(.31,.001,.003),vec3(.91,.021,.004),stain);
    vec3 c=red*(vec3(.055,.059,.11)+vec3(.61,.18,.1)*wrap*wrap+direct*1.03);
    c*=1.-.81*pit;
    c*=.56+.44*smoothstep(.0,.013,abs(hit.z));
    vec3 pip=mix(vec3(.21,.049,.004),vec3(.96,.52,.095),clampUnit(hit.w+.22*m+pos.y*.32));
    float glint=clampUnit(dot(n,normalize(vec3(-.61,.46,1.))));
    pip*=.056+.115*wrap+.7*direct+.57*pow(glint,3.);
    pip+=vec3(.9,.66,.37)*pow(glint,32.)*.81;
    pip*=.42+.58*smoothstep(.0,.016,hit.z);
    c=mix(c,pip,gold);
    vec3 ref=reflect(vec3(0,0,-1),n);
    float fres=.038+.69*pow(1.-clampUnit(n.z),4.);
    float sky=clampUnit(.54+.46*ref.y);
    vec3 spec=vec3(.28,.43,.63)*sky*sky;
    float key=clampUnit(dot(l,ref));
    spec+=vec3(1.,.89,.72)*(3.*pow(key,9.)+26.*pow(key,72.))*smoothstep(-.33,.18,facing);
    spec+=vec3(.44,.68,1.)*5.*pow(clampUnit(dot(ref,normalize(vec3(.96,.2,-.52)))),24.);
    c+=spec*fres*(1.-.72*pit)*(.94+.26*fine.x);
    c+=vec3(1.,.21,.018)*pow(clampUnit(1.-macro.z),2.)*wrap*wrap*.78;
    return c*(1.-.83*smoothstep(.59,.97,pos.y));
}
// Pinned dew, with an approximate transmitted red lobe and reflected canopy.
vec3 dew(vec3 c,vec3 pos,float twist,vec3 bead){
    float angle=bead.x-turn*twist;
    vec2 centre=vec2(sin(angle)*radiusAt(bead.y),bead.y);
    vec2 q=(pos.xy-centre)/bead.z;
    q.x/=cos(angle);
    q.x*=1.+.15*q.y;
    float d=length(q);
    if(d>1.55)return c;
    float caustic=length(q-vec2(.61,-.35));
    c*=.54+.46*smoothstep(.86,1.53,length(q-vec2(.19,-.12)));
    if(d>=1.)return c;
    vec3 n=normalize(vec3(q,sqrt(max(.00001,1.-d*d))+.12));
    vec3 ray=reflect(vec3(0,0,-1),n);
    float f=.035+.87*pow(1.-n.z,3.);
    vec3 env=mix(vec3(.006,.013,.011),vec3(.82,1.28,1.5),smoothstep(.12,.49,ray.y));
    float sun=pow(clampUnit(dot(ray,normalize(vec3(-1.,.55,.13)))),65.);
    vec3 lens=vec3(.28,.005,.001)*(.37+.54*n.z)+.37*c;
    lens+=vec3(1.8,.32,.025)*exp(-13.*caustic*caustic);
    lens=mix(lens,env,f)+vec3(5.,4.6,3.4)*sun;
    return mix(c,lens,1.-smoothstep(.93,1.,d));
}
vec3 plate(vec2 uv,float a){
    vec3 col=canopy(uv,a);
    vec2 p=swivel(.58+.069*sin(a))*(uv*1.21-vec2(.72,.914))+vec2(0,1.20);
    float twist=.038*sin(a+.56);
    p.x+=.041*sin(5.*p.y+.3)+.018*p.y;
    float r=radiusAt(p.y);
    if(r>0. && abs(p.x)<r){
        vec3 pos=vec3(p,sqrt(max(0.,r*r-p.x*p.x)));
        vec4 hit=vec4(0.);
        for(int i=0;i<38;i++){
            hit=skin(pos,twist);
            if(hit.x<.00038 || pos.z<-.14)break;
            pos.z-=max(.00042,hit.x*.70);
        }
        if(hit.x<.001){
            col=fruit(pos,twist,hit);
            col=dew(col,pos,twist,vec3(-.404,.332,.065));
            col=dew(col,pos,twist,vec3(-.196,.329,.021));
            col=dew(col,pos,twist,vec3(-.51,.237,.032));
            col=dew(col,pos,twist,vec3(.302,-.228,.041));
            col=dew(col,pos,twist,vec3(.397,-.291,.016));
        }
    }
    if(p.y>.06)col=crown(col,p,a);
    return col*(1.-.54*smoothstep(.68,2.22,length(uv)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float a=turn*fract(iTime/3.);
    vec3 col=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 uv=(2.*(fragCoord+swivel(float(i)*1.5707963)*vec2(.125,.375))-iResolution.xy)/iResolution.y;
        vec3 light=plate(uv,a);
        col+=.25*tonemapAgX(light*1.23);
    }
    fragColor=vec4(linearToSrgb(col)+ditherTPDF(fragCoord,0),1.);
}
