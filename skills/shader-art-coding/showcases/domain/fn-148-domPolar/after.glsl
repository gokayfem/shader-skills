// Papaver — first light after rain
// @render time=1.2
#define DEBUG_MODE 0
const float RAYS=13.;
const float WIND=.054;
const vec2 SUN=vec2(-.8,.6);
float bell(float d){return exp(-d*d);}
float cover(float x,float px){return 1.-smoothstep(-px,px,x);}
vec3 meadow(vec2 p){
    vec2 uv=rot2(-.42)*p+.24*vec2(valueNoise(p*2.),valueNoise(p*1.3));
    float m=.6*valueNoise(uv*vec2(4.,.95))+.4*valueNoise(uv*vec2(6.,3.5));
    float sun=bell(length(p-vec2(-1.43,.97))*.77);
    vec3 col=mix(vec3(.001,.005,.008),vec3(.051,.124,.067),m*m);
    col+=sun*vec3(.44,.45,.15)*m;
    for(int i=0;i<55;i++){
        vec3 h=hash32(vec2(float(i),12.));
        vec2 v=p-(h.xy-.5)*vec2(4.,2.6);
        float d=length(v);
        col+=vec3(.67,.59,.26)*cover(d-.157*h.z,.025+.04*h.x)*h.z*h.z*(sun+.036)*.57;
    }
    // A defocused second bloom, beyond the plane of focus.
    vec2 farP=rot2(-.32)*(p-vec2(1.355,.28));
    float stalk=p.x-1.355+.26*(p.y-.28);
    col+=vec3(.042,.065,.009)*bell(stalk/.083)*cover(p.y-.22,.12);
    float silhouette=length(farP*vec2(1.,1.78))+.14*(valueNoise(farP*6.)-.5);
    col=mix(col,vec3(.29,.019,.008)*(.81+farP.y),.8*cover(silhouette-.272,.137));
    return col;
}
// Dome in tangent coordinates. Warm focus opposite the sky reflection.
vec3 dew(vec3 c,vec2 p,float px,float angle){
    vec3 seed=hash32(floor(p));
    float size=.046+.21*pow(seed.z,5.);
    vec2 v=(fract(p)-.5+(seed.xy-.5)*.41)/size;
    v=rot2(-angle)*v;
    float d=length(v);
    float aa=px/size;
    vec3 dry=c;
    c*=1.-.52*bell(length(v+.43*SUN)/.82);
    float z=sqrt(max(0.,1.-d*d));
    vec3 l=c*(.43+.53*z+3.4*bell(length(v+.55*SUN)/.37));
    l+=vec3(.55,.68,.89)*(.46*pow(1.-z,2.)+.24*bell(length(v-.59*SUN)/.49));
    l+=7.*bell(length(v-.54*SUN)/(.13+aa*.36))/(1.+aa*5.);
    return mix(dry,mix(c,l,cover(d-1.,aa)),smoothstep(.37,.74,seed.x)*cover(d-1.27,.28));
}
vec3 flower(vec2 p,float t,float px,vec3 bg){
    // Composite six crinkled membranes from back to front. The noise's
    // two partial derivatives tilt the surface along and across each vein.
    float r=length(p);
    vec3 col=vec3(0.);
    float alpha=0.;
    for(int i=0;i<6;i++){
        float k=float(i);
        float angle=k*2.39996+.36+WIND*sin(t+k)*r;
        vec2 q=rot2(angle)*p;
        float a=atan(q.y,max(.00001,q.x));
        if(q.x<0. || abs(a)>1.49)continue;
        float u=a+.036*sin(8.*r+3.*a+k)+.065*(valueNoise(q*4.)-.5);
        vec2 st=vec2(u+4.*k,r);
        vec3 big=valueNoiseD(st*vec2(6.,2.6));
        vec3 mid=valueNoiseD(st*vec2(23.,4.7));
        vec3 fine=valueNoiseD(st*vec2(66.,11.));
        float folds=big.x+.34*mid.x+.13*fine.x-.73;
        float size=1.04-.038*k+.036*sin(t+k);
        float edge=size*(1.03-.485*a*a+.148*folds+.048*sin(5.*a+k))+.018*(valueNoise(q*62.)-.5);
        float d=r-edge;
        col*=1.-.86*cover(d-.055,.078);
        if(d>px)continue;
        vec2 axis=p/max(r,.001);
        float crossSlope=.68*big.y+.38*mid.y+.18*fine.y;
        float pitch=.59*sin(r*6.+k)+.5*big.z+.8*bell(d/.052)+.17*sin(t+k);
        vec3 N=normalize(vec3(-axis*pitch-vec2(-axis.y,axis.x)*crossSlope,1.));
        float sun=dot(N,vec3(SUN,.0));
        float through=smoothstep(-.92,.78,dot(p,SUN)+.35*folds);
        float grain=valueNoise(st*vec2(166.,29.));
        float cells=valueNoise(q*183.);
        float vein=bell((grain-.23)*7.);
        float pigment=(.69+.29*cells+.22*grain-.19*vein);
        float base=smoothstep(.21,.45,r+.095*folds+.023*grain);
        vec3 red=mix(vec3(.012,.003,.009),vec3(1.,.012,.009),base);
        float light=(.19+max(.0,sun+.16)*.85+through*(.42+.77*big.x))*(.64+.69*big.x);
        vec3 c=red*light*pigment;
        c+=vec3(1.,.115,.007)*through*through*max(.0,light-.35)*.76*pigment;
        c+=vec3(.19,.13,.15)*pow(max(.0,dot(N,normalize(vec3(SUN,.72)))),12.)*cells;
        c+=vec3(.78,.24,.09)*bell(d/.005)*(.19+.62*through);
        c=mix(c,dew(c,q*5.+k,px*5.,angle),cover(d+.063,.058));
        float opacity=cover(d,px);
        col=mix(col,c,opacity);
        alpha+=opacity*(1.-alpha);
    }
    col=mix(bg,col,alpha);
    col*=.09+.91*smoothstep(.19,.49,length(p+.055*SUN));
    // Two candidates per row so a wind-bent filament may cross the seam.
    for(int j=0;j<4;j++){
        float k=float(j);
        float count=39.-4.*k;
        vec2 pos=rot2(.21*k)*p;
        vec2 ids=domPolarPair(pos,count);
        vec2 folded=domPolar(pos,count);
        for(int h=0;h<2;h++){
            float id=ids[h];
            vec3 seed=hash32(vec2(id,k+8.));
            vec2 q=h==0?folded:domPolarSector(pos,id,count);
            float tip=.393-.049*k+.062*(seed.x-.5)+.012*sin(2.*t+k+seed.z);
            float bend=.022*(seed.y-.5)+.008*sin(t+k+seed.x);
            q.y-=bend*smoothstep(.13,tip,q.x);
            float stem=length(q-vec2(clamp(q.x,.12,tip),0.));
            vec2 v=rot2((seed.z-.5)*1.24)*(q-vec2(tip,0.));
            vec2 b=v/vec2(.023+.009*seed.y,.009+.005*seed.x);
            float anther=length(b);
            col*=1.-.72*cover(anther-1.25,.8);
            col=mix(col,vec3(.095,.043,.067)*(.39+bell((q.y-.002)/.002)),cover(stem-.004,px));
            float gran=valueNoise(v*143.+id);
            float glint=bell((abs(b.y)-.48)*3.);
            vec3 pollen=vec3(.018,.009,.026)+vec3(.19,.14,.24)*glint*gran*(.28+seed.y);
            pollen+=vec3(.33,.21,.095)*smoothstep(.72,.94,gran);
            col=mix(col,pollen,cover(anther-1.,px*79.));
        }
    }
    col*=1.-.89*cover(length(p+.032*SUN)-.185,.039);
    vec2 crown=p+vec2(.013,-.018);
    crown*=1.+.05*(valueNoise(crown*22.)-.5);
    r=length(crown);
    // One symmetric channel and its two pollen rails form the entire disk.
    vec2 q=domPolar(crown,RAYS);
    float rib=length(q-vec2(clamp(q.x,.009,.158),0.));
    float rad=.169+.015*cos(q.y*71.);
    float shade=.58+dot(crown,SUN)*2.89-.23*smoothstep(.127,.19,r);
    float flute=bell((abs(q.y)-.018)/.012);
    shade=.139+max(0.,shade)*(1.-.48*flute);
    float pollen=valueNoise(crown*178.);
    vec3 cap=vec3(.26,.32,.068)*shade*(.59+.42*pollen)*(.34+.66*bell(q.y/.026));
    col=mix(col,cap,cover(r-rad,px));
    vec3 ridge=vec3(.95,.69,.22)*(.52+.78*pollen)*(.41+.84*shade);
    ridge*=.29+.61*bell((abs(q.y)-.006)/.004);
    col=mix(col,ridge,cover(rib-.011-.005*pollen,px));
    col*=1.-.63*bell(r/.021);
    if(DEBUG_MODE==5)return vec3(cover(rib-.014,px));
    return col;
}
vec3 exposure(vec2 uv,float t,float px){
    vec2 sway=vec2(.19+.062*sin(t),.014*cos(t));
    vec2 p=rot2(.23+.032*sin(t))*(uv+sway);
    p*=vec2(.865,1.25+.031*cos(t));
    vec3 field=meadow(uv+.009*sin(t));
    // The stem pivots less at its base than at the calyx.
    float stem=uv.x+.19+.062*sin(t)*(1.+.55*uv.y)+.52*uv.y-.19*uv.y*uv.y;
    float hair=valueNoise(vec2(uv.y*94.,stem*28.));
    vec3 green=vec3(.091,.124,.013)*(.19+bell((stem+.026)/.022))*(.64+.4*hair);
    green+=vec3(.21,.19,.05)*bell((stem+.048)/.011)*hair;
    field=mix(field,green*smoothstep(.36,.96,-uv.y),cover(abs(stem)-.043-.015*hair,.012)*cover(uv.y,.05));
    vec3 c=flower(p,t,px,field);
    return tonemapAgXPunchy(c*(1.04-.095*dot(uv,uv)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float t=TAU*fract(iTime/3.);
    vec3 c=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 offset=rot2(float(i)*1.57079633)*vec2(.75,.25);
        c+=.25*exposure(uv+offset/iResolution.y,t,1.28/iResolution.y);
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.);
}
