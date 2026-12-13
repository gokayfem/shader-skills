// Foxfire | @render time=0.35
#define DEBUG_MODE 0 // 6 isolates diffuse patch transfer to solid surfaces
// @variant DEBUG_MODE=6
const float POWER=7.;
float phase;
vec4 fruit(int i){
    if(i==0)return vec4(-.29,.332,0,.68);
    if(i==1)return vec4(.67,-.098,.22,.49);
    return vec4(-1.04,-.255,.32,.31);
}
mat3 axis(int i){
    vec3 y=normalize(i==0?vec3(-.23,1,-.52):i==1?vec3(.34,1,-.16):vec3(-.35,1,-.2));
    vec3 x=normalize(cross(y,vec3(0,0,1)));
    return mat3(x,y,cross(x,y));
}
vec3 localPos(vec3 p,int i){
    vec4 f=fruit(i);
    return (p-f.xyz)*axis(i)/f.w;
}
vec2 stalk(vec3 p,int i){
    vec4 f=fruit(i);
    float h=(p.y-f.y)/f.w;
    return (p.xz-f.xz)/f.w-vec2(i==1?.23:-.18,-.23)*h/(1.+.5*abs(h));
}
float wood(vec3 p){
    vec2 u=p.xz;
    float bark=valueNoise(u*vec2(7,21))+.5*valueNoise(u*vec2(22,54))+.23*valueNoise(u*vec2(50,104));
    return length(p.yz-vec2(-1.48,.12))-.8+.12*sin(2.8*p.x+.5)-.086*bark;
}
float fold(vec3 q){
    return .038*sin(6.*q.x+2.*q.z)*sin(5.*q.z)+.016*sin(13.*q.z+5.*q.x)+.009*sin(21.*q.x-13.*q.z);
}
float ribs(vec3 q){
    float r=length(q.xz), a=atan(q.z,q.x+.000001);
    float u=43.*a+1.2*sin(8.*a+2.*r)+.7*sin(13.*a-3.*r)+.32*sin(26.*a+r);
    float shortGill=smoothstep(.39,.82,r+.11*sin(19.*a));
    return pow(.5+.5*cos(u),4.)+.78*shortGill*pow(.5-.5*cos(u+.35*sin(7.*r+22.*a)),5.);
}
vec3 bell(vec3 q){
    float r=length(q.xz);
    q.y+=fold(q)*r-.18*(1.-r*r);
    q.xz*=1.+.026*sin(5.*q.z+q.x)+.016*cos(8.*q.x-3.*q.z);
    return q;
}
vec2 map(vec3 p){
    vec2 hit=vec2(wood(p),0);
    for(int i=0;i<3;i++){
        vec4 f=fruit(i);
        vec3 q=localPos(p,i);
        q=bell(q);
        float r=length(q.xz);
        float g=0.;
        if(abs(q.y)<.09 && r<1.04)g=.026*ribs(q)*smoothstep(.1,.58,r);
        float cap=max((length(q*vec3(1,2.65,1))-.97)*.39,-q.y-g)-.023;
        float h=(f.y-p.y)/f.w;
        float s=max(length(stalk(p,i))-.078-.121*exp(-6.*abs(h+.20))-.021*h*h-.007*sin(7.*h+float(i)),-h-.31);
        if(cap*f.w<hit.x)hit=vec2(cap*f.w,float(2*i+1));
        if(s*f.w<hit.x)hit=vec2(s*f.w,float(2*i+2));
    }
    return hit;
}
float wave(int i,float a){
    return .045+.955*pow(.5+.5*cos(phase-a+.45*sin(phase)-2.1*float(i)),3.);
}
vec3 glow(int i){return i==1?vec3(1.,.305,.055):vec3(1.,.66,.20);}
vec3 flux(vec3 p,vec3 n){
    vec3 light=vec3(0);
    for(int i=0;i<3;i++){
        vec4 f=fruit(i);
        mat3 basis=axis(i);
        for(int j=0;j<16;j++){
            float a=2.*PI*(float(j)+.5)/16.;
            vec3 d=vec3(cos(a),0,sin(a));
            vec3 center=f.xyz+f.w*basis*(.63*d+vec3(0,.07,0));
            vec3 pn=basis*normalize(vec3(0,-1,0)-.23*d);
            light+=POWER*glow(i)*wave(i,a)*diffusePatchWeight(p,n,center,pn,.18*f.w*f.w);
        }
    }
    return light;
}
vec3 forest(vec2 uv){
    vec2 st=uv+vec2(.11*uv.y,.1*sin(uv.x));
    float mist=valueNoise(2.*st)+.45*valueNoise(5.*st);
    float trunks=valueNoise(st*vec2(5,1))*.75+.25*valueNoise(st*vec2(14,2));
    vec3 c=vec3(.035,.137,.177)*pow(trunks,2.)*mist*(.9+.78*uv.y);
    for(int i=0;i<75;i++){
        vec2 k=hash22(vec2(i,19));
        float d=length(uv-(k-.5)*vec2(4,2.4));
        float r=.042+.17*hash12(k);
        c+=mix(vec3(.07,.26,.31),vec3(.6,.32,.11),smoothstep(.79,.95,hash12(k*77.)))*trunks*k.y*k.y*
          (.085+.6*pow(hash12(k*57.),5.))*(1.-smoothstep(r*.62,r*1.16,d));
    }
    return c;
}
// Foreground moss in depth slices. Each leaf is a bent lance with a midrib.
vec3 mossBed(vec3 col,vec2 uv,float depth){
    if(uv.y>-.24)return col;
    for(int j=0;j<9;j++){
        float z=-.35+.117*float(j);
        if(z<depth)continue;
        float cell=uv.x*24.+float(j)*17.31;
        for(int k=-1;k<=1;k++){
            vec2 id=vec2(floor(cell)+float(k),j);
            vec2 rng=hash22(id);
            float x=(id.x+rng.x-float(j)*17.31)/24.;
            vec3 foot=vec3(x,-.64,z);
            foot.y-=wood(foot);
            foot.y-=wood(foot);
            float ht=.04+.148*pow(rng.y,2.)*(.35+valueNoise(vec2(5.*x,3.*z)));
            float y=(uv.y-foot.y+.026)/ht;
            if(y<0.||y>=1.)continue;
            float lean=(rng.x-.5)*.13;
            float dx=uv.x-x-lean*y*y;
            if(abs(dx)>.048)continue;
            float defocus=.0016+.008*smoothstep(.32,.61,abs(z-.12));
            float u=y*5.;
            float side=sign(dx);
            float leaf=fract(u+.4*side);
            float w=(.014+.013*rng.x)*(1.-.68*y);
            float d=abs(abs(dx)-w*leaf)-w*.31*sin(PI*leaf);
            d=min(d,abs(dx)-.0018*(1.-y));
            float mask=(1.-smoothstep(-defocus,defocus,d))*smoothstep(0.,.24,y);
            if(mask<=.001)continue;
            vec3 n=normalize(vec3(side*.65+.36*sin(leaf*6.),.64+leaf,.47));
            vec3 p=vec3(uv,z);
            vec3 albedo=mix(vec3(.038,.078,.013),vec3(.34,.46,.035),rng.y*y);
            vec3 c=albedo*(vec3(.18,.35,.36)+1.4*flux(p,n))*(.18+.89*y)*(.56+.44*leaf);
            c+=vec3(.1,.25,.28)*pow(max(0.,dot(n,normalize(vec3(-.54,.7,.4)))),40.)*y;
            col=mix(col,c,mask);
        }
    }
    return col;
}
vec3 air(vec3 c,vec2 uv,float depth){
    for(int i=0;i<3;i++){
        vec4 f=fruit(i);
        vec2 v=(uv-f.xy)/f.w;
        vec3 loc=localPos(vec3(uv,f.z),i);
        float d=length(vec2(loc.x,loc.y*1.82));
        float halo=exp(-2.75*d*d)*(.42+.36*cos(phase-2.1*float(i)-1.57));
        c+=glow(i)*halo*.23*smoothstep(-.18,.06,-loc.y);
    }
    for(int j=0;j<56;j++){
        int i=j%3;
        vec4 f=fruit(i);
        vec2 k=hash22(vec2(j,82));
        float t=fract(phase/(2.*PI)+k.x);
        vec3 a=f.xyz+f.w*axis(i)*vec3(.8*sin(58.*k.y),0.,.63*cos(58.*k.y));
        a.y-=t*.65;
        a.x+=.19*t+.044*sin(phase+8.*k.y);
        if(a.z<depth)continue;
        float r=.003+.012*abs(a.z-.11);
        vec2 delta=(uv-a.xy)/r;
        c+=glow(i)*exp(-dot(delta,delta))*pow(max(0.,sin(PI*t)),2.)*(.04+.75*k.x*k.x);
    }
    return c;
}
vec3 scene(vec2 uv){
    vec3 p=vec3(uv,1.55);
    vec2 hit;
    for(int k=0;k<160;k++){
        hit=map(p);
        if(hit.x<.00055||p.z< -1.3)break;
        p.z-=hit.x*.51;
    }
    if(hit.x>.001||p.z< -1.3)return DEBUG_MODE==6?vec3(0):air(mossBed(forest(uv),uv,-2.),uv,-2.);
    vec3 n=calcNormal(p,.0014);
    vec3 base=vec3(.18,.085,.04), emission=vec3(0);
    float grain=valueNoise(p*170.);
    float wet=.02,ao=1.;
    if(hit.y<.5){
        float moss=smoothstep(.38,.79,valueNoise(p*9.)+.28*grain);
        base=mix(vec3(.13,.049,.02),vec3(.115,.21,.032),moss)*(.21+1.5*grain);
        ao=clamp(.24+map(p+.07*n).x*10.,.13,1.);
        wet=.012;
    }else{
        int i=int(hit.y-1.)/2;
        vec3 q=bell(localPos(p,i));
        float r=length(q.xz), a=atan(q.z,q.x+.000001);
        float v=wave(i,a);
        if(mod(hit.y,2.)>.5){
            float ridge=ribs(q);
            float mask=1.-smoothstep(-.014,.008,q.y);
            float streak=valueNoise(vec2(39.*a,r*6.));
            float fleck=valueNoise(38.*q)+.33*valueNoise(86.*q);
            float lip=exp(-abs(q.y-.012)*23.);
            base=mix(vec3(.24,.033,.008),vec3(.82,.29,.056),streak*.47+lip*.5);
            base=mix(base,vec3(.92,.64,.31),smoothstep(.94,1.11,fleck));
            base*=.52+.91*grain;
            float attachment=smoothstep(.126,.31,length(stalk(p,i)));
            float tissue=(.14+1.56*ridge+.35*streak)*(.21+.79*attachment);
            emission=glow(i)*(.06+v*3.8)*(mask*tissue+lip*.57)*(.68+.62*grain);
            base*=1.-.96*mask;
            wet=.016*(1.-mask);
            // Pitted cuticle and beads of condensation on the exposed skin.
            if(q.y>.012){
                vec2 st=q.xz*vec2(17.,20.)+vec2(3.,1.);
                vec2 cell=floor(st);
                vec2 offset=fract(st)-.5+.52*(hash22(cell)-.5);
                float radius=.045+.17*pow(hash12(cell+17.),3.);
                float b=length(offset)/radius;
                vec3 bump=valueNoiseD(st*2.);
                n=normalize(n+.093*vec3(bump.y,0,bump.z)+.08*vec3(sin(a*94.),0,cos(73.*a)));
                if(b<1.){
                    vec3 m=normalize(n*sqrt(max(.001,1.-b*b))+axis(i)*vec3(offset.x,0,offset.y)/radius);
                    float glint=pow(max(0.,dot(m,normalize(vec3(-.57,.42,.61)))),15.);
                    emission+=vec3(.71,.89,1.)*(3.*glint+.16*pow(b,4.));
                    base*=.42+.75*smoothstep(-.5,.7,offset.x/radius);
                    n=m;
                    wet=.18;
                }
            }
        }else{
            vec2 s=stalk(p,i);
            float u=atan(s.y,s.x+.00001)+.09*sin(11.*p.y+float(i));
            vec2 fib=vec2(u*16.,p.y*6.);
            vec3 silk=valueNoiseD(fib);
            n=normalize(n+.14*silk.y*vec3(n.z,0,-n.x));
            base=mix(vec3(.23,.082,.036),vec3(.86,.69,.46),silk.x*.43+.36*grain+.14);
            float collar=smoothstep(.01,.24,-q.y);
            ao=(.05+.95*smoothstep(.01,.25,wood(p)))*(.21+.79*collar);
            base*=.68+.32*collar;
            emission=glow(i)*v*.34*exp(-abs(q.y)*7.)*silk.x;
        }
    }
    vec3 bounce=flux(p,n)*base*ao;
    if(DEBUG_MODE==6)return bounce;
    vec3 key=normalize(vec3(-.72,.64,-.4));
    float shade=1.,t=.008;
    for(int k=0;k<22;k++){
        float d=map(p+.004*n+t*key).x;
        shade=min(shade,5.*d/t);
        t+=max(.006,d*.75);
        if(t>1.5||shade<.01)break;
    }
    vec3 h=normalize(key+vec3(0,0,1));
    float spec=pow(max(dot(n,h),0.),42.)*wet*13.;
    vec3 sky=vec3(.2,.57,.9)*1.8*clamp(shade,0.,1.)*(spec+base*max(0.,dot(n,key)));
    vec3 c=emission+bounce+ao*(sky+base*vec3(.089,.143,.174));
    return air(mossBed(c,uv,p.z),uv,p.z);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=2.*PI*fract(iTime/3.);
    vec3 col=vec3(0);
    for(int j=0;j<4;j++){
        vec2 uv=(2.*(fragCoord+(vec2(float((j*3+1)%4),float(j))*.25-.375))-iResolution.xy)/iResolution.y;
        vec3 c=scene(uv);
        col+=mix(tonemapAgX(c/(1.+.24*dot(uv,uv))),tonemapAgXPunchy(c/(1.+.24*dot(uv,uv))),.5);
    }
    fragColor=vec4(linearToSrgb(col*.25)+ditherTPDF(fragCoord,0),1);
}
