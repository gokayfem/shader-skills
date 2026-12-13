// Cold hollow | first burner of the morning
// @render time=0.35
const float extinction=.143;
const float falloff=2.45;
const vec2 solar=vec2(-.72,.399);
const vec3 lightDir=vec3(-.888,.29,.357);
float phase;

float crags(vec2 p){
    vec2 v=p*vec2(1.28,.59);
    float h=valueNoise(v)*.80+.31*valueNoise(2.32*v+17.);
    v.x+=.13*valueNoise(v*4.);
    h+=.13*valueNoise(v*6.)+.064*valueNoise(v*13.);
    return h;
}
// A deeply cut central drainage winding between the shoulders.
float terrain(vec2 p){
    float bank=smoothstep(.16,1.94,abs(p.x+.32*sin(p.y*1.4))-.112*p.y);
    float h=crags(p);
    return -1.51+bank*(.74+.13*sin(p.y))+1.43*h+.022*p.y-.55*smoothstep(.2,1.7,p.x)*exp(-.08*p.y);
}
vec3 rock(vec3 p,float t){
    float e=.00065*t;
    vec2 d=vec2(e,0);
    float h=terrain(p.xz);
    vec3 n=normalize(vec3(h-terrain(p.xz+d),e,h-terrain(p.xz+d.yx)));
    vec2 tex=vec2(p.x+.46*p.z,p.y+.11*p.z);
    float chips=fbm(tex*vec2(38.,17.),4);
    // Fine gullies follow gravity. Bedding breaks up the cross slope.
    vec2 wall=vec2(p.x+.7*p.z+.032*chips,p.y);
    vec3 flutes=valueNoiseD(wall*vec2(54.,9.));
    vec3 fractures=valueNoiseD(tex*vec2(27.,68.));
    vec3 bump=vec3(flutes.y,.54*fractures.z,.6*flutes.y+.36*fractures.y);
    n=normalize(n+.36*(bump-n*dot(n,bump))/(1.+.06*t));
    float bed=p.y*41.+1.8*sin(p.x*3.+p.z)+2.5*chips;
    float strata=.56+.21*sin(bed)+.09*sin(3.7*bed)+.14*flutes.x;
    float shadow=1.;
    float s=.026;
    for(int j=0;j<13;j++){
        vec3 q=p+lightDir*s;
        shadow=min(shadow,clamp(12.*(q.y-terrain(q.xz)+.003)/s,0.,1.));
        s*=1.54;
    }
    vec3 albedo=mix(vec3(.082,.059,.054),vec3(.32,.206,.147),strata)*(.73+.68*chips+.29*fractures.x);
    float ao=.38+.62*smoothstep(-.45,.48,h-.5*(terrain(p.xz+.22)+terrain(p.xz-.22)));
    vec3 bounce=vec3(.047,.109,.22)*(.4+max(n.y,0.))*ao;
    return albedo*(bounce+vec3(3.5,1.63,.48)*shadow*max(0.,dot(n,lightDir)+.22*chips));
}
float valley(vec3 ro,vec3 rd,float end){
    if(rd.y>.061)return end;
    float t=1.0,prev=t;
    for(int i=0;i<420;i++){
        vec3 p=ro+t*rd;
        float h=p.y-terrain(p.xz);
        if(h<0.){
            for(int j=0;j<8;j++){
                float mid=.5*(prev+t);
                vec3 q=ro+rd*mid;
                if(q.y>terrain(q.xz))prev=mid;else t=mid;
            }
            return t;
        }
        prev=t;
        t+=max(.0025*t,min(.14,h*.142));
        if(t>=end)break;
    }
    return end;
}
vec3 morning(vec2 u){
    float r=length(u-solar);
    vec2 p=u*vec2(2.,9.);
    p.y+=.62*fbm(p*.57,4);
    float cloud=smoothstep(-.31,.37,fbm(p,7));
    vec3 sky=mix(vec3(2.6,.99,.31),vec3(.074,.21,.41),smoothstep(.23,.97,u.y+.14*cloud));
    sky*=.68+.55*cloud;
    return sky+vec3(1.,.54,.15)*(.082/(.006+r*r)+15.*(1.-smoothstep(.064,.069,r)));
}
// Surface of revolution with tangent conical skirt. Coordinates in envelope radii.
vec3 flight(vec2 q,inout float z){
    float y=q.y;
    float radius=y<-.55?1.197+.659*y:sqrt(max(0.,1.-y*y));
    float burn=smoothstep(-.35,.88,cos(phase-.82))*(.91+.09*sin(phase*11.));
    if(y< -1.61){
        float x=abs(q.x);
        float w=.097+.072*(y+1.8);
        if(x<w && y< -1.795 && y> -1.91){
            z=6.38;
            float weave=.73+.19*sin(352.*y)+.08*cos(212.*q.x);
            if(y> -1.816 || x>.082)weave=.22;
            return vec3(.31,.117,.03)*weave*(.28+smoothstep(.04,.09,-q.x));
        }
        if(y< -1.795 || x>.17)return vec3(0);
        // Pilot behind the rim and a shaded burner manifold.
        if(length(q-vec2(-.027,-1.75))<.018 ||
           length((q-vec2(-.028,-1.798))*vec2(1.,.67))<.031 ||
           (abs(y+1.696)<.018 && x<.041)){
            z=6.39;
            return vec3(.022,.013,.011)+burn*vec3(.28,.084,.01)*smoothstep(-1.76,-1.715,y);
        }
        float wire=abs(x-.083-.27*(y+1.79));
        if(wire<.006 || abs(x-.043-.46*(y+1.79))<.004 || (abs(y+1.703)<.011 && x<.11)){
            z=6.4;
            return vec3(.012,.008,.006);
        }
        float plume=(y+1.69)*11.;
        float core=abs(q.x+.006*sin(phase*17.+plume*4.));
        if(core<(.013+.034*plume)*burn && y> -1.698){
            z=6.4;
            return mix(vec3(.32,.59,1.8),vec3(14,4,.36),smoothstep(.12,.58,plume))*burn;
        }
        return vec3(0);
    }
    if(abs(q.x)>=radius)return vec3(0);
    float theta=asin(clamp(q.x/radius,-1.,1.));
    float panel=theta*4.456+.32+.055*sin(phase);
    float f=fract(panel)-.5;
    float id=floor(panel);
    float row=asin(clamp(max(y,-.55),-.99,1.))+1.197*min(y+.55,0.);
    float cut=row*6.2+.18*f*f+.012*sin(17.*f);
    float edge=abs(f);
    float seam=smoothstep(.437,.5,edge);
    float stitch=smoothstep(.452,.50,abs(fract(cut)-.5));
    float wrinkle=fbm(vec2(f*7.+id*31.,row*36.),3);
    float a=theta+.49*f+.76*f*f*f+.12*wrinkle;
    vec3 n=normalize(vec3(sin(a),max(-.659,y/max(radius,.01)),-cos(a)));
    z=6.4-.73*radius*cos(theta);
    float sun=dot(n,lightDir);
    float panelTint=hash12(vec2(id,floor(cut)));
    vec3 dye=vec3(.68,.027,.006);
    if(mod(id,7.)<2.)dye=vec3(.94,.57,.24);
    if(mod(id,7.)>5.5 || abs(mod(id,7.)-2.)<.1)dye=vec3(.93,.127,.008);
    if(cut< -6.)dye*=.31;
    if(y< -1.40 || y>.984)dye=vec3(.025,.021,.032);
    if(abs(y+1.395)<.008 || abs(y-.975)<.006)dye=vec3(.67,.24,.037);
    float thread=(1.-.65*seam)*(1.-.42*stitch)*(.83+.26*panelTint+.32*wrinkle);
    float trans=exp(-2.9*length(q-vec2(-.67,.29)));
    vec3 m=dye*(vec3(.079,.088,.164)+vec3(1.,.61,.32)*(5.*max(0.,sun)+3.4*trans));
    m+=vec3(.65,.27,.083)*pow(max(0.,sun),5.);
    m+=vec3(1.,.24,.014)*burn*exp(-3.4*length((q+vec2(.0,1.38))*vec2(1.7,1.)))*3.6*(y< -1.40?.095:1.);
    return thread*m;
}
vec3 capture(vec2 u){
    vec3 ro=vec3(0,1.4,0),rd=normalize(vec3(u.x,u.y-.18,4));
    float z=32.;
    vec2 q=(u-vec2(.55+.032*cos(phase),.271+.049*sin(phase-.94)))/.47;
    vec3 c=flight(q,z);
    float t=valley(ro,rd,z/rd.z);
    vec3 p=ro+rd*t;
    if(t<z/rd.z)c=rock(p,t);
    else if(z==32.)c=morning(u);
    float r=length(u-solar);
    vec2 cell=p.xz*(.72/(1.+.046*t))+vec2(.28*cos(phase),.14*sin(phase));
    float layer=fbm(cell,5);
    float a=extinction*exp(1.65*layer+.48*sin(phase+.8*cell.x+.21*cell.y));
    float fog=heightFog(ro,rd,t,a,falloff);
    vec3 air=vec3(.174,.274,.409)+vec3(1.,.46,.12)*(.39/(.11+r*r));
    if(t<32./rd.z)c=mix(c,air,smoothstep(11.,30.,t));
    c=mix(c,air,fog);
    c+=vec3(1.,.48,.17)*(.018/(r*r+.028));
    return c*1.27/(1.+.17*dot(u,u));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.);
    vec2 u=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 c=vec3(0);
    for(int i=0;i<4;i++){
        vec2 offset=vec2(i%2,i/2)-.5;
        c+=.25*tonemapAgX(capture(u+offset/iResolution.y));
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.);
}
