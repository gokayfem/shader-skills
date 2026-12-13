// Papaver | transmitted light
#define DEBUG_MODE 0
const float tau=6.2831853;
float bell(float x){return exp(-x*x);}
vec2 turn(vec2 v,float a){return mat2(cos(a),sin(a),-sin(a),cos(a))*v;}
float transmission(float path,float sigma){
    // Poisson mixture. One additional null event per term.
    int n=0,bad=0;
    float T=1.,p=exp(-path),sum=p;
    for(int i=0;i<18;i++){
        ratioTrackStep(T,sigma,1.,n,bad);
        p*=path/float(n);
        sum+=T*p;
    }
    return bad>0?0.:sum;
}
const float WIND=.048;
const float PIGMENT=.38;
float noiseAt(vec2 p){return valueNoise(p)-.5;}
vec3 meadow(vec2 p){
    vec2 s=turn(p,.35);
    float sun=exp(-.75*dot(p-vec2(1.35,.94),p-vec2(1.35,.94)));
    float v=.5*noiseAt(s*vec2(5.,1.3))+.33*noiseAt(s*vec2(11.,3.))+.08*noiseAt(s*19.);
    vec3 c=mix(vec3(.001,.007,.011),vec3(.12,.24,.11),smoothstep(-.1,.57,v+.35*sun));
    c+=sun*vec3(.34,.25,.068);
    for(int j=0;j<48;j++){
        vec2 k=hash22(vec2(j,71));
        float d=length(p-(k-.5)*vec2(4.3,2.6));
        float radius=.032+.16*hash12(k*63.);
        c+=vec3(.92,.81,.39)*k.y*k.y*(.02+sun)*(.7+.3*smoothstep(.5,1.,d/radius))*(1.-smoothstep(radius*.73,radius+.021,d));
    }
    return c;
}
// Petal coordinates: fan angle, radius. Coarse pleats split into finer
// ridges toward the lip. All detail follows the bent tissue.
float folds(vec2 x,float phase){
    float b=x.x,r=x.y;
    float g=b+.039*sin(b*6.+2.*r+phase)+.017*sin(11.*b-5.*r);
    return .124*noiseAt(vec2(g*7.,r*1.4))+.055*noiseAt(vec2(g*19.,r*2.5))
          +.018*noiseAt(vec2(g*41.,r*4.3))+.007*noiseAt(vec2(g*94.,r*8.))
          +.044*sin(8.*b+phase+2.*r);
}
vec3 petals(vec2 p,vec3 bg,float t,float px){
    float r=length(p);
    vec3 c=bg;
    float lower=0.;
    for(int j=0;j<4;j++){
        float id=float(j);
        float phase=t+id*1.7;
        vec2 q=turn(p,-id*tau*.25-.25-.095*sin(id*7.)-.026*sin(phase));
        float b=atan(q.y,q.x+1e-6);
        if(abs(b)>1.75)continue;
        float k=b+id*9.;
        float edge=1.31-.45*b*b+.084*sin(4.*k)+.076*sin(9.*k+sin(phase)*.48)
                 +.057*noiseAt(vec2(k*23.,2.))+.014*noiseAt(vec2(k*61.,9.))
                 +.005*noiseAt(vec2(k*155.,3.))+WIND*sin(phase+2.*b);
        float d=edge-r;
        if(d<-.13)continue;
        float aa=px*1.2;
        float cover=smoothstep(-aa,aa,d);
        c*=1.-lower*.78*smoothstep(-.115,.022,d);
        if(cover<=0.)continue;
        vec2 x=vec2(k,r);
        float h=folds(x,phase);
        float slope=(folds(x+vec2(.006,0),phase)-folds(x-vec2(.006,0),phase))/.012;
        float lift=(folds(x+vec2(0,.01),phase)-folds(x-vec2(0,.01),phase))/.02;
        vec2 radial=p/max(r,.0001);
        vec2 grad=radial*(.48*r+lift*r+.65*bell(d*9.)+WIND*3.*sin(phase))
                 +vec2(-radial.y,radial.x)*slope*.62;
        vec3 normal=normalize(vec3(-grad,1.));
        vec3 L=normalize(vec3(.84,.68,-.86));
        float incidence=abs(dot(normal,L));
        float fiber=k+.026*sin(r*3.+7.*k)+.008*noiseAt(x*vec2(23,5));
        float vein=valueNoise(vec2(fiber*135.,r*4.));
        float cells=noiseAt(x*vec2(172,102));
        float uneven=noiseAt(x*vec2(36,17));
        float skin=1.+.49*uneven+.47*cells+.6*(vein-.5);
        float path=clamp((1.31+.36*skin-.32*bell(d*22.))/(.36+.78*incidence)+lower*.94,.2,5.);
        vec3 tr=vec3(transmission(path,PIGMENT),transmission(path,.91),transmission(path,.99));
        float sun=.14+1.36*smoothstep(-.95,1.53,p.x+p.y+2.*h);
        float base=smoothstep(.19,.88,r+.14*uneven+.15*h);
        vec3 red=vec3(2.42,.162,.045)*tr*sun*(.12+1.17*incidence)*exp(3.6*h)*skin;
        red+=vec3(.066,.001,.004)*(.54+normal.z);
        float spot=smoothstep(.32,.46,r+.064*sin(5.*k)+.05*vein+.036*uneven);
        red=mix(vec3(.007,.002,.012)*skin,red,spot)*(.23+.77*base);
        red+=vec3(.97,.58,.35)*bell(d*157.)*(.025+.36*sun*incidence);
        red+=vec3(.078,.027,.021)*pow(max(dot(normal,normalize(vec3(.56,.42,.65))),0.),21.)*skin*base*(.58+uneven);
        if(DEBUG_MODE==5)red=tr;
        c=mix(c,red,cover);
        lower=max(lower,cover);
    }
    return c;
}
vec3 pollen(vec2 p,vec3 c,float t,float px){
    float r=length(p);
    if(r>.65)return c;
    float a=atan(p.y,p.x+1e-6);
    c*=.31+.69*smoothstep(.24,.55,r);
    for(int j=0;j<4;j++){
        float layer=float(j);
        float count=47.-layer*5.;
        float sector=tau/count;
        float f=a/sector+layer*.39;
        for(int m=-1;m<=1;m++){
            float idx=floor(f+.5)+float(m);
            vec2 seed=hash22(vec2(mod(idx,count),layer+15.));
            float angle=(idx-layer*.39+.55*(seed.x-.5))*sector;
            vec2 q=turn(p,-angle);
            float len=.46-.057*layer+.078*(seed.y-.5)+.01*sin(t+angle*4.+seed.x*3.);
            float bend=(seed.x-.5)*.059+.008*cos(t+angle);
            q.y-=bend*sin(3.14159*q.x/len);
            float dist=length(vec2(q.x-clamp(q.x,.07,len),q.y));
            float glint=bell((q.y-.003)*450.);
            vec3 stem=vec3(.019,.007,.023)+vec3(.082,.055,.092)*glint*(.3+seed.x);
            c=mix(c,stem,1.-smoothstep(.005-px,.005+px,dist));
            vec2 v=turn(q-vec2(len,0.),(seed.x-.5)*2.2)/vec2(.014,.029);
            float grain=valueNoise((v+seed*11.)*vec2(1.8,3.8));
            float z=length(v)+.23*(grain-.5);
            vec3 pollenTint=mix(vec3(.035,.009,.019),vec3(1.18,.49,.071),smoothstep(.29,.91,grain+seed.y*.33));
            vec3 head=pollenTint*(.2+max(.0,.56+.39*v.y+.42*v.x))*(1.-.74*bell(v.x*5.));
            c*=1.-.56*bell(z*.68);
            c=mix(c,head,1.-smoothstep(.82,1.15,z));
        }
    }
    // Foreshortened capsule and scalloped stigma
    c*=.25+.75*smoothstep(.155,.245,length(p+vec2(.026,.017)));
    vec2 q=p-vec2(.003,.043);
    float b=atan(q.y,q.x+1e-6);
    float rib=.5+.5*cos(13.*b+.47*sin(5.*b)+length(q)*4.);
    float h=length(q)/(.177+.017*rib);
    float dust=valueNoise(q*165.);
    float key=(.57+3.1*(q.x+q.y))*(1.2-.61*h*h);
    vec3 core=vec3(.13,.21,.057)*(.41+rib*.61)*(.55+dust)*max(.06,key);
    core*=.34+.66*smoothstep(.1,.75,h);
    core+=vec3(.63,.58,.19)*pow(rib,6.)*smoothstep(.06,.61,h)*(.3+dust)*max(.08,key);
    core+=vec3(.36,.39,.12)*bell((h-.95)*23.)*dust;
    return mix(c,core,1.-smoothstep(.98,1.02,h));
}

// Defocused pubescent stalk behind the corolla
vec3 stalk(vec2 u,vec3 c,float t){
    float x=u.x+.137-.043*sin(t)*(1.+u.y)-.49*u.y*u.y;
    float rad=.038+.005*noiseAt(u*50.);
    float light=smoothstep(-rad,rad,x);
    vec3 green=mix(vec3(.002,.009,.006),vec3(.095,.14,.024),light*light);
    green*=.29+.71*smoothstep(.62,1.,-u.y);
    return mix(c,green,(1.-smoothstep(rad-.013,rad+.013,abs(x)))*(1.-smoothstep(-.34,-.1,u.y)));
}
// Sessile drops. Re-sample the pleats through a convex cap.
vec3 dew(vec2 p,vec3 c,float t,float px){
    for(int i=0;i<9;i++){
        vec2 seed=hash22(vec2(i,26));
        vec2 center=vec2(.915,.269)+(seed-.5)*vec2(.43,.36);
        float size=.009+.013*seed.x;
        if(i==0){center=vec2(.884,.294);size=.067;}
        else if(length(center-vec2(.884,.294))<.106)continue;
        if(i==1){center=vec2(-.56,.731);size=.043;}
        center=turn(center,.026*sin(t+(i==1?1.7:0.)));
        vec2 q=(p-center)/size;
        q.y*=.78;
        float r=length(q);
        if(r>2.4)continue;
        float aa=px/size;
        c*=1.-.71*bell(length(q+vec2(.35,.37))*.98);
        c+=vec3(.82,.17,.029)*bell(length(q+vec2(.73,.75))*3.);
        if(r>1.+aa)continue;
        float z=sqrt(max(0.,1.-r*r));

        vec3 through=petals(center+(p-center)*(.45-.64*z),vec3(0),t,px);
        vec3 lens=through*(.14+.67*z)*(.74-.48*q.y);
        lens+=vec3(2.9,1.12,.31)*bell(length(q+vec2(.42,.51))*3.8);
        lens+=vec3(.18,.24,.27)*pow(1.-z,3.);
        lens+=vec3(8.,6.8,4.)*bell(length(q-vec2(.49,.54)) * 7.);
        lens+=vec3(.83,.68,.48)*bell((r-.91)*19.)*smoothstep(.12,.84,q.y);
        c=mix(c,lens,1.-smoothstep(1.-aa,1.+aa,r));
    }
    return c;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float t=tau*fract(iTime/3.);
    vec3 col=vec3(0);
    for(int i=0;i<4;i++){
        vec2 offset=(vec2(i%2,i/2)-.5)*.5;
        vec2 u=(2.*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        vec2 p=turn(u+vec2(.137-.043*sin(t),-.024+.012*cos(t)),.16+.031*sin(t));
        p.y*=1.59+.045*cos(t);
        vec3 c=petals(p,stalk(u,meadow(u+.008*sin(t)),t),t,2./iResolution.y);
        if(DEBUG_MODE==0)c=dew(p,c,t,2./iResolution.y);
        if(DEBUG_MODE==0)c=pollen(p,c,t,2./iResolution.y);
        col+=.25*tonemapAgX(c*(1.2-.16*dot(u,u)));
    }
    fragColor=vec4(linearToSrgb(col),1);
}
