// Chromatic étude II — the sharpener's bench
// @render time=0.65
#define DEBUG_MODE 0
// @variant DEBUG_MODE=3
#define AA 3
const float pitch=2.11;
const float zoom=4.66;
const mat2 camera=mat2(.9539392,.3,-.3,.9539392);

float sqrP(float x){return x*x;}
float bellP(float x){return exp(-x*x);}
float seedP(float id){return hash12(vec2(id,42));}
float startY(float id,float t){
    float wave=t-id*TAU/7.;
    return 2.19+.315*pitch*(id-3.)+.85*sin(wave)+.17*sin(2.*wave-.7)
           +.54*(hash12(vec2(id,3))-.5);
}
float taper(float id){return .222+.046*seedP(id);}
float blunt(float id){return .048+.077*hash12(vec2(id,73));}

// Project the whole tool onto the sheet. A broad penumbra at the point
// tightens to a dark contact strip where the bottom face rests.
float castP(vec2 p,float t,float id){
    if(id<0.||id>6.)return 1.;
    float x=p.x-(id-3.)*pitch;
    float y=startY(id,t)-p.y;
    float r=clamp(blunt(id)+(y-.48)*taper(id),0.,1.);
    float d=max(.46-y,abs(x-.96)-1.38*r);
    float contact=max(-y,abs(x)-.82*min(1.,r+.08));
    return (.12+.88*smoothstep(-.39,.43,d))*(.13+.87*smoothstep(-.22,.4,contact));
}

// Hexagon clipped by its sharpening cone, with rolled lacquer shoulders.
// Carry the derivative of the smooth minimum for the surface normal.
vec2 barrel(float x,float angle){
    vec2 h=vec2(2.,0.);
    for(int k=-1;k<=1;k++){
        float a=angle+float(k)*TAU/6.;
        vec2 plane=vec2((.8660254-x*sin(a))/cos(a),tan(a));
        float w=clamp(.5+.5*(h.x-plane.x)/.126,0.,1.);
        h=mix(h,plane,w);
        h.x-=.126*w*(1.-w);
    }
    return h;
}

// Crumbs of fractured wax on cotton paper, fixed in table space.
vec3 sheet(vec2 p,float t,float id){
#if DEBUG_MODE == 3
    return vec3(.004);
#endif
    float shadow=castP(p,t,id)*castP(p,t,id-1.)*castP(p,t,id+1.);
    vec2 paper=camera*p;
    float tooth=valueNoise(paper*vec2(53,86));
    float pulp=valueNoise(paper*vec2(13,29));
    vec3 c=vec3(.038,.047,.054)*(.43+.86*tooth+.31*pulp);
    c*=.71+.48*valueNoise(p*.84);
    for(int j=0;j<2;j++){
        vec2 uv=p*(j==0?4.:11.);
        vec2 cell=floor(uv);
        vec2 u=fract(uv)-.5;
        vec2 rand=hash22(cell);
        float area=valueNoise(p*1.7);
        if(rand.x<.17*area*area*area*area+.003){
            u-=(hash22(cell+75.)-.5)*.46;
            float a=rand.y*TAU;
            u=mat2(cos(a),sin(a),-sin(a),cos(a))*u;
            float d=max(abs(u.y+.24*u.x),abs(u.x)*.54)-.125*hash12(cell+5.);
            c*=.3+.7*smoothstep(-.03,.09,d);
            if(d<0.)c=pow(debugIdColor(clamp(id,0.,6.)),vec3(3.))*(u.y>0.?.8:.29);
        }
    }
    return c*shadow*(.38+1.45*bellP((p.x+.38*p.y+3.)*.18));
}

// Die-stamped shade numbers, in units of the pencil radius.
float lineP(vec2 p,vec2 a,vec2 b){
    vec2 d=b-a;
    return length(p-a-d*clamp(dot(p-a,d)/dot(d,d),0.,1.));
}
float stampP(vec2 p,float id){
    float frame=abs(length(p)-.31)-.009;
    float d=abs(length(p*vec2(1.45,1.))-.155);
    if(id==1.){
        d=min(lineP(p,vec2(.01,-.15),vec2(.01,.15)),
              lineP(p,vec2(.01,.15),vec2(-.072,.093)));
        d=min(d,lineP(p,vec2(-.069,-.15),vec2(.085,-.15)));
    }
    if(id==2.){
        vec2 u=p-vec2(0,.066);
        d=max(abs(length(u)-.094),-u.y-.047*step(0.,u.x));
        d=min(d,lineP(p,vec2(.082,.019),vec2(-.098,-.15)));
        d=min(d,lineP(p,vec2(-.098,-.15),vec2(.098,-.15)));
    }
    if(id==3.){
        vec2 u=vec2(p.x,abs(p.y)-.08);
        d=max(abs(length(u)-.08),min(-u.x,-u.y-.018));
    }
    if(id==4.){
        d=min(lineP(p,vec2(.059,-.15),vec2(.059,.15)),
              lineP(p,vec2(.059,.15),vec2(-.12,-.045)));
        d=min(d,lineP(p,vec2(-.12,-.045),vec2(.12,-.045)));
    }
    if(id==5.){
        vec2 u=p+vec2(0,.053);
        d=max(abs(length(u)-.103),min(-u.x-.052,u.y+.037));
        d=min(d,lineP(p,vec2(-.069,.049),vec2(-.069,.15)));
        d=min(d,lineP(p,vec2(-.069,.15),vec2(.095,.15)));
    }
    if(id==6.){
        d=abs(length(p+vec2(0,.063))-.097);
        d=min(d,lineP(p,vec2(-.089,-.025),vec2(.051,.16)));
    }
    return min(frame,d-.019);
}

vec3 pencil(vec2 p,float t){
    float id=floor(p.x/pitch+3.5);
    float x=p.x-(id-3.)*pitch;
    float y=startY(id,t)-p.y;
    float s=seedP(id);
    float tilt=.22*(s-.44)+.016*sin(t-id*.897-.45);
    vec2 h=barrel(x,tilt);
    if(id<0.||id>6.||y<0.||h.x< -sin(tilt)*sign(x)||abs(x)>1.)
        return sheet(p,t,id);

    vec2 q=vec2(x,y)+vec2(31.3,13.7)*id;
    float micro=valueNoise(q*68.);
    float slope=taper(id);
    float cap=blunt(id);
    float r=cap+slope*y;
    float rough=valueNoise(q*vec2(21.,28.));
    float cut= .012*(rough-.5)+.007*(micro-.5);
    // Worn, slightly canted end with a rounded transition into the bevel.
    float tip=y+(.42-s)*x;
    float roundEnd=clamp(tip/cap,0.,1.);
    r*=sqrt(max(0.,roundEnd*(2.-roundEnd)));
    r+=cut;
    if(abs(x)>r||tip<0.)return sheet(p,t,id);
    vec3 code=debugIdColor(id);
#if DEBUG_MODE == 3
    return srgbToLinear(code);
#endif
    vec3 dye=pow(code,vec3(3.15));
    float z=sqrt(max(.000001,r*r-x*x));
    float face=z-h.x;
    float coreEdge=.353+.049*s+.013*(valueNoise(vec2(q.x*27.,id))-.5);
    bool wax=r<coreEdge;
    bool coat=face>0.;
    vec3 n;
    vec3 albedo;
    float shine;
    float gloss;
    float fibre=valueNoise(q*vec2(55.,1.7));
    float rim=0.;
    if(coat){
        // Orange-peel enamel and narrow wear through the paint at the cut.
        float ripple=valueNoise(q*vec2(9.,2.));
        n=normalize(vec3(h.y+.014*(ripple-.5)+.005*(fibre-.5),.012*(micro-.5),1.));
        albedo=dye*(.51+.12*fibre+.09*micro);
        float worn=1.-smoothstep(.001,.008+.019*rough,face);
        albedo=mix(albedo,vec3(.77,.42,.17),worn);
        shine=.42+.23*ripple;
        gloss=.055;
        rim=.28;
    }else{
        float a=atan(x,z);
        // Slight polygonal chatter and a spiral knife track fixed to the wood.
        float phase=(23.+11.*s)*a+1.6*s+.45*y;
        float split=valueNoise(vec2(a*5.+id,y*1.5));
        float helical=TAU*y*(4.7+2.*s)+a+.75*sin(phase*.22)+1.7*split;
        float track=pow(.5+.5*cos(helical),7.);
        float knot=valueNoise(q*vec2(5.,1.));
        vec2 uv=vec2(q.x+.065*knot+.016*sin(3.*y+s),q.y);
        float veins=valueNoise(uv*vec2(17.,.82));
        float straws=valueNoise(uv*vec2(67.,3.));
        float pits=smoothstep(.66,.94,straws)*smoothstep(.25,.65,veins);
        float da=.021*sin(phase)*split+.13*(straws-.5)+.09*(micro-.5);
        float dy=slope+.023*sin(helical)*split+.13*(rough-.5);
        n=normalize(vec3(sin(a+da),dy,cos(a+da)));
        float lightness=.08+.46*veins+.30*straws+.18*micro+.08*knot;
        albedo=mix(vec3(.24,.076,.022),vec3(1.,.76,.48),lightness);
        albedo*=1.-.64*pits-.11*track*split;
        albedo*=1.-.29*bellP((r-coreEdge)*53.)-.18*bellP(face*74.);
        shine=.065;
        gloss=.32;
        rim=.16;
        if(wax){
            n=normalize(n+vec3(.23*(rough-.5),(1.-roundEnd)*2.,.19*(micro-.5)));
            albedo=dye*(.47+.5*micro+.3*rough-.14*track)+.004;
            shine=.15+.27*micro;
            gloss=.19;
            rim=.36;
        }
    }
    vec3 key=normalize(vec3(-1.,.53,.65));
    vec3 v=vec3(0,0,1);
    vec3 refl=reflect(-v,n);
    float diffuse=max(0.,dot(n,key));
    float edge=pow(max(0.,1.-n.z),3.);
    float width=gloss+.026;
    // Long strip softboxes, flag and a cool bounce card.
    float strip=bellP((refl.x+.48-.065*y)/width)*smoothstep(.1,.65,refl.z);
    float kick=bellP((refl.x-.86)/(.07+gloss))*smoothstep(-.76,.12,refl.z);
    float spec=bellP(length(refl-key)/(.18+gloss));
    vec3 warm=vec3(1.26,1.03,.79);
    vec3 cool=vec3(.56,.77,1.);
    float depth=coat?h.x:z;
    float occ=1.;
    if(id>0.){
        float ny=startY(id-1.,t)-p.y-.36;
        float nr=clamp(ny*taper(id-1.)+blunt(id-1.),0.,1.);
        occ=.13+.87*smoothstep(-.09,.35,depth+.62*(pitch+x)-1.19*nr);
    }
    float ao=.27+.73*smoothstep(-.04,.58,depth+1.-min(1.,r));
    vec3 lit=warm*(albedo*diffuse*1.46+shine*(strip*.37+spec*2.3))*occ;
    lit+=cool*(albedo*(.10+.14*max(0.,n.x))+kick*shine*.65+rim*edge);
    if(coat && abs(y-4.87)<.39 && abs(x)<.58){
        vec2 local=vec2((x-.866*sin(tilt))/cos(tilt),4.87-y);
        float press=stampP(local,id)+.006*(micro-.5);
        float edgeLight=stampP(local+vec2(-.007,.007),id)-press;
        lit*=1.-.72*bellP((press-.009)*102.);
        vec3 gold=vec3(1.0,.604,.188)*(.39+1.7*micro+1.5*sin(34.*local.y+id)+1.7);
        gold*=clamp(.63+edgeLight*88.,.08,1.7);
        lit=mix(lit,gold*occ,1.-smoothstep(-.004,.004,press));
    }
    return lit*ao*(.50+.62*bellP((p.x+2.)*.15));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 sum=vec3(0);
    float t=TAU*fract(iTime/3.);
    for(int i=0;i<AA*AA;i++){
        vec2 off=(vec2(i%AA,i/AA)+.5)/float(AA)-.5;
        vec2 uv=(2.*(fragCoord+off)-iResolution.xy)/iResolution.y;
        vec3 c=pencil(camera*(uv*zoom+vec2(.30,0.)),t);
#if DEBUG_MODE == 0
        c=tonemapAgXPunchy(c*1.62/(1.+.16*dot(uv,uv)));
#endif
        sum+=c/float(AA*AA);
    }
    fragColor=vec4(linearToSrgb(sum)+ditherTPDF(fragCoord,0),1);
}
