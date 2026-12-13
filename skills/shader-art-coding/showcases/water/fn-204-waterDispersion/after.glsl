// The collector's shallows. Metres, z up.
// @render time=1.2
const float DEPTH=.14, GRAVITY=9.81, SLOPE=1.;
const vec3 SUN=vec3(-.64,.28,.715);
mat2 turn(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}
// Precomputed roots k tanh(kD) = (2 pi n / .75)^2 / g
vec3 sea(vec2 p,float t){
    const float ks[5]=float[5](8.578686,28.636131,64.388858,114.469078,178.857935);
    const float steep[5]=float[5](.085,.063,.051,.042,.024);
    vec3 s=vec3(0);
    for(int i=0;i<15;i++){
        int j=i/3;
        float a=.52+float(i)*2.41+.34*sin(float(i)*4.3);
        vec2 dir=vec2(cos(a),sin(a));
        float k=ks[j];
        float phase=k*dot(p,dir)-waterDispersion(k,DEPTH,GRAVITY)*t+float(i)*7.3;
        s+=steep[j]*vec3(sin(phase)/k,dir*cos(phase));
    }
    return s*SLOPE;
}
// Polar growth field. Angular lobes attenuate into the umbo.
float fan(vec2 p,out vec3 g){
    float r=length(p),a=atan(p.x,max(.024,p.y));
    float rib=cos(55.*a+.65*sin(a*11.)+.23*sin(19.*r+4.*a));
    float radius=.57+.47*cos(1.58*a)+.013*rib+.006*sin(34.*a);
    float d=min(p.y,min(radius-r,(1.09-abs(a))*r));
    g=vec3(r/radius,a,rib);
    vec2 w=vec2(abs(p.x+.018)-.21,p.y);
    float ear=min(-w.x,min(w.y+.048-.14*abs(p.x),.222-w.y-.52*abs(p.x)));
    return max(d,ear-.23*max(0.,.048-w.y+w.x));
}
float valve(vec2 p){
    vec3 g;
    float d=fan(p,g);
    float u=clamp(g.x,0.,1.);
    float h=smoothstep(.025,.23,p.y)*(.086+.34*u)*sqrt(1.-u)*smoothstep(-.035,.195,d);
    h+=.015*g.z*smoothstep(.09,.58,u)*smoothstep(.0,.08,d);
    return smoothstep(-.003,.022,d)*(.028+.024*smoothstep(.05,.24,p.y)+h+.003*cos(p.x*78.)*(1.-smoothstep(.02,.2,p.y)));
}
void shell(vec2 q,vec2 view,vec2 center,float size,float ang,vec3 dye,inout vec3 col,inout float z){
    mat2 R=turn(ang);
    vec2 p=R*(q-center)/size+vec2(0,.46);
    if(dot(p-vec2(0,.46),p-vec2(0,.46))>.85)return;
    vec3 g;
    vec2 sun=R*SUN.xy/SUN.z;
    // Trace the refracted sightline against the ribbed relief.
    vec2 origin=p;
    float hi=.31,lo=0.;
    for(int j=1;j<=24;j++){
        float h=.31*(1.-float(j)/24.);
        if(valve(origin+R*view*h)>h){lo=h;break;}
        hi=h;
    }
    for(int j=0;j<6;j++){
        float h=.5*(hi+lo);
        if(valve(origin+R*view*h)>h)lo=h;else hi=h;
    }
    p+=R*view*lo;
    float d=fan(p,g);
    if(lo<=0.){
        float occ=0.;
        for(int j=1;j<=10;j++){
            float v=float(j)*.026;
            occ=max(occ,smoothstep(-.38*v,.38*v,valve(p+sun*v)-v));
        }
        col*=mix(vec3(1),vec3(.115,.22,.29),occ)*(1.-.52*exp(39.*d));
        return;
    }
    z=lo*size;
    vec2 e=vec2(.004,0);
    vec3 n=normalize(vec3((vec2(valve(p-e.xy),valve(p-e.yx))-vec2(valve(p+e.xy),valve(p+e.yx)))*R,.008));
    float u=mix(length(p),g.x,smoothstep(.06,.24,p.y));
    float band=u+.004*valueNoise(p*34.)+.015*sin(g.y*9.);
    float growth=sin(254.*band+3.*sin(45.*band));
    float pigment=.09*valueNoise(p*135.)+valueNoise(vec2(g.y*11.,band*8.))+.16*sin(band*34.)+.24*valueNoise(vec2(58.*g.y,band*38.));
    float pearl=smoothstep(.84,1.02,u)+.29*(1.-smoothstep(.03,.32,p.y));
    vec3 base=mix(vec3(1,.8,.54),dye,smoothstep(.36,.72,pigment));
    base=mix(base,vec3(1.,.77,.52),pearl*.8);
    float hinge=1.-smoothstep(.052,.18,p.y+.03*cos(12.*p.x));
    base=mix(base,vec3(.96,.6,.36)*(.7+.22*sin(145.*p.y+abs(p.x)*25.)+.18*valueNoise(p*97.)),hinge);
    base*=.84+.128*growth+.075*g.z+.115*valueNoise(p*150.);
    float vis=1.;
    for(int j=1;j<=12;j++){
        float h=float(j)*.012;
        vis=min(vis,smoothstep(-.32*h,.25*h,lo+h-valve(p+sun*h)+.003));
    }
    float light=max(0.,dot(n,SUN))*vis;
    col=base*(vec3(.19,.24,.29)+1.28*light)+.53*vis*pow(max(0.,dot(n,normalize(SUN+vec3(view,1)))),36.);
}
// Coarse grit, calcareous chips and water-worn gravel
void chips(vec2 q,float scale,float density,inout vec3 c){
    vec2 x=q*scale;
    vec2 id=floor(x);
    float seed=hash12(id);
    if(seed>density)return;
    vec2 v=turn(seed*312.)*(fract(x)-.5+.26*(hash22(id+4.)-.5));
    v.y*=1.+hash12(id+7.);
    float radius=.075+.185*hash12(id+18.);
    float d=length(v)/radius+.26*(valueNoise(11.*v+id)-.5);
    c*=1.-.57*exp(-2.2*max(0.,d-.78));
    if(d<1.){
        vec3 n=normalize(vec3(v/radius,sqrt(max(.01,1.-d*d))));
        vec3 albedo=mix(vec3(.076,.033,.015),vec3(1,.86,.62),hash12(id-5.));
        c=albedo*(.23+max(0.,dot(n,SUN)))*(.64+.53*valueNoise(21.*v+id));
    }
}
// Curved blades rooted beyond the frame, bent toward the light.
void grass(float t,vec2 q,vec2 root,float angle,float len,float width,float seed,inout vec3 c){
    vec2 v=turn(angle)*(q-root);
    float u=clamp(v.y/len,0.,1.);
    if(v.y<0.||u>=1.||abs(v.x)>.08)return;
    float surge=sea(root,t-.05*u).x;
    float bend=.016*sin(5.*u+seed)+(.022+.35*surge)*u*u;
    float r=width*(1.-.94*u)*(.8+.2*cos(9.*u+seed));
    float x=(v.x-bend)/r;

    float shadow=(v.x-bend-.012*u);
    c*=1.-.54*exp(-shadow*shadow/(r*r+.00008*u))*(1.-smoothstep(.89,1.,u));
    float ridge=.5+.5*cos(3.*x+2.*sin(6.*u));
    vec3 leaf=mix(vec3(.022,.05,.004),vec3(.27,.38,.05),ridge);
    leaf*=.68+.14*sin(22.*x)*smoothstep(.002,.007,r)+.33*valueNoise(v*286.);
    leaf+=vec3(.15,.13,.04)*smoothstep(.73,1.,abs(x));
    c=mix(c,leaf,1.-smoothstep(r-.0005,r+.0005,abs(v.x-bend)));
}
vec3 bottom(float t,vec2 q,vec2 view,out float z){
    z=0.;
    float ripple=sin(63.*q.x+27.*q.y+4.*valueNoise(8.*q));
    float grain=valueNoise(q*920.);
    vec3 c=vec3(.84,.63,.37)*(.28+.65*grain+.16*ripple+.23*valueNoise(q*68.));
    float bank=smoothstep(.42,.8,valueNoise(q*11.+17.));
    chips(q,225.,.19+.46*bank,c);
    chips(q,88.,.045+.36*bank,c);
    chips(q,33.,.014+.24*bank,c);
    grass(t,q,vec2(-.245,-.19),1.13,.188,.008,2.,c);
    grass(t,q,vec2(-.23,-.19),.66,.136,.007,4.,c);
    grass(t,q,vec2(-.25,-.19),.42,.17,.01,3.,c);
    grass(t,q,vec2(.255,.19),-2.54,.166,.009,1.,c);
    grass(t,q,vec2(.255,.19),-2.14,.196,.007,4.,c);
    shell(q,view,vec2(-.043,.004),.16,-.98,vec3(.61,.061,.017),c,z);
    shell(q,view,vec2(.092,-.039),.081,2.28,vec3(.37,.097,.036),c,z);
    return c;
}
vec3 lagoon(vec2 uv,float t){
    vec3 eye=normalize(vec3(.04,-.59,1.));
    vec2 slope=eye.xy/eye.z;
    vec3 flatRay=refract(-eye,vec3(0,0,1),1./1.333);
    // Iterate the height of the entry point along an orthographic ray.
    vec2 center=uv*vec2(.126,.146)+flatRay.xy*DEPTH/flatRay.z;
    vec2 p=center+slope*sea(center,t).x;
    p=center+slope*sea(p,t).x;
    vec3 w=sea(p,t);
    vec3 n=normalize(vec3(-w.yz,1));
    vec3 ray=refract(-eye,n,1./1.333);
    float depth=DEPTH+w.x;
    vec2 q=p-ray.xy*depth/ray.z;
    float z;
    vec3 c=bottom(t,q,ray.xy/ray.z,z);
    q+=z*ray.xy/ray.z;
    // Approximate inverse sun-ray map and regularized area compression.
    vec2 l=q+(depth-z)*SUN.xy/SUN.z;
    vec2 eps=vec2(.0006,0.);
    l-=.32*(depth-z)*sea(l,t).yz;
    vec2 s=sea(l,t).yz;
    mat2 J=mat2((sea(l+eps.xy,t).yz-s),(sea(l+eps.yx,t).yz-s))/.0006;
    float det=determinant(mat2(1.)+J*(depth-z)*.47);
    float focus=.24+.57/sqrt(.006+det*det);
    float beam=smoothstep(-.08,.115,.101-abs(q.y-.34*q.x)+.085*(valueNoise(q*16.)-.5));
    c*=mix(vec3(.09,.25,.34),vec3(1.2,1.09,.88)*focus,beam)*exp(-vec3(4.,1.9,1.6)*(depth-z));
    // A bright patch of sky separate from the transmitted key.
    vec3 sky=vec3(.28,.63,.86)*smoothstep(-.4,.4,n.y*3.+uv.y);
    float spec=dot(reflect(-eye,n),normalize(vec3(-.51,.96,.73)));
    float F=fresnelDielectric(max(0.,dot(n,eye)),1.,1.333);
    c=mix(c+vec3(.004,.018,.019),sky+vec3(98.,83.,62.)*pow(max(0.,spec),1750.),F);
    return tonemapAgXPunchy(c*1.64);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0);
    for(int i=0;i<4;i++){
        vec2 offset=(vec2(i%2,i/2)-.5)*.5;
        vec2 uv=(2.*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        c+=.25*lagoon(uv,.25*mod(iTime,3.));
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1);
}
