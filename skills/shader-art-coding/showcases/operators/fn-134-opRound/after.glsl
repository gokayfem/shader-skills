// Last embers • two clouds of sugar over a campfire
// @render time=0.85
#define DEBUG_MODE 0
#define AA 2
const float PUFF=.25;
const float ROLL=.38;
const float TAU3=6.28318530718;
float phase;
mat2 twist(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}
vec3 localPoint(vec3 p){
    p.y-=.07+.034*sin(phase+.5);
    p.xy=twist(-.195-.018*sin(phase))*p.xy;
    p.xz=twist(.48)*p.xz;
    p.yz=twist(ROLL*sin(phase-.4))*p.yz;
    return p;
}
vec3 sweet(vec3 p){
    float s=(p.x<0.?-1.:1.);
    p.x-=s*.91;
    p.xy=twist(s*.048)*p.xy;
    p.xz=twist(-s*.039)*p.xz;
    return p;
}
float radius(float s){return .088+PUFF*(.5-.5*cos(phase-.26*s));}
// Compensate fully along the stick, partially around it.
vec2 map(vec3 w){
    vec3 p=localPoint(w),q=sweet(p);
    float s=(p.x<0.?-1.:1.),r=radius(s);
    float shaft=length(p.yz);
    float stick=max(shaft-.057,max(-p.x-2.24,.21*(-p.x-2.24)+.98*shaft));
    float barrel=.726+.39*r-.027*s;
    float dents=.042*(valueNoise(q*3.4+s)-.5)+.012*(valueNoise(q*10.)-.5);
    float d=opRound(sdCylinder(q.yxz,.76-r,barrel-r),r)+dents;
    d+=.104*exp(-43.*shaft*shaft)-.019*exp(-230.*pow(abs(shaft-.2),2.));
    return d<stick?vec2(d,1.):vec2(stick,2.);
}
vec3 fire(vec2 uv){
    vec2 st=uv*vec2(3.3,5.);
    float v=valueNoise(st*.56)+.38*valueNoise(st*1.7);
    float bed=smoothstep(.24,1.22,-uv.y+.35*(v-.52));
    vec3 c=vec3(.002,.006,.014)*(.5+v*1.8)+vec3(.136,.019,.002)*exp(-2.7*(uv.y+1.));
    // Out-of-focus pockets of flame between irregular banks of charcoal.
    for(int j=0;j<76;j++){
        vec3 h=hash33(vec3(float(j),6,13));
        vec2 d=uv-vec2(4.2*h.x-2.1,.69*h.y-1.24);
        d.y+=.035*sin(3.*phase+21.*h.z);
        d=twist(h.y*1.5-.75)*d;
        float z=length(d*vec2(.71,1.25))/(.04+.128*h.z);
        float ember=1.-smoothstep(.56,1.48,z);
        float sparkle=.59+.41*sin(phase*3.+st.x+17.*h.z);
        c+=bed*vec3(1.62,.124,.009)*sparkle*(ember+.09/(.18+z*z));
    }
    for(int i=0;i<72;i++){
        vec3 h=hash33(vec3(float(i),33,6));
        float age=fract(h.y+phase/TAU3);
        vec2 delta=uv-vec2(4.*h.x-2.+.09*sin(phase*2.+h.x*36.),1.98*age-1.25);
        float size=.004+.043*h.z*h.z;
        float l=length(delta*vec2(1.,.68))/size;
        c+=vec3(1.,.235,.026)*pow(1.-age,3.)*(.32/(.12+l*l)+
           (1.-smoothstep(.53,1.35,l))*3.)*smoothstep(0.,.14,age);
    }
    return c;
}
// Keep baked detail attached while the foam expands.
vec3 crumb(vec3 w){
    vec3 p=localPoint(w),q=sweet(p);
    float s=p.x<0.?-1.:1.;
    q.yz/=.726+.39*radius(s)-.027*s;
    return q+4.*s;
}
// Pocked sugar blisters, with each cavity contained in its cell.
float blister(vec3 a){
    vec3 k=floor(a);
    vec3 h=hash33(k);
    float l=length(fract(a)-.5+.38*(h-.5));
    return (1.-smoothstep(.04,.31,l))*smoothstep(.24,.86,h.x);
}
float crust(vec3 a){
    float low=valueNoise(a*6.3);
    float bubbles=valueNoise(a*22.+low);
    float pores=valueNoise(a*65.);
    return .012*low+.008*smoothstep(.28,.83,bubbles)+.003*pores+
           .0016*valueNoise(a*137.)-.006*blister(a*16.)-.0023*blister(a*36.);
}
// A cone footprint avoids assuming exact distances on the dented skin.
float visibility(vec3 p,vec3 l,float t,float end,float k){
    float vis=1.;
    for(int i=0;i<32;i++){
        float d=map(p+t*l).x;
        vis=min(vis,k*d/t);
        t+=clamp(.72*d,.005,.31);
        if(vis<.002||t>end)break;
    }
    return smoothstep(.0,1.,vis);
}
vec3 shade(vec3 w,vec3 view,float id){
    vec3 p=localPoint(w),q=sweet(p),a=crumb(w);
    vec3 n=calcNormal(w,.002);
    float ao=1.;
    for(int i=1;i<=5;i++){
        float h=.024*float(i*i);
        ao-=.19*clamp(1.-map(w+n*h).x/h,0.,1.);
    }
    vec3 key=normalize(vec3(-.97,1.,-.84));
    vec3 flame=normalize(vec3(-.36+.42*sin(phase),-1.,.38));
    float sky=visibility(w+n*.006,key,.01,2.,3.);
    float glow=visibility(w+n*.006,flame,.01,2.,2.);
    float fleck=valueNoise(a*117.);
    float brown=.21-.72*(a.y-4.*(p.x<0.?-1.:1.))+.1*q.z+
        .49*(valueNoise(a*3.)-.5)+.37*(valueNoise(a*9.)-.5)+
        .29*(valueNoise(a*28.)-.5)+.18*(valueNoise(a*68.)-.5)+.13*(fleck-.5);
    float toasted=smoothstep(.17,.73,brown);
    float ash=smoothstep(.76,1.18,brown);
    vec3 sugar=mix(vec3(.99,.86,.69),vec3(.75,.265,.041),toasted);
    sugar=mix(sugar,vec3(.117,.024,.005),smoothstep(.54,.92,brown));
    sugar=mix(sugar,vec3(.026,.012,.007),ash);
    sugar*=(.82+.36*fleck)*(1.-.41*blister(a*16.)-.26*blister(a*36.));
    float varnish=.055+.88*toasted-.65*ash;
    vec3 b=n;
    if(id<1.5){
        vec2 e=vec2(.004,0.);
        vec3 grad=(vec3(crust(crumb(w+e.xyy)),crust(crumb(w+e.yxy)),crust(crumb(w+e.yyx)))-crust(a))/e.x;
        b=normalize(n-(grad-n*dot(n,grad))*(.29+.65*toasted));
        sugar*=.27+.73*smoothstep(.058,.165,length(p.yz));
    }else{
        float fibre=valueNoise(p*vec3(4,154,154));
        sugar=mix(vec3(.09,.024,.006),vec3(.66,.34,.119),fibre);
        sugar*=.29+.71*smoothstep(-2.2,-1.8,p.x);
        varnish=.1;
    }
    float f=1.25+.31*sin(phase*3.)+.25*sin(phase*7.);
    float rim=pow(clamp(1.-dot(n,view),0.,1.),3.);
    vec3 cold=vec3(.35,.53,.91);
    vec3 hot=vec3(1.,.291,.048)*f;
    vec3 light=cold*(.08+.33*max(0.,b.y))+.096;
    light+=sky*vec3(3.18,2.96,2.64)*max(0.,dot(b,key)+.18);
    light+=hot*(.14+glow*2.1*max(0.,dot(b,flame)+.12));
    vec3 c=light*sugar*ao;
    c+=ao*rim*(cold*.48*max(0.,n.y)+hot*max(0.,-n.y)*.46);
    c+=varnish*ao*(sky*vec3(2.)*pow(max(0.,dot(b,normalize(key+view))),42.)+
        glow*hot*1.54*pow(max(0.,dot(b,normalize(flame+view))),57.));
    // Reflections in caramelized sugar from the far side of the pit.
    vec3 back=normalize(vec3(.84,-.56,-.35));
    float gleam=pow(max(0.,dot(b,normalize(view+back))),74.);
    if(dot(n,back)>0.){
        float reflected=visibility(w+n*.006,back,.01,2.,2.);
        c+=reflected*varnish*ao*vec3(2.35,1.16,.43)*gleam*dot(n,back);
    }
    c+=vec3(.48,.62,.95)*rim*max(0.,n.x+.45*n.y)*ao;
    if(DEBUG_MODE==6)return vec3(sky,glow,rim);
    if(DEBUG_MODE==2)return .5+.5*b;
    if(DEBUG_MODE==3)return vec3(id*.4);
    if(DEBUG_MODE==5)return vec3(toasted,ash,ao);
    return c;
}
vec3 sampleScene(vec2 uv){
    vec3 ro=vec3(0,0,7),rd=normalize(vec3(uv,-4.24));
    float t=4.;
    for(int i=0;i<145;i++){
        vec3 w=ro+t*rd;
        vec2 hit=map(w);
        if(hit.x<.00068)return shade(w,-rd,hit.y);
        t+=hit.x*.69;
        if(t>11.)break;
    }
    return fire(uv);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=TAU3*fract(iTime/3.);

    vec3 col=vec3(0.);
    for(int x=0;x<AA;x++)for(int y=0;y<AA;y++){
        vec2 uv=(2.*(fragCoord+(vec2(x,y)+.5)/float(AA)-.5)-iResolution.xy)/iResolution.y;
        vec3 c=sampleScene(uv);
        col+=tonemapAgX(c*.96/(1.+.16*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(col/float(AA*AA))+ditherTPDF(fragCoord,0),1);
}
