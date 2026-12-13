// Drift • Pacific sea nettle
// Bind the 1024 x 1536 R16F bake with LINEAR filtering for hardware sampling.
#define DEBUG_MODE 0
const vec3 LO=vec3(-1.1,-.3,-1.1), HI=vec3(1.1,1.,1.1);
const vec3 GRID=vec3(128.,96.,128.);
// Begin bake
float bell(vec3 p){
    float r=length(p.xz), a=atan(p.z,p.x+1e-6);
    float lobe=cos(16.*a);
    float rim=.052*lobe+.015*cos(32.*a)+.018*sin(5.*a);
    float shell=length(vec2(r*(1.+.014*lobe*r),p.y*1.22))-.91;
    // Roll the lip where the two faces meet the cut edge.
    vec2 face=vec2(abs(shell)-(.054+.082*max(p.y,0.)),rim-p.y);
    vec2 corner=face+.033;
    return (length(max(corner,0.))+min(max(corner.x,corner.y),0.)-.033)*.74;
}
// End bake
float field(vec3 p){
    if(all(equal(textureSize(iChannel0,0),ivec2(1024,1536))))
        return sampleSdfAtlas(iChannel0,p,LO,HI,GRID,8.);
    // Unbound gallery preview evaluates the source of the bake.
    return bell(p);
}
// @render time=0.85
const float PULSE=.19;
const float FRAME=1.26;
const float EXPOSURE=1.18;
#define AA 2
vec3 water(vec2 uv,float t){
    float shaft=uv.x-.46*uv.y;
    float caustic=valueNoise(vec2(shaft*3.,.2*sin(t)))+.43*valueNoise(vec2(shaft*11.,.16*cos(t)));
    vec3 c=vec3(.0008,.016,.024)*exp(1.38*uv.y-.49*uv.x)*(.24+.65*caustic)*exp(-.38*abs(shaft+.71));
    for(int i=0;i<7;i++){
        float f=float(i);
        vec2 q=uv*(2.+6.*f)+.17*vec2(cos(t+f),sin(t+f));
        vec2 h=hash22(floor(q));
        vec2 d=fract(q)-.19-.62*h;
        c+=vec3(.38,.78,1.)*pow(h.x,9.)*exp(-dot(d,d)*(78.+250.*f))*(.019+.032*f);
    }
    return c;
}
// Project the marginal tentacles from the attachment ring. A delayed
// contraction travels down each filament as the head releases.
vec3 streamers(vec3 c,vec2 q,float t,float w,float px){
    for(int i=0;i<32;i++){
        float a=(float(i)+.19)*.19634954;
        float lobe=cos(16.*a);
        float rim=.052*lobe+.015*cos(32.*a)+.018*sin(5.*a);
        float u=-q.y+.965*rim*(.91+(.96-w)*1.29)-.238*sin(a)*w;
        float l=1.40+.68*cos(7.*a)+.19*sin(a);
        if(u<-.08||u>l)continue;
        float k=max(u,0.);
        float lag=t-3.6*k;
        float x=.91*cos(a)*(w+.5*PULSE*(cos(t)-cos(lag)))*exp(-.61*k);
        x+=.083*k*k+k*(.082*sin(4.6*k+3.*a-t)+.029*sin(10.*k+7.*a-t));
        x+=.014*k*sin(21.*k+5.*a-t)+.012*sin(a*11.)*sin(9.*k);
        float d=abs(q.x-x);
        float fade=smoothstep(-.08,.015,u)*(1.-smoothstep(.54*l,l,u));
        float b=(.004+.002*sin(9.*a))*(1.-.65*k/l);
        float f=max(px*.64,.002)+.002*(1.-sin(a));
        float hit=exp(-d*d/(f*f+b*b))*b/(b+f);
        float bead=.82+.18*sin(144.*u+3.*a);
        c+=vec3(1.,.225,.062)*fade*(hit*bead*(.77+.54*sin(a))+.028*exp(-48.*d));
    }
    return c;
}
// Oral arms. Sample successive folds along the sightline, compositing
// transmitted radiance from back to front.
vec3 lace(vec3 c,vec2 q,float t){
    float s=.45-q.y;
    if(s<0.||s>2.18||abs(q.x-.06*s*s)>.67)return c;
    for(int i=0;i<5;i++){
        float a=float(i)*2.39996;
        float l=1.61+.49*cos(4.*a);
        if(s>l)continue;
        float taper=(1.-smoothstep(.39,l,s))*smoothstep(0.,.3,s);
        float phase=5.*s+a-t;
        float center=.24*sin(a)+.106*sin(phase)+.058*s*s+.021*sin(phase*2.+a);
        float r=(.12+.05*sin(phase+a))*taper;
        float x=q.x-center;
        if(abs(x)>r*1.6+.01)continue;
        float light=(.21+.137*float(i))*(.78+.22*sin(phase+.5));
        float foot=smoothstep(.0,.18,taper);
        float twist=sin(s*32.+phase+2.*sin(s*17.+a));
        float fleck=valueNoise(vec2(x*71.,s*64.+a));
        for(int j=0;j<72;j++){
            float z=float(j)/36.-1.;
            float theta=phase*1.8+z*5.+sin(s*18.+a+z*3.);
            float fold=sin(theta)+.34*sin(2.7*theta+.7*sin(s*41.+z*6.));
            float flounce=sin(4.*theta+twist*3.+z*6.+s*38.);
            float h=x-r*(fold*(.77+.12*twist)+.22*z+.14*flounce+.08*sin(88.*s+z*7.));
            float fall=1.-smoothstep(.7,1.,abs(z));
            float d=abs(h);
            float lum=.31+.32*sin(theta+1.4)+.19*fold+.24*z+.27*flounce+.23*fleck;
            float lip=exp(-d*211.);
            float tissue=exp(-d*85.)*.083+lip*.47;
            vec3 col=mix(vec3(.28,.014,.006),vec3(3.2,1.47,.63),clamp(lum,0.,1.))*light;
            c=mix(c,col,tissue*fall*foot);
        }
    }
    return c;
}
vec3 mantle(vec3 c,vec2 q,float t,float w,float px){
    vec3 ro=vec3(q,1.21),rd=vec3(0.,0.,-1.);
    mat2 turn=mat2(.965,.262,-.262,.965);
    ro.yz=turn*ro.yz;rd.yz=turn*rd.yz;
    vec3 scale=vec3(w,.91+(.96-w)*1.29,w);
    ro/=scale;rd/=scale;
    float ray=0.;
    float nearest=10.;
    vec3 p=ro, closest=ro;
    for(int i=0;i<96;i++){
        p=ro+rd*ray;
        float d=field(p);
        if(d<nearest){ nearest=d; closest=p; }
        if(d<.00065)break;
        ray+=max(.0006,.69*d);
        if(ray>2.42)break;
    }
    if(nearest>.002)return c;
    p=closest;
    vec2 e=vec2(.019,0.);
    vec3 n=normalize(vec3(field(p+e.xyy)-field(p-e.xyy),field(p+e.yxy)-field(p-e.yxy),field(p+e.yyx)-field(p-e.yyx))/scale);
    vec3 v=-normalize(rd);
    float a=atan(p.z,p.x+1e-6);
    float r=length(p.xz);
    float y=p.y;
    float rim=y-(.052*cos(16.*a)+.015*cos(32.*a)+.018*sin(5.*a));
    float cloud=valueNoise(12.*p)+.51*valueNoise(31.*p)+.32*valueNoise(82.*p);
    float grain=valueNoise(p*86.);
    float phi=a*16.+.7*sin(y*9.+a*3.)+.34*(cloud-.8);
    float canal=abs(sin(.5*phi));
    float rib=exp(-canal*canal*5.)*smoothstep(.1,.76,r);
    float vein=exp(-canal*22.)+.58*exp(-abs(canal-.34-.12*sin(10.*y+a*4.))*31.);
    float silk=(.5+.5*cos(7.*phi+cloud*3.))*smoothstep(.24,.66,r);
    float branch=abs(sin(phi*2.+2.4*sin(y*17.+3.*a)+cloud));
    vein+=.27*exp(-branch*9.)*smoothstep(.25,.8,r);
    // Light travels through the wet outer layer before reaching the canals.
    vec3 sun=normalize(vec3(-.81,.55,.17));
    float depth=0.;
    for(int j=1;j<=9;j++){
        float d=field(p+float(j)*.045*sun);
        depth+=1.-smoothstep(-.014,.016,d);
    }
    float shade=exp(-.173*depth);
    float laceEdge=exp(-abs(rim)*29.);
    float ndv=clamp(dot(v,n),0.,1.);
    float edge=pow(1.-ndv,2.4);
    float key=max(0.,dot(n,normalize(vec3(-.76,.54,.36))));
    float back=max(0.,dot(n,normalize(vec3(-.48,.2,-.87))));
    float thickness=1./(.26+.74*ndv);
    float pigment=.081+.95*rib+.17*cloud+.088*silk;
    vec3 transmit=exp(-vec3(.56,1.31,2.2)*pigment*thickness);
    vec3 amber=vec3(1.,.089,.009)*pigment*(.134+1.63*key+.69*back)*(.58+.42*shade);
    vec3 glow=vec3(1.,.36,.086)*(vein*.59*r+laceEdge*1.58+edge*.62)*(.19+cloud)*(.39+.61*shade);
    float stipple=smoothstep(.61,.93,grain)*smoothstep(.69,1.21,cloud);
    vec3 sheen=vec3(.39,.92,1.)*(edge*(.084+2.12*key)+.16*pow(key,9.));
    vec3 halfDir=normalize(sun+v);
    sheen+=vec3(.71,.92,1.)*pow(max(0.,dot(n,halfDir)),86.)*(.41+grain)*shade;
    vec3 body=transmit*c+amber+glow+sheen+vec3(1.,.68,.32)*stipple*.37;
    return mix(c,body,1.-smoothstep(.0008,.002,nearest));
}
vec3 drift(vec2 uv,float t,float px){
    vec3 c=water(uv,t);
    float beat=.5+.5*cos(t), w=.96-PULSE*beat;
    vec2 axis=normalize(vec2(1.,.245+.045*sin(t)));
    vec2 v=uv-vec2(.62+.105*sin(t),.098+.032*sin(t));
    vec2 q=vec2(dot(v,vec2(axis.y,-axis.x)),dot(v,axis));
    c=streamers(c,q,t,w,px);
    c=lace(c,q,t);
    c=mantle(c,q,t,w,px);
    // Out-of-focus marine snow in front of the focal plane.
    for(int j=0;j<3;j++){
        float z=float(j);
        vec2 cell=uv*(1.7+z)+.29*vec2(cos(t+z),sin(t+z));
        vec2 h=hash22(floor(cell)+12.41);
        vec2 d=fract(cell)-.2-.6*h;
        c+=vec3(.24,.58,.64)*pow(h.y,8.)*.073*exp(-dot(d,d)*(130.+84.*z));
    }
    return c;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float px=2.*FRAME/iResolution.y;
    vec2 uv=(fragCoord-.5*iResolution.xy)*px;
    vec3 sum=vec3(0.);
    for(int i=0;i<AA;i++) for(int j=0;j<AA;j++){
        vec2 offset=(vec2(i,j)+.5)/float(AA)-.5;
        vec3 c=drift(uv+px*offset,fract(iTime/3.)*6.2831853,px);
        sum+=tonemapAgX(c*EXPOSURE);
    }
    fragColor=vec4(linearToSrgb(sum/float(AA*AA)),1.);
}
