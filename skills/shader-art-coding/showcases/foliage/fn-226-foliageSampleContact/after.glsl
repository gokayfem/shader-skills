// Little traveller
// @render time=1.69
#define SAMPLES 2 // samples per axis
#define GENERATED_FIELD 1
#define PHASE (6.2831853*fract(iTime/3.))
#define BUG vec2(.59*cos(PHASE),.35*sin(PHASE))
// Map ring addresses back to signed cell centres. A delayed footprint
// lets the leaves spring back behind the animal.
#define OLD_POS vec2(.59*cos(PHASE-.63),.35*sin(PHASE-.63))
#define OFFSET(P) ((mod(vec2(P)+32.,64.)-31.5)*.065-BUG)
#define WAKE(P) (OFFSET(P)+BUG-OLD_POS)
#define LOAD(Q) (vec3(Q,1.)*(1.-smoothstep(.20,.64,length(Q))))
#if GENERATED_FIELD
#define texelFetch(F,P,L) vec4(.72*LOAD(OFFSET(P))+.28*LOAD(WAKE(P)),0.)
#endif

#undef texelFetch
vec3 pressure(vec2 p){
    return foliageSampleContact(iChannel0,p,ivec2(-32),.065,ivec2(64));
}

float rod(vec2 p,vec2 a,vec2 b){
    vec2 v=b-a;
    return length(p-a-v*clamp(dot(p-a,v)/max(.0000001,dot(v,v)),0.,1.));
}

// Low sun through a gap in the canopy
float pool(vec2 p){
    return (.16+1.55*exp(-2.6*pow(abs(.78*p.y-.45*p.x+.09),2.)))*(.22+1.34*valueNoise(p*2.3+3.));
}
// A bead catches the overhead gap and concentrates light opposite it.
vec3 bead(vec2 q, vec3 base, float aa){
    float r=length(q);
    vec2 sun=vec2(-.8,.6);
    float rim=smoothstep(.66,1.,r);
    float focus=length(q+.68*sun);
    vec3 glass=base*(.36+1.5*exp(-6.*focus*focus));
    glass+=vec3(.44,.72,.41)*exp(-12.*focus*focus);
    glass+=vec3(.53,.74,.85)*(.27*rim+4.*exp(-37.*dot(q-.46*sun,q-.46*sun)));
    return mix(base,glass,(1.-smoothstep(1.-aa,1.+aa,r))/(1.+aa));
}

vec3 bed(vec2 p,float px){
    vec3 c=pressure(p);
    float blur=smoothstep(.36,1.34,abs(p.y-BUG.y-.13*(p.x-BUG.x))+.16*abs(p.x));
    vec3 col=vec3(.009,.021,.009)*(1.-.85*c.z);
    float light=pool(p)*(.64+.52*valueNoise(p*5.));
    for(int k=0;k<4;k++){
        float s=.115+.024*float(k);
        vec2 u=p/s+float(k)*17.63;
        vec2 id=floor(u);
        for(int j=-1;j<=1;j++)
        for(int i=-1;i<=1;i++){
            vec2 h=id+vec2(i,j);
            vec3 r=hash33(vec3(h,float(k)+2.));
            vec2 root=h+.1+.8*r.xy;
            vec2 q=u-root;
            if(dot(q,q)>1.68)continue;
            vec2 b=(root-float(k)*17.63)*s;
            vec3 press=pressure(b);
            float size=(.45+.55*r.z)*(1.-.52*press.z);
            vec2 drift=press.xy*1.67+vec2(.042*sin(PHASE+5.*b.x),.055);
            q-=drift;
            float radius=length(q)/size;
            if(radius>1.13)continue;
            q.x+=.19*q.y*(r.z-.5);
            float theta=atan(q.y,q.x+.0000001)+6.28*r.x;
            float aa=(px+.018*blur+.002*float(3-k))/(size*s);
            col*=.35+.65*smoothstep(.0,1.,radius);
            for(int m=0;m<2;m++){
                float count=7.+floor(r.x*5.)-3.*float(m);
                float ang=(theta+.58*float(m)+.62*radius*(r.y-.5))*count/6.2831853;
                vec2 seed=hash22(h*19.+mod(floor(ang+.5),count)+float(m)*23.);
                float t=radius/((1.-.4*float(m))*(.63+.36*seed.y));
                float v=(fract(ang+.5)-.5)*6.2831853/count*radius;
                float w=(.038+.09*seed.x)*(.3+3.4*t*(1.-t))*(1.-.4*t);
                w=min(w,radius*3.04/count);
                float d=max(abs(v)-w,(t-1.)*.42);
                float alpha=(1.-smoothstep(-aa,aa,d))*min(1.,.15/aa)*(1.-smoothstep(.94,1.12,radius));
                // Dissolve the last fraction of a petal before changing sectors.
                alpha*=1.-smoothstep(.35,.5,abs(fract(ang+.5)-.5));
                float rib=v/max(.01,w);
                float face=.49+.46*sin(theta-1.8+clamp(rib,-1.,1.)*1.8);
                float vein=exp(-abs(v)*115.);
                float edge=smoothstep(.59,1.,abs(rib));
                vec3 green=mix(vec3(.012,.079,.034),vec3(.29,.44,.018),r.y*r.y+.32*seed.x);
                vec3 leaf=green*(.14+face)*(.07+t*t*1.1+.25*vein)+vec3(.26,.32,.065)*edge*t*.39;
                leaf+=vec3(.84,.61,.16)*smoothstep(.67,1.,t)*seed.x*seed.x;
                leaf*= (.19+.32*float(k))*(1.-.77*press.z)*(.6+.65*float(m));
                col=mix(col,leaf,alpha);
            }
            if(k==3 && r.y>.821){
                float drop=.058+.105*r.z;
                col=bead((q/size-vec2(.05,.07))/drop,col,aa/drop);
            }
        }
    }
    return col*light+vec3(.007,.018,.024)*(.24+blur);
}

// Compound shell, articulated limbs and directional reflections
vec3 beetle(vec2 p,vec2 sun,vec3 col,float px){
    vec2 q=vec2(p.x,abs(p.y));
    float side=sign(p.y);
    col*=.14+.86*smoothstep(.25,.54,length((p+sun*.096)*vec2(.81,1.)));
    for(int i=-1;i<=1;i++){
        float f=float(i);
        float gait=sin(8.*PHASE+f*3.14159)*side;
        float lift=max(0.,cos(8.*PHASE+f*3.14159)*side);
        vec2 a=vec2(.083+.16*f,.14), b=vec2(a.x+.09*f+.042*gait,.328-.046*f*f);
        vec2 c=b+vec2(.108*f-.043+.04*gait,.089-.02*lift);
        vec2 toe=c+vec2(.037+.015*f,.021);
        float foot=min(rod(q,c,toe)-.009,length(q-toe)-.012);
        foot=min(foot,rod(q,toe,toe+vec2(.016,-.01))-.004);
        float d=min(min(rod(q,a,b)-.021,rod(q,b,c)-.012),foot);
        d=min(d,length(q-b)-.023);
        col*=.29+.71*smoothstep(-.02,.041+.03*lift,d);
        float glint=rod(q,b+vec2(-.005,.005),c+vec2(-.005,.005));
        vec3 limb=vec3(.011,.005,.002)+vec3(.095,.117,.14)*exp(-240.*glint)+.13*exp(-225.*length(q-b-.009));
        col=mix(col,limb,1.-smoothstep(-px,px,d));
    }
    vec2 feeler=vec2(.53,.165+.026*sin(PHASE*4.+side));
    vec2 joint=mix(vec2(.4,.08),feeler,.54)+vec2(.008,-.02);
    float feel=min(rod(q,vec2(.4,.08),joint)-.006,rod(q,joint,feeler)-.004);
    feel=min(feel,rod(q,feeler,feeler+vec2(.01,.009))-.011);
    col=mix(col,vec3(.009,.006,.004),1.-smoothstep(-px,px,feel));
    for(int i=0;i<3;i++){
        vec2 scale=i==0?vec2(.113,.142):i==1?vec2(.176,.227):vec2(.347,.313);
        vec2 uv=(p-vec2(i==0?.349:i==1?.232:-.058,0))/scale;
        uv.y*=1.-.074*uv.x;
        float rr=dot(uv,uv);
        if(rr>1.25)continue;
        vec2 z=vec2(uv.x,abs(uv.y));
        vec3 n=normalize(vec3(uv,sqrt(max(0.,1.-rr))));
        vec3 ink=vec3(.004,.003,.002);
        vec3 paint=ink;
        float mottling=valueNoise(p*83.);
        float seam=1.;
        vec2 pit=fract(p*64.)-.5;
        pit+=.45*(hash22(floor(p*64.))-.5);
        float indent=exp(-38.*dot(pit,pit));
        n.xy+=pit*indent*.19;
        if(i==0){
            vec2 eye=(z-vec2(.35,.75))*vec2(1.,1.48);
            float visible=1.-smoothstep(.27,.36,length(eye));
            n=mix(n,normalize(vec3(eye.x,side*eye.y,.21)),visible);
            paint+=vec3(.032,.024,.016)*visible;
        }
        if(i==1){
            float bib=length((abs(uv)-vec2(.37,.72))*vec2(1.,1.3))+.084*mottling;
            paint=mix(vec3(.85,.71,.46),ink,smoothstep(.36,.4,bib));
        }
        if(i==2){
            float spot=min(length(z-vec2(-.51,.41))-.182,length(z-vec2(.16,.65))-.198);
            spot=min(spot,min(length(z-vec2(.48,.30))-.15,length(z-vec2(.75,0))-.21));
            seam=smoothstep(.0,.017,z.y);
            vec3 enamel=mix(vec3(.21,.002,.001),vec3(.96,.041,.002),.28+.55*n.z+.17*mottling);
            paint=mix(ink,enamel,smoothstep(-.018,.016,spot+.031*(mottling-.5))*seam);
            n.y-=clamp(uv.y*190.,-1.,1.)*.44*exp(-44.*z.y);
        }
        n=normalize(n);
        float nd=max(0.,dot(n,normalize(vec3(sun,.77))));
        vec3 refl=reflect(vec3(0,0,-1),n);
        vec2 sky=vec2(dot(refl.xy,sun),dot(refl.xy,vec2(-sun.y,sun.x)));
        float key=exp(-13.*pow(abs(sky.x-.73),2.)-3.*sky.y*sky.y)*smoothstep(.12,.53,refl.z);
        float trees=valueNoise(sky*7.)*.71+.29*valueNoise(sky*19.);
        float fres=.044+.9*pow(1.-n.z,4.);
        vec3 env=vec3(.09,.15,.21)*(.25+trees)+vec3(.61,.87,1.)*smoothstep(.53,.65,trees)*max(0.,refl.z);
        env+=vec3(1.,.93,.78)*key*(1.2+42.*smoothstep(.32,.67,trees));
        env+=vec3(.66,.85,1.)*6.*exp(-180.*pow(abs(sky.y+.58),2.))*smoothstep(.24,.88,refl.z);
        env+=vec3(2.4,1.6,.44)*exp(-45.*pow(abs(sky.x-.83),2.))*smoothstep(.1,.49,-refl.z);
        vec3 lit=paint*(vec3(.17,.19,.22)+vec3(1.5,1.21,.96)*nd+.19*(1.-n.z))+env*fres;
        lit*= (.68+.32*smoothstep(.0,.19,n.z))*(1.-.29*indent)*(.29+.71*seam);
        col*=.4+.6*smoothstep(.97,1.24,rr);
        col=mix(col,lit,1.-smoothstep(1.-px/scale.x,1.+px/scale.x,rr));
    }
    return col;
}

vec3 expose(vec2 fragCoord){
    vec2 film=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec2 p=film*.88+.19*BUG;
    vec2 dir=normalize(vec2(-.59*sin(PHASE),.35*cos(PHASE)));
    mat2 basis=mat2(dir,vec2(-dir.y,dir.x));
    float px=1.76/(iResolution.y*float(SAMPLES));
    vec3 col=bed(p,px)*exp(-.43*dot(film,film));
    col=beetle((p-BUG)*basis,vec2(-.8,.6)*basis,col,px);
    vec3 mapped=tonemapAgX(col*1.57);
    mapped=mix(vec3(dot(mapped,vec3(.2126,.7152,.0722))),mapped,1.23);
    return max(mapped,vec3(0.));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 sum=vec3(0.);
    for(int j=0;j<SAMPLES;j++)
    for(int i=0;i<SAMPLES;i++)
        sum+=expose(fragCoord+(vec2(i,j)+.5)/float(SAMPLES)-.5);
    fragColor=vec4(linearToSrgb(sum/float(SAMPLES*SAMPLES)),1.);
}
