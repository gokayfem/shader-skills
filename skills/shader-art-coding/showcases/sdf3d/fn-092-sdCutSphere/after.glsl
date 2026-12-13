// After rain • macro study of sessile drops
// @render time=0.35
#define DEBUG_MODE 0
const int samples=12; // fixed aperture samples per pixel
const float aperture=.008;
const float swing=.066; // excursion of h/r, keep below .128
const float TAU_DROP=6.2831853;
float phase;
vec4 drops[4]; // x,z,r,h
vec4 bead(vec2 xz,float size,float k){
    // V = pi r^3 (1-k)^2 (2+k) / 3, k=h/r. Hold V fixed.
    float r=size*pow(3.45/((1.-k)*(1.-k)*(2.+k)),1./3.);
    return vec4(xz,r,r*k);
}
vec2 map(vec3 p){
    vec2 hit=vec2(100.,-1.);
    for(int i=0;i<4;i++){
        vec4 b=drops[i];
        vec3 q=p-vec3(b.x,-b.w,b.y);
        float d=sdCutSphere(q,b.z,b.w);
        if(d<hit.x)hit=vec2(d,float(i));
    }
    return hit;
}
float bell(float x){return exp(-x*x);}
// Two staggered whorls. Each petal gets its own bend, length and pleating.
vec3 bloom(vec3 c,vec2 p){
    float r=length(p);
    float a=atan(p.y,p.x+.000001);
    c=mix(c,vec3(.24,.002,.022),1.-smoothstep(.49,.69,r));
    for(int j=0;j<2;j++){
        float count=19.-float(j)*4.;
        float u=(a+.15*r)*count/TAU_DROP+float(j)*.31;
        float id=mod(floor(u+.5),count);
        vec2 seed=hash22(vec2(id,j));
        float x=fract(u+.5)-.5+.12*(seed.x-.5)*r;
        float y=(r-.16)/(.78+.16*seed.y-.05*float(j));
        float ridge=cos(33.*x+3.*sin(3.*y)+seed.y*7.);
        float edge=length(vec2(1.87*x,(y-.46)*1.88))+.026*ridge*y;
        float vein=.76+.15*cos(x*11.+y*2.)+.126*ridge+.081*cos(78.*x+y*5.);
        vec3 tint=mix(vec3(.19,.001,.025),vec3(2.65,.082,.31),smoothstep(.16,.87,r));
        tint=mix(tint,vec3(5.,1.65,1.12),smoothstep(.72,1.12,y+.04*ridge));
        tint*=vein*(.44+.71*seed.x)*(.6+.4*float(j))*(1.-.42*p.x);
        c=mix(c,tint,1.-smoothstep(.935,1.015,edge));
    }
    // Raised cluster of individual florets.
    vec2 g=p*34.;
    float z=0.;
    for(int i=-1;i<=1;i++)for(int j=-1;j<=1;j++){
        vec2 k=floor(g)+vec2(i,j);
        vec2 v=g-k-.1-.8*hash22(k);
        z=max(z,bell(length(v)*2.5)*(.35+hash12(k)));
    }
    vec3 heart=mix(vec3(.12,.018,.003),vec3(2.6,.72,.012),smoothstep(.08,.24,r));
    heart=heart*(.32+z)+vec3(5.,2.5,.17)*z*z;
    return mix(c,heart,1.-smoothstep(.223,.253,r-z*.025));
}
vec3 garden(vec3 o,vec3 v,float blur){
    vec2 q=v.xy/max(.3,-v.z);
    float canopy=valueNoise(q*4.+1.3)+.55*valueNoise(q*9.);
    vec3 c=mix(vec3(.001,.009,.015),vec3(.045,.27,.22),smoothstep(.39,1.42,canopy+q.y*.22));
    c+=vec3(.24,.39,.47)*smoothstep(.18,.74,v.y);
    for(int i=0;i<58;i++){
        vec2 h=hash22(vec2(i,37));
        float d=length(q-(h-.5)*vec2(1.08,.73));
        float w=.012+.055*hash11(float(i));
        float b=.005+.20*w*blur;
        c+=mix(vec3(.15,.7,.68),vec3(1.,.65,.16),h.y)*
            (.04+1.15*pow(hash11(float(i)+21.),4.))*smoothstep(.04,.21,abs(q.x))*(1.-smoothstep(w-b,w+b,d))*(.68+.38*bell((d-w)/b));
    }
    vec2 p=(o.xy+q*(o.z+5.)-vec2(-.44+.26*sin(phase),.055+.09*cos(phase)))/1.29;
    if(v.z<-.3){
        if(blur>.5){
            // Out-of-focus color of the flower, with a soft lobed edge.
            float r=length(p);
            float a=atan(p.y,p.x+.0001);
            c=mix(c,mix(vec3(.68,.056,.018),vec3(1.35,.047,.24),smoothstep(.05,.6,r)),
                .88*(1.-smoothstep(.37,1.48,r+.024*cos(15.*a))));
        }else if(length(p)<1.2)c=bloom(c,p);
    }
    float sun=max(dot(v,normalize(vec3(-.68,.65,-.33))),0.);
    return c+vec3(1.,.84,.55)*(430.*pow(sun,760.)+22.*pow(sun,54.))
        +vec3(2.,3.,4.)*smoothstep(.48,.65,v.y)*smoothstep(-.1,.6,v.x);
}
// Longitudinal vascular bundles, finer wax cells and raking backlight.
vec3 leaf(vec2 p){
    float focus=bell(.85*(p.y-.42));
    float u=p.y+.56*p.x+.12*sin(p.x*1.5)+.038*valueNoise(p*4.);
    vec2 g=vec2(p.x*19.,u*68.);
    vec3 cell=valueNoiseD(g);
    vec3 fibre=valueNoiseD(g*vec2(.19,.48));
    float vein=bell(sin(8.*u+.4*fibre.x)*6.);
    vec3 n=normalize(vec3(.18*cell.y,1.,.33*cell.z+.46*fibre.z));
    float wax=pow(max(0.,dot(n,normalize(vec3(-.3,1.,.57)))),28.);
    float stria=valueNoise(vec2(p.x*2.,u*16.));
    float tissue=.35+fibre.x*.64+cell.x*.49+vein*.34;
    vec3 c=mix(vec3(.004,.031,.022),vec3(.086,.34,.063),.7*stria+.3*valueNoise(p*2.));
    float back=bell((p.y+.76)*1.55);
    c*=mix(.38,tissue,focus)*(.67+.8*back);
    c+=vec3(.12,.29,.23)*wax*(.42+back)*focus;
    for(int i=0;i<4;i++){
        vec4 b=drops[i];
        vec2 q=(p-b.xy)/b.z;
        float contact=sqrt(1.-b.w*b.w/(b.z*b.z));
        float shadow=length(q-vec2(.86,.43));
        c*=.23+.77*smoothstep(.61,1.31,shadow);
        vec2 l=mat2(.894,-.447,.447,.894)*q;
        float caustic=bell(3.*l.y)*bell(3.1*(l.x+.7*b.w/b.z-1.96+1.65*l.y*l.y));
        c+=vec3(.71,1.,.19)*caustic*(tissue*.42+wax)*(.4+stria);
        c*=.055+.945*smoothstep(contact-.04,contact+.57,length(q));
    }
    return c;
}
// Fine dew on the exposed wax. Search the few rows spanned by a grazing ray.
vec3 mist(vec2 p,vec3 rd,vec3 base){
    vec2 grid=floor(p*5.);
    float shade=1.;
    float nearest=100.;
    vec3 result=base;
    for(int j=-1;j<4;j++)for(int ix=-1;ix<=1;ix++){
        float shift=hash11(grid.y+float(j));
        vec2 k=grid+vec2(ix,j);
        k.x-=step(fract(p.x*5.),shift);
        vec3 h=hash32(k);
        if(h.z<.63)continue;
        vec2 center=(k+vec2(shift,0)+.20+.60*h.xy)*.2;
        float r=.007+.027*pow((h.z-.63)/.37,3.);
        if(abs(center.x-p.x)>.18 || center.y< -1.0+.22*center.x || center.y>1.55)continue;
        float room=10.;
        // Static exclusion radii prevent specks popping as the large drops flex.
        vec4 clearance=vec4(.90,.37,.23,.14);
        for(int i=0;i<4;i++)room=min(room,length(center-drops[i].xy)-clearance[i]);
        if(room<r+.018)continue;
        shade*=1.-.91*bell(length((p-center)/r-vec2(.58,.32))*.68);
        vec3 q=vec3(p.x-center.x,-.64*r,p.y-center.y);
        float t=-dot(q,rd);
        vec3 d=q+t*rd;
        float w=r*r-dot(d,d);
        if(w>0. && t-sqrt(max(0.,w))<nearest){
            vec3 n=(d-sqrt(w)*rd)/r;
            if(n.y<-.64)continue;
            nearest=t-sqrt(w);
            float sky=smoothstep(-.73,.24,-n.y);
            float gleam=pow(max(0.,dot(n,normalize(vec3(-.44,.61,.66)))),38.);
            result=mix(vec3(.002,.012,.01),vec3(.074,.19,.12),sky)*smoothstep(-.67,-.18,n.y)
                  +vec3(7.,5.4,3.2)*gleam+.18*base;
        }
    }
    return nearest<100.?result:base*shade;
}
vec3 environment(vec3 o,vec3 v,float blur){
    if(v.y<-.0001){
        vec2 p=o.xz-o.y*v.xz/v.y;
        if(p.y> -1.38+.22*p.x+.034*sin(7.*p.x)){
            vec3 c=leaf(p);
            if(blur>.5 && p.y<1.7)c=mist(p,v,c);
            return c;
        }
    }
    return garden(o,v,blur);
}
vec3 photo(vec2 uv,vec2 lens){
    vec3 f=normalize(vec3(0,-.182,-1));
    vec3 ro=vec3(.04,.78,0)-f*7.;
    vec3 rd=normalize(5.25*f+vec3(uv.x,-f.z*uv.y,f.y*uv.y));
    vec3 offset=aperture*vec3(lens.x,-f.z*lens.y,f.y*lens.y);
    rd=normalize(rd*(7./dot(rd,f))-offset);
    ro+=offset;
    float t=4.;
    vec2 m;
    for(int i=0;i<72;i++){
        m=map(ro+t*rd);
        if(m.x<.00012 || t>10.)break;
        t+=m.x;
    }
    if(m.x>.0002 || t>10.)return environment(ro,rd,1.1);
    vec4 b=drops[int(m.y)];
    // Refine the spherical surface for the critical-angle rays at the silhouette.
    vec3 oc=ro-vec3(b.x,-b.w,b.y);
    float disc=b.z*b.z-dot(cross(oc,rd),cross(oc,rd));
    if(disc<0.)return environment(ro,rd,1.1);
    t=-dot(oc,rd)-sqrt(disc);
    vec3 p=ro+t*rd;
    vec3 n=normalize(oc+t*rd);
    if(DEBUG_MODE==2)return .5+.5*n;
    vec3 v=refract(rd,n,.75);
    float path=-2.*b.z*dot(v,n);
    vec3 exitP=p+path*v;
    vec3 tx;
    if(exitP.y<0.)tx=leaf(p.xz-p.y*v.xz/v.y);
    else{
        vec3 outN=normalize(n*b.z+path*v);
        tx=environment(exitP,refract(v,-outN,1./.75),.022);
    }
    float F=.021+.979*pow(clamp(1.+dot(n,rd),0.,1.),5.);
    vec3 water=mix(tx,environment(p,reflect(rd,n),.06),F);
    return water*(.24+.76*smoothstep(.025,.41,p.y/b.z));
}
void mainImage(out vec4 color,in vec2 fragCoord){
    phase=TAU_DROP*fract(iTime/3.);
    drops[0]=bead(vec2(-.22,0),.91,-.872+swing*sin(phase));
    drops[1]=bead(vec2(1.16,-.07),.37,-.8+.045*sin(phase-.6));
    drops[2]=bead(vec2(-1.63,-.26),.23,-.78+.045*sin(phase+.9));
    drops[3]=bead(vec2(1.91,-.35),.14,-.86+.045*sin(phase));
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 c=vec3(0);
    for(int i=0;i<samples;i++){
        float a=2.39996323*float(i);
        vec2 lens=vec2(cos(a),sin(a))*sqrt((float(i)+.5)/float(samples));
        vec2 j=(fract(vec2(.754877,.56984)*(float(i)+.5))-.5)*2./iResolution.y;
        vec2 xy=mat2(.996,.089,-.089,.996)*(uv+j);
        c+=tonemapAgXPunchy(photo(xy,lens)*1.28/(1.+.28*dot(uv,uv)));
    }
    color=vec4(linearToSrgb(c/float(samples))+ditherTPDF(fragCoord,0),1);
}
