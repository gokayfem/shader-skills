// Canopy scout
// @render time=0.35
#define AA 3
#define DEBUG_MODE 0 // 6 shows the key light's Smith G2
#define KEY_POWER 1.0
#define SHELL_ALPHA 0.098
// IDs: wing, pronotum, head, eye, dark joints, femur, branch.
vec3 eye,view,N,Q; // Q is the hit on the local unit sphere
float shade; vec3 key;
float nearest,part,phase;

void oval(vec3 center,vec3 r,vec3 axis,float id){
    vec3 u=normalize(axis),w=normalize(cross(u,vec3(0,0,1))),k=cross(u,w);
    mat3 basis=mat3(u,w,k);
    vec3 o=(eye-center)*basis/r,d=-view*basis/r;
    float a=dot(d,d),b=dot(o,d),disc=b*b-a*(dot(o,o)-1.0);
    if(disc<=0.0)return;
    float t=(-b-sqrt(disc))/a;
    if(id==1. && (eye-view*t).y*center.y<0.)return;
    if(t<nearest){
        nearest=t;part=id;Q=o+d*t;N=normalize(basis*(Q/r));
    }
}
void body(vec3 c,vec3 r,float id){oval(c,r,vec3(1,0,0),id);}
float segDist(vec3 p,vec3 a,vec3 b){
    vec3 v=b-a;
    return length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.,1.));
}
vec3 surface;
void link(vec3 a,vec3 b,float r,float id){
    {
        vec3 ray=surface+key*max(0.,dot(.5*(a+b)-surface,key));
        float rayGap=segDist(ray,a,b)-r;
        shade=min(shade,.56+.44*smoothstep(-.035,.085,rayGap));
        float gap=segDist(surface,a,b)-r;
        shade=min(shade,.09+.91*smoothstep(-.012,.13,gap));
    }
    oval((a+b)*.5,vec3(length(b-a)*.5+.94*r,r,r),b-a,id);
}
float barkZ(float y){return sqrt(max(0.0,1.21-y*y))-1.1;}
void scout(){
    for(int h=0;h<2;h++)
        body(vec3(-.32,.052*(2.*float(h)-1.),.39),vec3(.94,.436,.386),1.);
    body(vec3(-.28,0,.277),vec3(.87,.478,.211),5.);
    body(vec3(.50,0,.39),vec3(.388,.414,.344),2.);
    body(vec3(.858,0,.37),vec3(.317,.313,.278),3.);
    for(int j=0;j<2;j++){
        float s=float(j)*2.-1.;
        body(vec3(.983,.242*s,.433),vec3(.167,.111,.149),4.);
        link(vec3(1.06,.12*s,.33),vec3(1.25,.07*s,.28),.061,5.);
        vec3 a=vec3(1.077,.19*s,.492);
        for(int i=0;i<12;i++){
            float f=float(i)/11.;
            float ang=.52+f*.55+.24*sin(phase+s+f);
            vec3 b=a+vec3(cos(ang),s*sin(ang),.85-1.5*f+.23*cos(phase+f+s))*(s>0.?.056:.065);
            link(a,b,.016+.015*smoothstep(.55,.95,f),5.);
            a=b;
        }
        for(int i=0;i<3;i++){
            float f=float(i)-1.;
            vec3 root=vec3(.16+.48*f,.22*s,.245);
            vec3 knee=vec3(.13+.74*f,(.63-.07*f*f)*s,.31+.055*f);
            float y=(.748-.13*f*f)*s;
            vec3 toe=vec3(.08+1.01*f,y,barkZ(y)+.015);
            link(root,knee,.072,6.);
            link(knee,toe,.044,5.);
            body(knee,vec3(.046),5.);
            for(int k=0;k<5;k++){
                vec3 spur=mix(knee,toe,.25+.14*float(k));
                link(spur,spur+vec3(.047,.085*s,-.032),.009,5.);
            }
            for(int m=0;m<4;m++){
                vec3 b=toe+vec3(.058*(f==0.?-.55:f),s*.023,0);
                b.z=barkZ(b.y)+.018;
                link(toe,b,.027-.003*float(m),5.);
                toe=b;
            }
        }
    }
}
vec3 lightBRDF(vec3 n,vec3 l,vec3 f0,float alpha,vec3 base){
    vec3 h=normalize(view+l);
    float NoV=max(dot(view,n),.0001),NoL=max(dot(n,l),0.);
    float vis=visibilitySmithGGX(NoV,NoL,alpha);
    return NoL*(base+distributionGGX(clamp(dot(n,h),0.,1.),alpha)*vis*
        fresnelSchlick(clamp(dot(view,h),0.,1.),f0));
}
vec3 forest(vec2 p){
    vec3 c=mix(vec3(.003,.016,.023),vec3(.17,.33,.17),smoothstep(-.4,.64,fbm(p*1.8,3)));
    for(int i=0;i<54;i++){
        vec3 h=hash32(vec2(i,5));
        float d=length(p-(h.xy-.5)*vec2(5.,3.));
        float r=.09+.18*h.z;
        c+=mix(vec3(.015,.075,.061),vec3(.66,.48,.17),pow(h.z,6.))*
            (1.-smoothstep(r*.56,r*1.23,d));
    }
    return c*.36;
}
// Cell margins are broken bark fissures.
vec2 flakes(vec2 uv){
    vec2 a=vec2(5.);
    for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){
        vec2 g=vec2(i,j),d=g+.13+.74*hash22(floor(uv)+g)-fract(uv);
        float f=dot(d,d);
        a=vec2(min(f,a.x),min(max(f,a.x),a.y));
    }
    return vec2(sqrt(a.y)-sqrt(a.x),a.x);
}
float wood(vec2 p){
    vec2 q=p*vec2(2.65,14.);
    q+=vec2(.5,1.)*fbm(q*.68,5)+.075*gradientNoise(q*5.);
    vec2 f=flakes(q);
    return .44*smoothstep(.0,.18,f.x)-.22*f.y+.64*fbm(q*vec2(1.6,3.),4)+.32*fbm(p*82.,3)
        +.48*fbm(p*vec2(3.,11.),4);
}
// Rounded hexagonal punctures on the curved cuticle.
vec3 dimples(vec2 uv){
    uv.y*=1.1547;
    uv.x+=.5*mod(floor(uv.y),2.);
    vec2 d=fract(uv)-.5+.24*(hash22(floor(uv))-.5);
    float f=exp(-19.*dot(d,d));
    return vec3(f*d,f);
}
vec3 renderScout(vec2 p){
    view=normalize(vec3(0,-.475,.88));
    eye=vec3(p.x,p.y*view.z,-p.y*view.y)+view*4.;
    nearest=20.;part=0.;
    body(vec3(0,0,-1.1),vec3(100.,1.1,1.1),7.);
    key=normalize(vec3(1.25*sin(phase),1.,.86+.64*cos(phase)));
    surface=eye-nearest*view;
    shade=1.;
    scout();
    if(part==0.){
        if(DEBUG_MODE==6)return vec3(0.);
        return forest(p);
    }
    vec3 x=eye-nearest*view;
    vec3 n=N,base=vec3(.007,.012,.009),metal=vec3(.044);
    float alpha=.19,ao=1.;

    float shadow=1.;
    if(part==7.){
        vec2 uv=vec2(x.x,atan(x.y,x.z+1.1));
        float g=wood(uv);
        vec2 slope=vec2(wood(uv+vec2(.004,0)),wood(uv+vec2(0,.004)))-g;
        n=normalize(n-2.6*(vec3(slope.x,0,0)+slope.y*vec3(0,n.z,-n.y)));
        float moss=smoothstep(.08,.38,fbm(uv*4.,5)+.22*gradientNoise(uv*59.));
        base=mix(vec3(.099,.049,.025),vec3(.105,.137,.064),moss)*(.19+1.42*max(0.,g));
        ao=shade*(.24+.76*smoothstep(.39,.88,length(x.xy*vec2(.56,1.))));
        vec3 q=x-vec3(-.07,0,.39);
        vec3 d=key*vec3(.4,1.,1.35);
        q*=vec3(.4,1.,1.35);
        shadow=.04+.96*smoothstep(.36,.72,length(q+d*max(0.,-dot(q,d)/dot(d,d))));
        alpha=.52;metal=vec3(.012);
    }else if(part<=3. || part==6.){
        vec3 grain=hash33(floor(x*290.))-.5;
        float angle=atan(-Q.y,-Q.z+.00001);
        float arc=angle+sign(x.y)*.12;
        vec2 uv=vec2(asin(clamp(Q.x,-1.,1.))*.92,arc*.413);
        uv.y+=.006*fbm(uv*13.,3);
        bool wing=part==1.;
        vec3 pit=dimples(wing?uv*vec2(41.,31.):x.xy*60.);
        vec3 tangent=normalize(vec3(.0001,n.z,-n.y));
        float groove=wing?sin(uv.y*195.):0.;
        float join=wing?abs(x.y):abs(x.x-.294);
        n=normalize(n+grain*.041+vec3(pit.x,0,0)*.49+
            tangent*(.56*pit.y+.051*groove-.25*sign(x.y)*exp(-join*105.)));
        float edge=1.-max(0.,dot(view,n));
        float stain=fbm(x*13.,4,2.01,.5);
        float band=abs(arc)+.39*Q.x*Q.x+.075*stain+.035*sin(15.*Q.x)+.23*exp(-32.*Q.x*Q.x);
        float gilt=smoothstep(.51,.8,abs(Q.x)+.12*stain);
        if(wing){
            // Broken copper border and satellite flecks.
            float marking=abs(band-.91)+.057*sin(21.*Q.x+stain*5.)+.035*stain;
            gilt=1.-smoothstep(.097,.135,marking);
            ao*=.4+.6*smoothstep(.0,.065,abs(marking-.143));
            float spots=length(vec2(fract(3.7*Q.x+.2)-.5,(band-1.35)*2.7));
            gilt=max(gilt,1.-smoothstep(.12,.19,spots+.1*stain));
        }
        float film=clamp(.34+.22*stain+.32*Q.x+.6*edge+.09*groove,0.,1.);
        metal=mix(vec3(.042,.41,.105),vec3(.006,.091,.265),film);
        metal=mix(metal,mix(vec3(.86,.48,.045),vec3(.51,.082,.017),film),gilt);
        if(part==2.){
            float lip=abs(Q.x+.48-.18*Q.y*Q.y);
            ao*=.38+.62*smoothstep(.0,.045,lip);
            metal=mix(metal,vec3(.81,.38,.032),1.-smoothstep(.014,.034,abs(lip-.056)));
        }
        metal*=.84+.26*stain;
        if(wing)ao*=.07+.93*smoothstep(.001,.016,join);
        ao*=1.-.56*pit.z;
        alpha=SHELL_ALPHA+.062*pit.z+.029*stain+.025*grain.x;
    }else if(part==4.){
        vec3 cells=dimples(vec2(atan(Q.x,Q.z+.0001),asin(clamp(Q.y,-1.,1.)))*8.);
        n=normalize(n+vec3(cells.x,0,cells.y)*.48);
        base=vec3(.008,.004,.002)*(.6+cells.z);
        alpha=.068; metal=vec3(.084,.077,.083);
    }else{
        metal=vec3(.089,.102,.097);
        alpha=.156;
    }
    if(part<7.){
        ao*=.28+.72*smoothstep(.0,.42,x.z-barkZ(x.y));
        if(part==1.)ao*=.15+.85*smoothstep(.0,.11,length((x-vec3(.50,0,.39))/vec3(.388,.414,.344))-1.);
    }
    vec3 c=.26*base+.049*metal;
    c+=lightBRDF(n,key,metal,alpha,base)*vec3(3.8,3.4,2.4)*shadow*KEY_POWER;
    if(part<7.)c+=lightBRDF(n,normalize(vec3(-.17,-1.,.26)),metal,alpha,base)*vec3(.26,.37,.48);
    c+=lightBRDF(n,normalize(vec3(-1.,-.66,.65)),metal,alpha,base)*vec3(.39,.64,1.);
    c+=lightBRDF(n,normalize(vec3(.96,-.55,.22)),metal,alpha,base)*vec3(.98,.54,.23);
    // Reflected gaps in the canopy
    vec3 r=reflect(-view,n);
    float sky=.73*smoothstep(-.12,.68,r.z+.21*fbm(r*5.,3,2.01,.5));
    vec3 F=fresnelSchlick(clamp(dot(n,view),0.,1.),metal);
    if(part<7.)c+=F*(sky*vec3(.36,.55,.72)+vec3(.18,.072,.025)*max(0.,-r.z))*
        (.37+smoothstep(.06,.28,abs(r.x+.42*r.y)));
    if(part<7.){
        if(part==4.)c+=F*6.*smoothstep(.974,.998,dot(r,normalize(vec3(-.42,-.18,1.))));
        float strip=exp(-pow(abs(r.z-.57-.21*r.x)*5.,2.))*smoothstep(.15,.48,r.y);
        c+=F*strip*vec3(1.18,1.61,1.85);
        c+=F*vec3(.49,.62,.75)*smoothstep(.75,.98,-r.y);
    }
    #if DEBUG_MODE == 6
    float nv=max(.0001,dot(n,view)),nl=max(.0,dot(n,key));
    return vec3(4.*nl*nv*visibilitySmithGGX(nv,nl,alpha));
    #endif
    return c*ao*(1.-.46*smoothstep(1.05,2.4,length(p)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.);
    vec3 c=vec3(0);
    for(int i=0;i<AA;i++)for(int j=0;j<AA;j++){
        vec2 p=(2.*(fragCoord+(vec2(i,j)+.5)/float(AA)-.5)-iResolution.xy)/iResolution.y;
        p=mat2(.988,-.155,.155,.988)*p*1.25+vec2(.125,.064);
        c+=tonemapAgXPunchy(renderScout(p));
    }
    fragColor=vec4(linearToSrgb(c/float(AA*AA)),1);
}
