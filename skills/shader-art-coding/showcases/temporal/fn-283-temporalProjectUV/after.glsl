// Lantern nursery | three seconds at the forest floor
// @render time=0.6
const float lens=2.4;
const float turn=6.2831853;
vec3 eye;
mat3 basis;
float phase,px;
vec3 projectPoint(vec3 p){
    vec3 uvz=temporalProjectUV(p,eye,basis,lens,iResolution.x/iResolution.y);
    return vec3((uvz.xy-.5)*iResolution.xy*(2./iResolution.y),uvz.z);
}
float sq(float x){return x*x;}
vec3 flight(float i,float t){
    vec3 h=hash32(vec2(i,8));
    if(i==0.)return vec3(.60+.22*cos(t),.10+.19*sin(t)+.045*cos(2.*t),.12+.05*sin(t));
    return vec3((h.xy-.5)*vec2(5.8,3.6),-4.5*h.z-.4)+.11*vec3(cos(t+i),sin(t*2.+i),sin(i+t));
}
vec3 cameraAt(float t){return vec3(.105*sin(t),.04*cos(t),lens);}
vec3 lanterns(vec3 c,vec2 uv,float lo,float hi){
    // Both endpoints move during the shutter interval.
    float previous=phase-.07;
    vec3 oldEye=cameraAt(previous);
    mat3 oldBasis=cameraMatrix(oldEye,vec3(0),0.);
    for(int j=1;j<27;j++){
        float i=float(j);
        vec3 a=projectPoint(flight(i,phase));
        if(a.z<=lo||a.z>hi)continue;
        vec3 prev=temporalProjectUV(flight(i,previous),oldEye,oldBasis,lens,iResolution.x/iResolution.y);
        vec2 oldUV=(prev.xy-.5)*iResolution.xy*(2./iResolution.y);
        vec2 v=oldUV-a.xy,d=uv-a.xy;
        d-=v*clamp(dot(d,v)/max(dot(v,v),1.e-8),0.,1.);
        float r=length(d);
        float w=.004*lens/a.z;
        float blur=.089*abs(1.-lens/a.z);
        float pulse=.035+.62*pow(.5+.5*cos(phase*2.+i*13.-2.),3.);
        float disk=1.-smoothstep(w+blur*.65,w+blur+px,r);
        c+=vec3(1.,.63,.056)*pulse*(disk*4.*w/(w+blur)+.42*exp(-r/(3.*w))+.04*exp(-r/(10.*w)));
    }
    return c;
}
// Bent rachis with opposite tapered pinnae.
vec3 fern(vec3 c,vec2 uv,vec3 base,float angle,float size,float shade){
    vec3 a=projectPoint(base);
    float sc=size*lens/a.z;
    vec2 axis=vec2(cos(angle),sin(angle));
    vec2 p=(uv-a.xy)/sc;
    p=vec2(dot(p,vec2(axis.y,-axis.x)),dot(p,axis));
    p.x-=p.y*p.y*(.25+.04*sin(phase+angle));
    float x=abs(p.x),y=p.y-.43*x-.72*x*x;
    y+=.018*smoothstep(-.07,.07,p.x)+.013*sin(p.y*20.+angle);

    float u=fract(y*21.)-.5;
    float len=.21*sqrt(max(0.,1.-sq((y*21.-7.)/13.)))*(.87+.13*sin(y*32.+angle));
    float f=x/max(len,.001);
    float blade=max((abs(u)-.48*sqrt(max(0.,1.-f*f)))/21.,x-len);
    blade=max(blade,max(-y,y-.94));
    blade+=.023*abs(sin(15.*y+angle))*x;
    float dist=min(blade,max(x-.008*(1.-p.y),abs(p.y-.5)-.5));
    float soft=(px+.11*abs(1.-lens/a.z))/sc;
    vec3 leaf=vec3(.044,.18,.089)*shade*(.65+.32*x+.27*sin(p.y*18.+angle));
    return mix(c,leaf,1.-smoothstep(-soft,soft,dist));
}

// Log spiral with a tangent-matched stalk
vec3 stem(float s){
    float a=s*10.2;
    float r=.621*exp(-.155*a);
    vec2 p=r*vec2(-cos(a),sin(a));
    if(s<0.)p=vec2(-.621+.982*s+2.*s*s,s*6.334);
    p+=vec2(-.27+.041*sin(phase)*smoothstep(-.22,0.,s),.12);
    return vec3(p,.024*sin(a));
}
float widthAt(float s){return .093-.054*s;}
float pulse(){return .22+.78*pow(.5+.5*cos(phase*2.-2.),2.);}
vec3 crozier(vec3 c,vec2 uv){
    float best=10.,along=0.,side=0.;
    vec3 a=projectPoint(stem(-.24));
    float hair=0.,shade=0.,fold=0.;
    vec3 bud=vec3(0);
    for(int j=1;j<=155;j++){
        float s=-.24+.008*float(j);
        vec3 b=projectPoint(stem(s));
        vec2 v=b.xy-a.xy;
        float k=clamp(dot(uv-a.xy,v)/dot(v,v),0.,1.);
        vec2 d=uv-a.xy-v*k;
        float w=widthAt(s-.008*(1.-k))*lens/mix(a.z,b.z,k);
        float dist=length(d)/w;
        vec2 T=normalize(v),N=vec2(T.y,-T.x);
        if(dist<best){
            best=dist;
            along=s-.008*(1.-k);
            side=dot(d,N)/w;
        }
        vec3 seed=hash32(vec2(j,73));
        if(dist<4.6){
            vec2 q=vec2(dot(uv-b.xy,N),dot(uv-b.xy,T))/w;
            // Curved overlapping pinnae in the sheltered inner groove
            if(j%3==0){
                float span=(2.74-s*1.74)*(.83+.29*seed.x);
                float x=(q.x-.29)/span;
                float y=(q.y-(.68+.46*seed.z)*x-.46*x*x)/(.79+.28*seed.y);
                float u=2.*x-1.;
                float r=length(vec2(u,y))+.062*sin(34.*x+seed.z)*abs(y);
                shade=max(shade,1.-smoothstep(.76,1.52,r));
                float mask=1.-smoothstep(1.-px/w,1.+px/w,r);
                if(r<1.37){
                    float rib=sin(48.*x-3.*abs(y)+seed.x*2.);
                    float curl=sqrt(max(0.,1.-r*r));
                    float light=.06+.52*curl*curl+.28*y+.21*rib*curl+.41*exp(-abs(y)*18.);
                    vec3 green=mix(vec3(.026,.085,.005),vec3(.36,.49,.036),clamp(x+.15*seed.x,0.,1.));
                    vec3 ink=green*max(.08,light)+vec3(.28,.48,.21)*pow(max(0.,curl*.82+y*.56),18.);
                    ink+=vec3(.31,.44,.056)*pow(max(x,0.),6.);
                    bud*=1.-.84*(1.-smoothstep(.79,1.37,r));
                    bud=mix(bud,ink*(.57+.43*seed.y),mask);
                    fold=mix(fold,1.,mask);
                }
            }
            for(int h=0;h<4;h++){
                vec3 rnd=hash32(vec2(j,h));
                float t=(-q.x-.86)/(.14+.38*rnd.x);
                float line=abs(q.y+(rnd.y*length(v)/w)-t*(rnd.z-.15)-.12*t*t);
                hair=max(hair,(1.-smoothstep(.0,px/w*1.1,line))*smoothstep(0.,.3,t)*(1.-smoothstep(.48,1.,t)));
            }
        }
        a=b;
    }
    vec2 flame=projectPoint(flight(0.,phase)).xy;
    float lamp=pulse()*exp(-length(uv-flame)*4.8);
    c=mix(c,bud+lamp*vec3(1.8,.69,.015),fold);
    if(best<1.1){
        float h=sqrt(max(0.,1.-best*best));
        float u=asin(clamp(side,-1.,1.));
        float fiber=fbm(vec2(u*14.,along*32.),3);
        float ridge=sin(21.*u+fiber*1.7);
        float mottling=fbm(vec2(u*6.,along*107.),4);
        vec3 leaf=mix(vec3(.016,.052,.004),vec3(.15,.28,.027),.52+.36*side+.35*mottling);
        leaf*=max(.07,.48+.37*side+.15*ridge+.43*fiber);
        leaf*=1.-.88*shade;
        leaf+=vec3(.21,.48,.28)*pow(max(0.,h*.81-side*.58+.036*ridge),28.)*(.39+.32*fiber);
        leaf+=vec3(.46,.86,.23)*pow(min(best,1.),7.)*(.55-.39*side);
        leaf+=vec3(2.,.75,.04)*lamp*(.5+.5*abs(side));
        c=mix(c,leaf,1.-smoothstep(.96,1.04,best));
    }
    return mix(c,vec3(1.35,1.17,.43)+lamp,hair*.39);
}
float oval(vec2 p,vec2 size){
    return 1.-smoothstep(.92,1.08,length(p/size));
}

// Sessile dew beads: inverted canopy, specular window and a transmitted crescent.
vec3 dew(vec3 c, vec2 uv, float s, float offset,float radius){
    vec3 a=projectPoint(stem(s)), b=projectPoint(stem(s+.001));
    vec2 t=normalize(b.xy-a.xy);
    vec2 q=(uv-a.xy-offset*widthAt(s)*vec2(t.y,-t.x)*lens/a.z)*a.z/(radius*lens);
    float r=length(q);
    if(r>2.)return c;
    c*=1.-.78*exp(-2.*dot(q+vec2(.12,.41),q+vec2(.12,.41)));
    float z=sqrt(max(0.,1.-r*r));
    vec3 n=vec3(q,z);
    vec3 sky=vec3(.12,.32,.38)*smoothstep(.05,.92,q.y)+vec3(.009,.031,.017);
    vec3 glass=mix(c*(.32+.63*z),sky,.38+.62*pow(1.-z,3.));
    glass+=vec3(.86,1.,.26)*exp(-25.*sq(r-.72))*max(0.,-q.y)*.95;
    glass+=vec3(3.,4.,4.)*exp(-53.*dot(q-vec2(-.29,.54),q-vec2(-.29,.54)));
    glass+=vec3(1.,.65,.09)*pulse()*pow(max(0.,dot(n,normalize(vec3(.78,.16,.52)))),74.);
    return mix(c,glass,1.-smoothstep(.91,1.08,r));
}
vec3 beetle(vec3 c,vec2 uv){
    vec3 a=projectPoint(flight(0.,phase));
    vec2 q=(uv-a.xy)*a.z/lens;
    float r=length(q);
    q=mat2(.8,.6,-.6,.8)*q;
    q.x=abs(q.x);
    vec2 wing=q-vec2(.052,.054);
    wing=mat2(.83,-.55,.55,.83)*wing;
    wing.y*=1.2+.48*sin(phase*23.);
    float edge=length(wing/vec2(.074,.022));
    c=mix(c,vec3(.37,.63,.57),oval(wing,vec2(.074,.022))*(.12+.46*pow(min(edge,1.),6.)+.09*sq(cos(wing.y*270.+wing.x*31.))));
    c=mix(c,vec3(.018,.012,.005),oval(q-vec2(0,.046),vec2(.022,.048)));
    c+=vec3(.58,.12,.009)*oval(q-vec2(0,.062),vec2(.021,.015));
    c+=vec3(.48,.74,.67)*oval(q-vec2(.013,.081),vec2(.007,.005));
    c+=vec3(1.,.54,.028)*pulse()*(oval(q,vec2(.021,.032))*13.+1.62*exp(-r*29.)+.21*exp(-r*5.));
    return c;
}
vec3 exposure(vec2 fragCoord){
    phase=turn*fract(iTime/3.);
    px=2./iResolution.y;
    eye=cameraAt(phase);
    basis=cameraMatrix(eye,vec3(0),0.);
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec2 q=uv+.24*eye.xy;
    float haze=fbm(q*vec2(3.2,1.2),5);
    vec3 c=vec3(.001,.004,.008)+vec3(.048,.21,.25)*exp(-length(q-vec2(-.15,.88))*2.1+2.1*haze);
    for(int j=0;j<56;j++){
        vec3 rnd=hash32(vec2(j,1));
        float r=length(q-(rnd.xy-.5)*vec2(4.,2.3));
        c+=vec3(.034,.078,.063)*sq(rnd.z)*smoothstep(-.45,.9,q.y)*(1.-smoothstep(.032,.163,r));
    }
    c=fern(c,uv,vec3(-2.,-1.65,-1.3),1.78,3.2,.13);
    c=fern(c,uv,vec3(2.4,-1.6,-1.1),2.04,2.67,.09);
    c=lanterns(c,uv,0.,10.);
    c=crozier(c,uv);
    c=dew(c,uv,-.073,-.69,.048);
    c=dew(c,uv,-.085,-.42,.014);
    c=dew(c,uv,.134,-.7,.028);
    c=dew(c,uv,.145,-.53,.011);
    c=dew(c,uv,.273,-.78,.021);
    c=beetle(c,uv);
    c=fern(c,uv,vec3(.1,-1.14,.46),.58,1.77,.14);
    c=fern(c,uv,vec3(-1.1,-.95,.43),1.69,1.04,.052);
    c*=exp(-.42*dot(uv,uv));
    return tonemapAgX(c*1.65);
}

void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 sum=vec3(0);
    for(int j=0;j<4;j++){
        vec2 offset=vec2(float(j%2),float(j/2))*.5-.25;
        sum+=exposure(fragCoord+offset);
    }
    fragColor=vec4(linearToSrgb(.25*sum),1);
}
