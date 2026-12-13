// Blue hour • dawn dew on an emperor butterfly
// @render time=2.68
#define DEBUG_MODE 0
#define SAMPLES 12
const float viewScale=19.;
const ivec2 dim=ivec2(112,96);
const vec2 key=vec2(-.6,.8);
float squareB(float x){return x*x;}
float bell(float x){return exp(-x*x);}
vec2 turn(vec2 v){return mat2(.85,-.527,.527,.85)*v;}

// Environment reflected in the meniscus. Skylight through leaves.
vec3 canopy(vec3 ray){
    vec2 q=ray.xy;
    float v=valueNoise(q*5.3+ray.z)+.44*valueNoise(q*15.)+.18*valueNoise(q*41.);
    float sky=smoothstep(.54,.76,v+.48*q.y-.16*q.x);
    vec3 l=mix(vec3(.002,.009,.012),vec3(.56,.88,1.3),sky)*smoothstep(-.58,.61,q.y);
    vec3 sun=normalize(vec3(key,.59));
    float d=length(ray-sun);
    return 2.6*l+vec3(1.,.87,.56)*(610.*bell(d*15.)+18.*bell(d*6.)+3.*bell(d*2.7))*smoothstep(.15,.55,v);
}
// Find nearest contact in units of its own footprint.
void dew(inout vec4 hit,vec2 p,vec2 site,float radius){
    vec2 q=(p-site)/radius;
    float d=length(q);
    if(d<hit.z)hit=vec4(q,d,radius);
}
vec3 scales(vec2 x,ivec2 originCell,float t,float px,float pressure){
    vec2 p=turn(x);
    float fold=p.x+.015*p.y*p.y+.19*p.y+3.;
    float ridge=sin(fold*.27)+.35*sin(.62*fold);
    float slope=cos(fold*.27)+.81*cos(.62*fold);
    p+=vec2(.055*p.y+.41*ridge,1.4*sin(.16*p.x)+.006*p.x*p.x);
    p.y*=.835;
    float gust=sin(t+.089*x.x+.067*x.y)*(1.-.72*pressure);
    vec3 light=vec3(.001,.0006,.002);
    ivec2 base=ivec2(floor(p+.5));
    // Visit adjacent storage slots, wrapping the stencil across texture seams.
    // Only the inverse lookup supplies a scale's world address.
    ivec2 centerSlot=foliageToroidalTexel(base,dim);
    for(int j=-1;j<=2;j++)for(int i=-1;i<=1;i++){
        ivec2 texel=(centerSlot+dim+ivec2(i,j))%dim;
        ivec2 id=foliageCellToWorld(texel,originCell,dim);
        vec2 c=vec2(id),r=hash22(c),s=hash22(c+632.);
        c+=vec2(.23*(2.*mod(c.y,2.)-1.),0.)+.31*(r-.5);
        vec2 q=p-c;
        q.y+=.21*(s.y-.5);
        q.x+=(.21*(r.x-.5)+.062*gust)*q.y;
        float u=q.x/(.62+.13*(s.x-.5)-.093*q.y);
        float teeth=cos((10.+floor(5.*s.y))*u+4.*r.y);
        float tip=-1.13+.40*u*u+.074*teeth+.15*(s.x-.5)+.09*gust;
        float d=max(max((abs(u)-1.)*.57,tip-q.y),q.y-.74);
        if(d>.27)continue;
        // Scale pigmentation is fixed at growth, even under flexure.
        vec2 spot=(c-vec2(-9.,3.6))*vec2(.94,1.03);
        float a=length(spot)+.84*(r.x-.5)+.43*sin(.7*c.y);
        float tilt=.38*u+.32*slope+.31*gust+.61*(r.y-.5)+.18*pressure;
        float blaze=bell(2.4*(tilt-.17));
        vec3 pigment=mix(vec3(.024,.008,.125),vec3(.009,.21,.56),smoothstep(-.61,.22,tilt));
        pigment=mix(pigment,vec3(.04,.72,.58),smoothstep(.02,.63,tilt+.18*ridge));
        pigment*=.13+1.26*blaze;
        float ink=0.;
        if(a<10.5 || abs(c.x+.008*c.y*c.y-14.)<1.1 || c.x>22.+2.3*sin(c.y*.29)){
            pigment=vec3(.017,.011,.018)*(.51+.57*blaze);ink=1.;
        }
        if(a<9.45 && a>6.35) pigment=mix(vec3(.44,.054,.002),vec3(1.2,.53,.045),smoothstep(6.4,9.6,a+.75*s.y));
        if((a<5.4&&a>3.95&&spot.y<-.4)|| (c.x>23.&&c.x<26.&&sin(.5*c.y)>.52))
            pigment=vec3(.018,.23,.55)*blaze;
        if(length(spot-vec2(-1.6,1.1))<1.66 || (a>9.1&&a<9.8&&spot.x<-.5&&s.y>.37))
            pigment=vec3(1.,.88,.63);
        float stria=(u*19.+s.y*7.+.25*sin(q.y*4.+r.y*8.));
        float ribs=cos(stria)*exp(-squareB(px*10.));
        float lip=bell((q.y-tip-.054)*18.);
        float sheen=bell(6.*(tilt+.21*q.y+.14*ribs-.26));
        float gloss=mix(.23,.089,ink)*sheen*(.25+.75*s.x);
        vec3 col=pigment*(.51+.76*r.x)*(.83+.53*ribs+.09*teeth)+vec3(.65,.88,1.)*gloss;
        col*=.43+.57*smoothstep(-.04,.4,-d);
        col+=lip*(.04+.35*blaze)*(.1+s.y)*mix(pigment,vec3(.3,.38,.42),.24);
        float edge=1.-smoothstep(-.65*px,.65*px,d);
        light*=.16+.84*smoothstep(-.03,.24,d);
        if(DEBUG_MODE==3)col=vec3(r,0.);
        light=mix(light,col,edge);
    }
    float beam=.18+1.06*bell((x.y-.28*x.x+2.*gust)*.065);
    return light*beam*(.68+.22*ridge-.14*slope);
}
vec3 macroView(vec2 p,ivec2 originCell,float t,float px){
    vec4 h=vec4(0.,0.,100.,1.);
    dew(h,p,vec2(8.,1.),5.45);
    dew(h,p,vec2(15.1,-4.3),1.86);
    dew(h,p,vec2(12.1,-6.3),.73);
    dew(h,p,vec2(17.,-6.9),.37);
    dew(h,p,vec2(2.,6.5),.92);
    dew(h,p,vec2(.3,6.9),.42);
    dew(h,p,vec2(-18.,-7.),1.38);
    dew(h,p,vec2(-19.9,-8.),.43);
    vec2 q=h.xy;
    float d=h.z;
    float z=sqrt(max(0.,1.-d*d));
    vec3 n=normalize(vec3(q,z+.04));
    vec3 view=normalize(vec3(.06*sin(t),.12+.05*cos(t),1.));
    vec3 ray=refract(-view,n,.752);
    vec2 bend=ray.xy*(.45+z)/max(.25,-ray.z);
    vec3 col=scales(p+h.w*bend*step(d,1.),originCell,t,px,1.-smoothstep(.72,1.21,d));
    if(d<1.){
        float f=.021+.979*pow(1.-clamp(dot(n,view),0.,1.),5.);
        float caustic=bell((d-.79)*8.)*bell(length(q+.81*key)*2.6);
        col=col*(.055+.51*z+3.*caustic)+vec3(.75,.47,.17)*caustic;
        col=mix(col,canopy(reflect(-view,n)),f);
        col+=vec3(.13,.23,.28)*bell((d-.98)*77.)*max(0.,dot(q,key));
    }else{
        col*=1.-.92*(1.-smoothstep(.74,1.17,length(q+.34*key)))*(1.-smoothstep(1.21,1.43,d));
        col*=.24+.76*smoothstep(.99,1.09,d);
    }
    return col;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float t=6.2831853*fract(iTime/3.);
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec2 camera=vec2(1.42*sin(t),.74*cos(t));
    vec2 p=uv*viewScale+camera;
    float px=2.*viewScale/iResolution.y;
    float blur=.59*px+.36*smoothstep(.48,1.43,abs(uv.y+.23*uv.x));
    vec3 col=vec3(0.);
    for(int i=0;i<SAMPLES;i++){
        float k=float(i);
        vec2 lens=vec2(cos(k*2.4),sin(k*2.4))*sqrt((k+.5)/float(SAMPLES));
        col+=macroView(p+lens*blur,ivec2(floor(camera))-dim/2,t,px);
    }
    col*=3.5*exp(-.36*dot(uv,uv))/float(SAMPLES);
    fragColor=vec4(linearToSrgb(tonemapAgX(col*1.19))+ditherTPDF(fragCoord,0),1.);
}
