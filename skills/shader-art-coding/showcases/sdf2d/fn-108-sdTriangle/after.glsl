// Lantern tide — gold leaf on vermilion washi
// @render time=0.25
const float SWAY=.056;
const float FOIL=.72;
const float SUN=-1.13;
float phase,px;
float det2(vec2 a,vec2 b){return a.x*b.y-a.y*b.x;}
float band(float x,float w){return 1.-smoothstep(w*.45,w,abs(x));}

// Offset rows of nested waves printed in the sheet's own coordinates.
float gilt(vec2 uv){
    vec2 q=uv*4.5;
    float k=floor(q.y*2.);
    float y=fract(q.y*2.)*.5;
    float x=fract(q.x+.5*k)-.5;
    float r=length(vec2(x,y));
    if(r>.5)r=length(vec2(.5-abs(x),y-.5));
    return max(band(r-.49,.024),max(band(r-.39,.021),band(r-.29,.019)));
}
bool mirrored;
float coverage;
// rest = length AB and coordinates of C in the rest-frame AB basis.
// Paint premultiplied layers, so folds can shade paper without shading sky.
void fold(inout vec3 col,vec2 p,vec2 a,vec2 b,vec2 c,float light,float seed,float shade,vec3 rest){
    float d=sdTriangle(p,a,b,c);
    float aa=mirrored?.013:px;
    if(d>aa)return;
    vec2 e=b-a,f=c-a;
    float u=det2(p-a,f)/det2(e,f),v=det2(e,p-a)/det2(e,f);

    float oc=1.-shade*exp(-max(0.,u)*5.);
    float lum=light*oc*(.22+1.36*u+.23*v);
    vec3 paper=vec3(.71,.013,.006)*lum+vec3(.008,.004,.006);
    if(!mirrored){
        vec2 uv=vec2(u*rest.x+v*rest.y,v*rest.z)+seed;
        float cloud=valueNoise(uv*12.);
        float pulp=valueNoise(uv*vec2(86.,295.)+cloud*2.);
        float grain=valueNoise(uv*248.);
        float streak=valueNoise(uv*vec2(33.,180.)+cloud);
        float leaf=gilt(uv+.001*grain)*FOIL*smoothstep(.08,.41,cloud);
        if(seed==9. || seed==4. || seed==11. || seed==3.) leaf=0.;
        float glint=pow(max(0.,cos(uv.x*4.+seed+.25*sin(phase))),8.);
        float fleck=smoothstep(.78,.96,pulp)*smoothstep(.4,.74,cloud);
        paper*=.55+.25*cloud+.43*grain+.25*pulp;
        paper+=vec3(1.,.27,.055)*lum*(.16*streak+.48*smoothstep(.66,.95,u));
        vec3 gold=vec3(1.,.54,.14)*(.23+glint*3.+.64*lum)*(.32+1.4*grain);
        paper=mix(paper,gold,max(fleck,leaf*(.32+.64*pulp)));
        float bevel=exp(-abs(d)*224.);
        paper*=1.-.38*exp(-abs(d+.009)*110.);
        paper+=vec3(1.,.62,.27)*bevel*(.16+lum)*(.4+grain);
        paper+=vec3(1.,.42,.12)*exp(-v* v*1800.)*(.16+u)*light;
    }
    float alpha=1.-smoothstep(-aa,aa,d);
    coverage=mix(coverage,1.,alpha);
    col=mix(col,paper,alpha);
}
vec3 bird(vec2 p){
    vec3 col=vec3(0.);
    coverage=0.;
    vec2 base=vec2(.01,-.58),l=vec2(-.48,-.16),r=vec2(.47,-.17);
    vec2 back=vec2(-.53+.036*sin(phase-.4),.69+.028*cos(phase));
    vec2 tip=vec2(.63+SWAY*sin(phase),.83+.037*cos(phase));
    vec2 head=vec2(-.97,.54),jaw=vec2(-.96,.39),chin=vec2(-.83,.45);
    vec2 tail=vec2(1.33,.43),ridge=vec2(.045,.08);
    vec2 beak=vec2(-1.35,.21), rootB=vec2(-.19,-.19);
    vec2 keel=vec2(-.045,-.23);
    fold(col,p,l,back,ridge,.43,12.,.88,vec3(0.8515,0.2088,0.5382));
    fold(col,p,ridge,back,rootB,.097,11.,.8,vec3(0.8383,-0.0353,0.3562));
    fold(col,p,l,head,chin,1.42,6.,.64,vec3(0.8545,0.7004,0.0631));
    fold(col,p,l,chin,base,.24,4.,.85,vec3(0.7033,-0.6082,0.2160));
    fold(col,p,jaw,beak,head,.49,3.,.48,vec3(0.4295,-0.0538,0.1404));
    fold(col,p,jaw,head,chin,1.7,8.,.28,vec3(0.1503,0.0512,0.1337));
    fold(col,p,r,tail,ridge,.72,5.,.85,vec3(1.0486,-0.2055,0.4482));
    fold(col,p,r,tail,base,.18,7.,.94,vec3(1.0486,-0.6119,0.0730));
    fold(col,p,base,l,ridge,.52,2.,.7,vec3(0.6454,0.4029,0.5239));
    fold(col,p,base,r,ridge,.18,1.,.6,vec3(0.6162,0.4653,0.4694));
    fold(col,p,base,l,r,.13,9.,.42,vec3(0.6454,-0.0824,0.6107));
    // The two wings shade the hull and the inboard tail.
    float shadowD=min(sdTriangle(p-vec2(.07,-.038),keel,tip,r),sdTriangle(p-vec2(.07,-.038),l,tip,keel));
    float contact=min(sdTriangle(p,keel,tip,r),sdTriangle(p,l,tip,keel));
    col*= (.18+.82*smoothstep(-.038,.05,shadowD))*(1.-.77*exp(-max(0.,contact)*72.));
    fold(col,p,keel,tip,r,.32,3.,.68,vec3(1.2567,0.3272,0.4022));
    col*=1.-.65*exp(-max(0.,sdTriangle(p,l,tip,keel))*54.);
    fold(col,p,l,tip,keel,1.14,1.,.64,vec3(1.4873,0.2780,0.3418));
    return col;
}
vec3 pond(vec2 p,vec2 local,float water,float angle){
    float z=1./(1.65-p.y);
    vec2 q=vec2(p.x,2.6)*z;
    vec2 drift=vec2(cos(phase),sin(phase));
    float rad=length(vec2(local.x,water*4.));
    float ring=rad*32.-phase*2.;
    float ripple=sin(ring+1.6*sin(rad*6.))*exp(-rad*1.8);
    vec2 n=valueNoiseD(q*vec2(6.,11.)+drift*.4).yz*.52+
           valueNoiseD(q*vec2(15.,32.)-drift*.6).yz*.26+
           valueNoiseD(q*vec2(37.,80.)+drift).yz*.105;
    n.y+=ripple*1.18;
    n.x+=.32*ripple*local.x;
    float fog=smoothstep(-.19,.82,p.y);
    n*=1.-.94*fog;
    vec2 env=p+n*vec2(.22,.46)*(1.-.88*fog);
    float sun=env.x-SUN;
    float gold=exp(-abs(sun)*4.6);
    vec3 col=mix(vec3(.004,.023,.036),vec3(.011,.049,.083),fog)*(.73+.42*n.y);
    col+=vec3(1.,.45,.12)*gold*(.13+fog*.84)*exp(2.6*n.y);
    col+=vec3(.046,.16,.23)*pow(max(0.,n.y),4.);
    for(int i=0;i<36;i++){
        vec2 id=hash22(vec2(float(i),8.));
        vec2 center=vec2(3.9*id.x-1.95,.24+.94*id.y);
        float size=.043+.165*hash12(id*57.);
        float d=length(p-center)/size;
        col+=mix(vec3(.028,.124,.21),vec3(2.4,.76,.16),step(id.x,.49))*
             (1.-smoothstep(.64,1.21,d))*id.y*id.y;
    }
    col*=1.-.91*exp(-length(vec2(local.x-.12,water*4.))*1.9);
    if(water<0.){
        float distort=smoothstep(0.,.5,-water);
        vec2 refl=local-vec2(0.,2.*water)+n*vec2(.22,.49)*distort;
        mirrored=true;
        refl=mat2(cos(angle),sin(angle),-sin(angle),cos(angle))*refl;
        vec3 reflection=bird(refl);
        float mask=coverage;
        col+=(reflection*max(.04,.24+.16*n.y)-.76*mask*col)*(.93-.39*distort);

    }
    col*=1.-.92*exp(-abs(water)*28.)*band(local.x,.48);
    col+=vec3(1.,.54,.2)*band(water+.005,.006)*band(local.x,.34)*(.12+.104*cos(local.x*84.));
    float wake=length(vec2(local.x,water*4.2))+.018*n.x;
    col+=vec3(.058,.12,.15)*band(wake-.41-.034*ripple,.045)*max(0.,.09+n.y)*smoothstep(-.1,.51,n.x+.28*cos(21.*local.x))*band(water,.15);
    return col;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.);
    px=.93/iResolution.y;
    vec2 p=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec2 local=p-vec2(.064*sin(phase),-.045+.018*cos(phase*2.));
    float angle=.043*sin(phase+.6);
    float water=local.y+.36+.008*sin(local.x*26.+phase);
    vec3 col=pond(p,local,water,angle);
    local=mat2(cos(angle),sin(angle),-sin(angle),cos(angle))*local;
    mirrored=false;
    if(water> -px){
        vec3 sum=vec3(0.);
        for(int j=0;j<4;j++){
            vec2 offset=vec2(float(j%2),float(j/2))-.5;
            vec3 sheet=bird(local+offset/iResolution.y);
            sheet*=1.-.79*exp(-max(0.,water)*26.);
            sum+=sheet+col*(1.-coverage);
        }
        col=mix(col,.25*sum,smoothstep(-px,px,water));
    }
    col*=1.1-.19*dot(p*vec2(.76,1.),p*vec2(.76,1.));
    fragColor=vec4(linearToSrgb(tonemapAgX(max(col,vec3(0.))*1.27))+ditherTPDF(fragCoord,0),1.);
}
