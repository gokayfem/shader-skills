// Carbon stars • blue hour on the quay
// @render time=1.2
const float shutter=.022; // one sigma in flight units
const float aperture=.011;
const vec2 tip=vec2(-.284,-.058);
const vec2 stem=vec2(.8660254,.5);
const vec3 eye=vec3(0.,0.,3.);
const vec3 flame=vec3(1.,.285,.043);
const float cycle=6.283185307;
float sqC(float x){return x*x;}

vec3 quay(vec2 uv){
    float horizon=uv.y+.195*uv.x+.55;
    vec3 sky=vec3(.006,.03,.046)*exp(-.8*sqC(horizon-.75))*
        max(.07,.49+.72*fbm(uv*1.7,4));
    sky*=.08+smoothstep(-.35,.42,horizon-.52*valueNoise(vec2(uv.x*4.,6.)));
    for(int i=0;i<68;i++){
        vec4 h=hash44(vec4(i,3,7,5));
        float x=4.*h.x-2.;
        float y=.5*sqC(h.y)+.1*sin(5.*x);
        float r=.038+.135*sqC(h.z);
        vec2 offset=vec2(uv.x-x,horizon-y);
        float d=length(offset*vec2(1.+.18*x*x,1.))/r;
        vec3 tint=mix(vec3(.09,.55,.68),vec3(1.,.42,.12),step(.58,h.w));
        sky+=tint*pow(h.w+.18,4.)*(.046+.21*h.z)*
          ((1.-smoothstep(.87,1.09,d))*(.68+.29*d)+.08*exp(-d*d*.32));
    }
    return sky;
}

// Two drifting, looped parcels of backlit smoke
float plume(vec2 q,float t){
    float density=0.;
    for(int j=0;j<2;j++){
        float u=fract(t+.5*float(j));
        vec2 p=q-vec2(.73,1.13)*u;
        p.x-=.56*p.y+.13*sin(6.*p.y+float(j));
        vec2 w=vec2(fbm(3.8*p,4),fbm(4.*p+8.,4));
        float field=fbm(6.*p+1.32*w,5);
        density+=sqC(sin(3.141593*u))*exp(-sqC((p.x+w.x*.38)/(.17+.25*u)))*
            exp(-sqC((p.y+.18)/.68))*smoothstep(-.16,.39,field);
    }
    return density*smoothstep(-.17,.09,q.y);
}

float ash(vec3 p){
    float grain=valueNoise(p*39.)*.56+valueNoise(p*91.)*.3+valueNoise(p*185.)*.14;
    return length(vec3(max(p.x,0.),p.yz))-.065-.034*(grain-.5);
}

vec3 coating(vec2 local,float pulse,out float front,out float mask){
    mask=0.; front=3.;
    if(abs(local.y)>.086 || local.x>.09) return vec3(0.);
    vec3 p=vec3(local,.09);
    float d=.1;
    for(int j=0;j<36;j++){
        d=ash(p);
        if(d<.00045 || p.z<-.04) break;
        p.z-=max(.0006,.51*d);
    }
    if(d>.002) return vec3(0.);
    mask=1.-smoothstep(.00045,.002,d);
    front-=p.z;
    vec2 e=vec2(.0017,0.);
    vec3 n=normalize(vec3(ash(p+e.xyy)-ash(p-e.xyy),ash(p+e.yxy)-ash(p-e.yxy),
                           ash(p+e.yyx)-ash(p-e.yyx)) + vec3(0.,0.,.00001));
    vec3 l=normalize(vec3(1.,.35,.33));
    float ao=smoothstep(.047,.078,length(p.yz));
    float vis=1.;
    for(int i=1;i<7;i++){
        float s=float(i)*.007;
        vis=min(vis,clamp(.27+ash(p+l*s)*3./s,0.,1.));
    }
    float mica=valueNoise(p*168.);
    float facing=max(0.,dot(n,l));
    float glint=pow(max(dot(n,normalize(l+vec3(0.,0.,1.))),0.),19.);
    float lit=pulse/(.026+p.x*p.x);
    vec3 surface=vec3(.043,.091,.15)*(.15+.85*ao)*max(.13,dot(n,normalize(vec3(0.,1.,.4))));
    surface+=flame*lit*(vis*(.084*facing+glint*.9)+.016*ao);
    surface*=.16+1.2*mica*mica;
    float fissure=smoothstep(.52,.77,valueNoise(p*68.)+.18*(1.-ao));
    return surface+vec3(1.,.085,.003)*fissure*exp(19.*p.x)*18.*pulse;
}

// Project the exposure ellipsoid. Defocus spreads the flux in both axes.
vec3 ember(vec2 pixel,vec3 p,vec3 v,float power,float width,float front,float mask){
    float blur=aperture*abs(p.z);
    float along=max(.001,length(v)*shutter);
    vec2 sigma=sqrt(vec2(along*along,width*width)+blur*blur);
    mat3 cov=splatCov3D(v,sigma.x,sigma.y);
    vec2 c; vec3 k; float r,z,op;
    if(!splatProject2D(p,cov,eye,cameraMatrix(eye,vec3(0.),0.),fovToFocal(36.869898),
                     iResolution.xy,.18,.18,.235,1.5*iResolution.y,c,k,r,z,op)) return vec3(0.);
    // Quench the outer spray smoothly before the edge of the macro field.
    vec2 extent=abs(c)*2./iResolution.xy;
    op*=1.-smoothstep(.71,.944,max(extent.x,extent.y));
    vec2 d=pixel-c;
    if(dot(d,d)>9.*r*r) return vec3(0.);
    op*=1.-mask*smoothstep(front-.01,front+.01,z);
    float core=splatEval2D(d,k);
    float scatter=splatEval2D(d,k/9.)*.024;
    return (core+scatter)*power*op*along*width/(sigma.x*sigma.y)*flame;
}

void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 pixel=fragCoord-.5*iResolution.xy;
    vec2 uv=2.*pixel/iResolution.y;
    vec2 q=uv-tip;
    float t=fract(iTime/3.), a=cycle*t;
    float pulse=1.+.17*sin(11.*a)+.14*cos(17.*a)+.15*sin(5.*a);
    float r=length(q);
    vec3 col=quay(uv);
    float fog=plume(q,t);
    col+=fog*(vec3(.025,.056,.082)+vec3(1.,.55,.26)*pulse*.033/(.09+r*r));
    float front,mask;
    vec3 rod=coating(vec2(dot(q,stem),dot(q,vec2(-stem.y,stem.x))),pulse,front,mask);
    col=mix(col,rod,mask);

    // Individual grains leave the cap at staggered phases and cool under drag.
    for(int i=0;i<240;i++){
        vec4 h=hash44(vec4(i,32,3,5));
        vec3 seed=hash33(vec3(i,2,19));
        float u=fract((2.+floor(3.*seed.x))*t+h.w);
        float phi=cycle*h.x;
        vec3 v=vec3(cos(phi),sin(phi),2.*h.z-1.)*(.35+1.52*h.y);
        if(dot(v.xy,stem)<0.) v.z+=sign(v.z)*.42;
        vec3 p=vec3(tip,0.)+v*u*(1.-.19*u);
        p.y-=.26*u*u;
        v*=1.-.38*u;
        v.y-=.52*u;
        float power=(1.+25.*sqC(seed.y))*smoothstep(0.,.035,u)*(1.-smoothstep(.16,.94,u));
        col+=ember(pixel,p,v,power,.00052+.00062*seed.z,front,mask);
    }
    // The brighter grains fracture in flight. Children inherit some momentum.
    for(int i=0;i<16;i++){
        vec4 h=hash44(vec4(i,62,74,3));
        float u=fract((1.+mod(float(i),3.))*t+h.w);
        float phi=cycle*h.x;
        vec3 v=vec3(1.65*cos(phi)+.54,1.23*sin(phi)+.26,.48*(h.z-.5));
        float split=.26+.22*h.y;
        float dt=u-split;
        vec3 origin=vec3(tip,0.)+v*min(split,u);
        col+=ember(pixel,origin,v,31.*smoothstep(0.,.06,u)*(1.-smoothstep(-.03,.02,dt)),.0011,front,mask);
        if(dt<=0. || dt>.44) continue;
        for(int j=0;j<14;j++){
            vec3 b=hash33(vec3(i,j,13));
            vec3 w=vec3(cos(cycle*b.x),sin(cycle*b.x),b.z-.5)*(.22+.52*b.y)+v*.14;
            vec3 p=origin+w*dt;
            p.y-=.36*dt*dt;
            w.y-=.72*dt;
            float power=22.*smoothstep(0.,.03,dt)*(1.-smoothstep(.08,.44,dt));
            col+=ember(pixel,p,w,power,.00068,front,mask);
        }
    }
    // Bright metal flecks at the moving combustion front
    for(int i=0;i<55;i++){
        vec3 h=hash33(vec3(i,8,37));
        float u=fract(6.*t+h.x);
        vec3 v=vec3(cos(cycle*h.y),sin(cycle*h.y),h.z-.5);
        vec3 p=vec3(tip,.042)+v*(.038+u*.175);
        col+=ember(pixel,p,v,36.*sqC(sin(3.141593*u)),.00066,front,mask);
    }
    vec2 hot=q+.015*vec2(sin(a*7.),cos(a*5.));
    hot+=.032*vec2(fbm(hot*21.+vec2(sin(a),cos(a)),3),fbm(hot*35.-vec2(cos(a),sin(a)),3));
    float core=length(hot*vec2(.89,1.22));
    col+=pulse*(flame*.013/(.007+r*r)+vec3(1.,.58,.19)*21.*exp(-sqC(core/.054)));
    col*=exp(-.31*dot(uv,uv));
    fragColor=vec4(linearToSrgb(1.-exp(-col))+ditherTPDF(fragCoord,0),1.);
}
