// Monsoon | macro study of a peacock train
// @render time=1.2
#define AA 3
const float lens=4.4;
float phase;
mat2 turn(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}
float bell(float x){return exp(-x*x);}
vec3 garden(vec3 d){
    vec2 q=d.xy-vec2(0.,.38)+vec2(.018*sin(phase),0.);
    float haze=valueNoise(q*4.)+.3*valueNoise(q*12.);
    vec3 col=mix(vec3(.002,.009,.017),vec3(.012,.029,.038),haze*haze);
    for(int i=0;i<26;i++){
        vec2 v=hash22(vec2(float(i),5.));
        float r=.012+.045*v.y;
        float dist=length(q-(v-.5)*vec2(1.,.63));
        col+=vec3(.23,.19,.09)*pow(v.x,2.)*(1.-smoothstep(.5*r,1.35*r,dist));
    }
    return col;
}
vec3 plumage(vec2 p,vec3 view,float shade){
    // Distance contours around a moving focus bend each barb around the eye.
    vec2 q=turn(-.39)*p;
    float x=q.x,y=q.y-.073*x*x-.019*sin(5.*x);
    float side=smoothstep(-.14,.14,y)*2.-1., s=sqrt(y*y+.002);
    float sweep=.029*sin(phase+x*3.)*smoothstep(.32,.9,s);
    vec2 e=vec2(x-.11,y+sweep);
    float rho=length(e*vec2(.85,1.));
    float w=fbm(q*5.,4);
    float R=rho+.019*w+.025*y+.02*sin(x*7.)*s;
    float flow=length(vec2((x+.46)*.69,sqrt(s*s+.002)+.038+sweep*side))-.36*x;
    flow+=.006*w+.019*sin(6.*x+side)*s+.009*sin(10.*s);
    float b=flow*77.+.06*side;
    float id=floor(b), f=fract(b)-.5;
    vec2 h=hash22(vec2(id,step(0.,y)*(1.-step(-.45,x))));
    float outer=smoothstep(.57,.91,R);
    float margin=.84-.17*min(x,0.)+.19*(h.x-.5)+.068*sin(id*1.79);
    float edge=length(vec2(max(0.,x-.05)*.76,y+sweep));
    float coverage=1.-smoothstep(margin-.026,margin,edge);
    float lod=smoothstep(.28,1.05,148./iResolution.y);
    float gap=smoothstep(.28,.5,abs(f))*(.36+.62*outer);
    coverage*=1.-mix(gap,.11+.15*outer,lod)*smoothstep(.12,.43,R);
    float a=dot(view,vec3(.9,.32,.0))+.09*sin(flow*29.)+.07*h.x;
    float ir=.5+.5*sin(11.*a+3.*x+2.*w);
    float r=R+.017*(h.y-.5);
    vec3 dye=mix(vec3(.083,.16,.012),vec3(.007,.24,.135),ir);
    dye=mix(dye,mix(vec3(.36,.096,.018),vec3(.64,.36,.048),ir),1.-smoothstep(.64,.72,r));
    dye=mix(dye,vec3(.024,.038,.016),1.-smoothstep(.595,.628,r));
    dye=mix(dye,mix(vec3(.004,.29,.12),vec3(.006,.51,.56),ir),1.-smoothstep(.55,.59,r));
    dye=mix(dye,mix(vec3(.013,.029,.33),vec3(.003,.18,.56),ir),1.-smoothstep(.37,.44,r));
    float heart=length(e-vec2(.063,0.))+.16*bell(y*13.)*smoothstep(.0,.23,-e.x)+.012*w;
    dye=mix(dye,vec3(.0008,.001,.009),1.-smoothstep(.252,.285,heart));
    // Oblique rows of barbules, each picking up a different strip of skylight.
    float glint=valueNoise(vec2(id*8.,x*69.+y*51.*side+f*1.6));
    float split=smoothstep(-.48,.28,x);
    float ribs=cos(18.85*f+1.1*glint);
    float filament=.32+.14*cos(6.28*f)+.43*h.y+.56*glint
                  +.16*ribs*split*(1.-lod);
    filament*=.66+.54*valueNoise(vec2(id*2.+f*3.,x*7.+side*y*11.));
    float shine=bell((a+.14*f+.21*sin(4.*x+3.*y)-.13)*7.);
    float key=.13+1.36*bell((x*.57+y+.15*sin(phase)-.03)*2.5);
    vec3 col=dye*filament*(.22+1.75*shine+.28*h.x)*key;
    col+=vec3(.18,.34,.32)*pow(glint,6.)*shine*key*.38*smoothstep(.18,.36,R);
    float shaft=1.-smoothstep(-.82,-.32,x);
    float v=y/(.008+.025*shaft);
    col=mix(col,vec3(.38,.18,.052)*(.15+bell((v-.25)*2.7)+.24*w+.13*valueNoise(vec2(x*12.,v*8.))),shaft*(1.-smoothstep(.78,1.,abs(v))));
    coverage=max(coverage,shaft*(1.-smoothstep(.78,1.,abs(v))));
    return mix(garden(-view)*.5,col*shade,coverage);
}
vec3 shot(vec2 uv,float aspect){
    vec3 ro=vec3(.65*sin(phase),-1.7+.18*cos(phase),4.22);
    mat3 cam=cameraMatrix(ro,vec3(0.),.035*sin(phase+.7));
    vec3 ray=cam*vec3((2.*uv-1.)*vec2(aspect,1.),lens);
    vec3 rd=normalize(ray);
    float depth=-ro.z*lens/ray.z;
    vec3 base=temporalUnprojectZ(uv,depth,ro,cam,lens,aspect);
    // Intersect spherical caps relative to the reconstructed substrate.
    float shade=1., planeDepth=depth;
    vec4 hit=vec4(0.);
    vec3 light=normalize(vec3(-.6,.85,1.));
    for(int i=0;i<18;i++){
        vec2 h=hash22(vec2(float(i),12.));
        vec2 xy=(h-.5)*vec2(2.2,1.25);
        float rad=.012+.042*h.x*h.x;
        if(i==0){xy=vec2(-.32,-.22);rad=.227;}
        if(i==1){xy=vec2(.53,.39);rad=.093;}
        if(i==2){xy=vec2(-.83,.13);rad=.067;}
        if(i>2 && (length(xy-vec2(-.32,-.22))<.30 || length(xy-vec2(.53,.39))<.17 ||
            length(xy-vec2(-.83,.13))<.15 || abs((turn(-.39)*xy).y)>.61 || xy.x>.72))continue;
        vec3 c=vec3(xy,.19*rad);
        vec3 delta=base-c;
        float a=dot(delta,rd);
        float disc=rad*rad-dot(delta,delta)+a*a;
        float dz=(a+sqrt(max(0.,disc)))*dot(rd,cam[2]);
        if(disc>0. && dz>0. && planeDepth-dz<depth){
            depth=planeDepth-dz; hit=vec4(c,rad);
        }
        vec2 u=delta.xy/rad;
        shade*=1.-.92*bell(length(u+light.xy*.63)*.92);
        shade*=1.-.83*bell((length(u)-1.)*7.);
        shade+=1.85*bell(length(u+light.xy*.86)*3.);
    }
    if(hit.w==0.)return plumage(base.xy,-rd,shade);
    // Resolve the nearest depth before evaluating the water normal.
    vec3 p=temporalUnprojectZ(uv,depth,ro,cam,lens,aspect);
    vec3 n=normalize(p-hit.xyz);
    vec3 t=refract(rd,n,.751);
    vec3 ref=reflect(rd,n);
    vec3 through=plumage(p.xy-t.xy*p.z/t.z,-t,.83);
    float fres=.021+.979*pow(clamp(1.+dot(rd,n),0.,1.),5.);
    float rim=length(p.xy-hit.xy)/hit.w;
    through*=.19+1.29*(1.-smoothstep(.43,1.,rim));
    through+=vec3(.32,.73,.49)*bell((length((p.xy-hit.xy)/hit.w+light.xy*.65)-.19)*11.)*smoothstep(.38,.78,rim);
    vec3 sky=vec3(.34,.55,.74)*smoothstep(.0,.18,ref.y+.36)*1.7*smoothstep(-.3,.5,ref.z)
       +vec3(4.,6.,7.)*bell((ref.y-.62+.18*ref.x)*11.)*smoothstep(-.25,.25,ref.z)
       +garden(ref)*2.+vec3(420.,378.,305.)*bell(length(ref-light)*10.);
    return mix(through,sky,fres)+vec3(.52,.9,1.)*bell((rim-.97)*42.)*.018+vec3(1.,.9,.7)*bell(length(ref-light)*36.)*5.;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*mod(iTime,3.)/3.;
    vec3 sum=vec3(0.);
    for(int j=0;j<AA;j++)for(int i=0;i<AA;i++){
        vec2 uv=(fragCoord+(vec2(i,j)+.5)/float(AA)-.5)/iResolution.xy;
        sum+=tonemapAgX(shot(uv,iResolution.x/iResolution.y)*1.13);
    }
    fragColor=vec4(linearToSrgb(sum/float(AA*AA))+ditherTPDF(fragCoord,0),1.);
}
