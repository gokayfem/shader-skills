// Umbra | long lens, mountain pass
// @render time=0.4
const float lens=18.0;
const float radius=.32;
float field(vec2 p){
    float h=0.0,a=.5;
    for(int i=0;i<7;i++){
        h+=a*valueNoise(p);
        p=mat2(1.62,1.22,-1.22,1.62)*p+2.81;
        a*=.51;
    }
    return h;
}
// Bent magnetic streamers. Sampling the normal avoids a polar seam.
vec3 corona(vec3 sky,vec2 q,float px,float t){
    float r=length(q);
    vec2 n=q/max(r,.00001);
    float d=max(0.0,r-radius);
    vec2 axis=vec2(.8,.6);
    float approach=.5+.5*sin(t);
    float gap=.012*approach-.009;
    float edge=length(q+axis*(gap+.011))-radius-.011
               +.004*(valueNoise(80.0*n)-.5);
    vec2 flow=normalize(vec2(n.x-.16*d,n.y+.48*d*n.x+.18*d)+vec2(.00001));
    float tuft=field(flow*4.7+3.0);
    vec2 fil=flow*32.0+tuft*2.0+d*vec2(1,-2);
    float strands=field(fil);
    float light=exp(-d*(11.4-7.0*tuft));
    vec3 c=vec3(.56,.77,1)*light*(.11+3.1*tuft*tuft*strands*strands)
         +vec3(1.0,.89,.73)*1.6*exp(-d*38.0);
    float plasma=field(n*26.0+q*17.0);
    c+=vec3(10,.035,.055)*smoothstep(.50,.73,plasma)*exp(-112.0*d);
    c+=vec3(24,14,6)*(1.0-smoothstep(-px,px,r-radius));
    c=(c+sky)*smoothstep(-px,px,edge);
    vec2 b=q-radius*axis;
    float glint=.0016*pow(approach,5.0);
    float spike=exp(-abs(dot(b,vec2(.96,-.28)))*450.0)+exp(-abs(dot(b,vec2(.28,.96)))*450.0);
    return c+vec3(1,.68,.36)*glint*(1.0/(dot(b,b)+.00002)+2300.0*spike*exp(-15.0*length(b)));
}
// A frontal depth field. Fold the strata into buttresses descending from the crest.
float relief(vec2 p,float seed){
    p.x+=.19*p.y+.044*(valueNoise(p*6.0)-.5);
    vec2 f=p*vec2(4.5,2.4)+seed;
    float h=0.0,a=.16;
    for(int j=0;j<7;j++){
        float g=1.0-abs(2.0*valueNoise(f)-1.0);
        h+=a*g*g;
        f=mat2(1.88,.76,-.76,1.88)*f+3.7;
        a*=.404;
    }
    return h;
}
float crest(float x,float k){
    float summit=1.0-abs(x+.94);
    if(k==3.0)summit=1.0-abs(x-1.45);
    float h=-.59-.175*k+abs(x)*.24+.47*(field(vec2(3.7*x,13.7*k))-.5);
    if(k==2.0||k==3.0)h+=max(0.0,summit)*.74;
    if(k==4.0)h-=.09+.12*(field(vec2(19.*x,4.2))-.5);
    return h+.075*(field(vec2(34.0*x,k))-.5);
}
vec3 ranges(vec2 p,float px,float t,vec3 sky){
    float transmission=1.0;
    vec3 front=vec3(0);
    for(int i=4;i>=0;i--){
        float k=float(i);
        vec2 u=p+vec2(.004*k*k*sin(t),0);
        float h=crest(u.x,k);
        if(u.y>h+px)continue;
        float fall=h-u.y;
        vec2 w=u+vec2(k*9.,0);
        float z=relief(w,k);
        float e=.006;
        vec2 slope=(vec2(relief(w+vec2(e,0),k),relief(w+vec2(0,e),k))-z)/e;
        vec3 N=normalize(vec3(-slope.x,1.05-slope.y,1));
        // Snow collects on ledges and in sheltered gullies.
        float snow=smoothstep(.18,.87,N.y+.53*u.y+.32*field(w*22.0)-.65*z);
        vec3 L=normalize(vec3(.3-u.x,.42,-.27));
        // Sample toward the pass for soft local ridge shadows.
        float shadow=1.0;
        for(int j=1;j<=5;j++){
            float dist=.012*float(j*j);
            float blocker=relief(w+dist*L.xy,k)-z-dist*(L.y+L.z);
            shadow=min(shadow,1.0-smoothstep(.0,.33,blocker/dist));
        }
        float shade=max(dot(N,L),0.0)*shadow;
        float occlusion=clamp(.28+z*3.1,.2,1.);
        vec3 rock=mix(vec3(.006,.009,.016),vec3(.125,.19,.29),snow);
        vec3 lit=rock*(vec3(.42,.63,1)*.46*occlusion+vec3(5.8,2.16,.82)*shade*shade);
        float strata=field(vec2(45.*w.x,170.*w.y+28.*w.x+z*22.));
        lit*=mix(.54+strata,.97,snow);
        vec2 fogUV=w*vec2(3,22)+vec2(.08*cos(t),.015*sin(t));
        float mist=field(fogUV+1.9*field(fogUV*.8));
        float haze=exp(-1.32*k)*(.25+1.1*max(0.,-.17-u.y)+1.1*smoothstep(.42,.85,mist));
        lit+=mix(vec3(.88,.32,.11),vec3(.24,.32,.48),smoothstep(1.,3.,k))*haze+vec3(.004,.011,.025)*exp(-.36*k);
        float cover=smoothstep(-px,px,fall);
        front+=transmission*cover*lit;
        transmission*=1.0-cover;
        if(fall>=px)break;
    }
    return front+transmission*sky;
}
vec3 vista(vec2 p,float px,float t){
    vec2 q=p-vec2(.32,.26);
    vec3 col=vec3(.002,.013,.043)+vec3(1.3,.37,.075)*exp(-4.95*abs(p.y+.45));
    col=corona(col,q,px,t);
    vec2 air=p*vec2(1.7,12)+vec2(.04*cos(t),.035*sin(t));
    float cloud=field(air+1.8*field(air*.52));
    float veil=smoothstep(.47,.78,cloud)*(.018+.45*exp(-5.0*abs(p.y+.22)));
    col=mix(col,vec3(.17,.1,.095)+vec3(1,.48,.18)*exp(-6.0*abs(p.y+.28)),veil);
    return ranges(p,px,t,col);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float t=6.2831853*mod(iTime,3.0)/3.0;
    float aspect=iResolution.x/iResolution.y;
    vec3 sum=vec3(0);
    for(int j=0;j<4;j++){
        vec2 offset=vec2(.125,.375);
        if(j==1)offset=vec2(-.375,.125);
        if(j==2)offset=vec2(-.125,-.375);
        if(j==3)offset=vec2(.375,-.125);
        vec2 p=(2.0*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        float a=.006*sin(t);
        mat3 view=mat3(cos(a),0,-sin(a),0,1,0,sin(a),0,cos(a));
        vec3 rd=normalize(view*vec3(p,lens+.45*cos(t)));
        // Reproject onto a wider, stationary reference camera. Only the
        // finite ridges in ranges() receive lateral tracking parallax.
        vec3 plate=temporalProjectDirection(rd,mat3(1.0),lens*.8,aspect);
        vec2 uv=(plate.xy-.5)*2.5*vec2(aspect,1);
        vec3 col=plate.z>0.0?vista(uv,.95/iResolution.y,t):vec3(0);
        col*=max(.1,1.0-.09*dot(p,p));
        sum+=tonemapAgX(col*1.6);
    }
    fragColor=vec4(linearToSrgb(.25*sum)+ditherTPDF(fragCoord,0),1);
}
