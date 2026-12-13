// Rain break | Oxalis, at the forest edge
// @render time=1.2
const float WIND=.082;
const float EXPOSURE=1.25;
mat2 turn(float a){float c=cos(a),s=sin(a);return mat2(c,s,-s,c);}
float bell(float x){return exp(-x*x);}
float cover(float d,float w){return 1.-smoothstep(-w,w,d);}

// Two out-of-focus planes, punctuated by sun through gaps in the canopy.
vec3 grove(vec2 p,float t){
    vec2 q=p+.025*vec2(sin(t),cos(t));
    float f=fbm(q*1.38,3);
    float sun=bell(length((q-vec2(-1.38,.99))*vec2(.85,1.1)));
    vec3 c=mix(vec3(.002,.009,.013),vec3(.019,.094,.079),smoothstep(-.42,.46,f+.12*q.y));
    c+=vec3(.69,.52,.12)*sun*(.69+f);
    for(int i=0;i<64;i++){
        float j=float(i);
        vec2 h=hash22(vec2(j,7));
        vec2 z=q-(h-.5)*vec2(4.,2.6)-.016*sin(t+h*7.);
        float r=length(z)/(.018+.16*hash12(vec2(j,34)));
        c+=mix(vec3(.19,.45,.38),vec3(1.,.79,.35),sun+.18)*
            (.026+2.9*sun*sun+.064*h.y)*hash12(vec2(j,27))*
            (1.-smoothstep(.71,1.29,r)+.12*bell((r-.9)*9.));
    }
    for(int i=0;i<8;i++){
        float j=float(i);
        vec2 v=turn(j*2.4)*(q-vec2(1.31,-.97)+.045*sin(t+j));
        float d=sdHeart(v*vec2(1.25,1.04));
        c=mix(c,vec3(.005,.034,.027)*(.6+.4*sin(j)+.25*tanh(v.x*8.)),cover(d,.16)*.8);
    }
    return c;
}

// Growth coordinates. Secondary veins radiate from the midrib and curl into the margin.
float branch(vec2 p){
    float x=abs(p.x);
    return .19*sin(18.*p.y-9.*x)+8.5*((p.y-.29*x)/(1.+.75*x)-.22*x*x)+.135*gradientNoise(p*12.);
}
float heightAt(vec2 p,float fold,float v){
    float x=sqrt(p.x*p.x+.00016);
    return fold*x-.47*x*x+.15*p.y*p.y-.17*p.y+.094*p.x*p.y
        +.012*sin(13.*p.y+4.*p.x)*x+.0028*cos(6.283*v)*smoothstep(0.,.16,x)
        +.012*bell(p.x/.014);
}
vec3 tissue(vec2 p,float seed){
    float x=abs(p.x), v=branch(p);
    float w=fract(v+.5)-.5;
    float u=fract(27.*x+2.*w+.27*gradientNoise(p*31.)+.5)-.5;
    vec4 cells=voronoi(vec2(x*28.+.64*v,v*3.53)+.4*gradientNoise(p*31.),.89);
    float small=bell((cells.y-cells.x)*8.)+.45*bell(u*11.)*bell(w*2.7);
    float stain=hash12(cells.zw+seed)-.5;
    float f=fbm(p*9.+seed,4);
    float fleck=gradientNoise(p*105.);
    float stripe=bell((p.y-.61+.51*x-.064*f)*12.);
    vec3 pigment=mix(vec3(.034,.155,.035),vec3(.29,.47,.041),
        clamp(.21+.61*p.y+.58*f+.23*fleck+.4*stripe+.14*stain,0.,1.));
    pigment*=1.-.39*bell((p.y-.52+.51*x-.047*f)*18.);
    float vein=bell(w*(15.+20.*x))*(1.-smoothstep(.22,.62,x));
    return pigment*(1.+.47*vein+.235*small+.11*f)+vec3(.26,.25,.041)*
        (bell(p.x/(.004+.007*(1.-p.y)))+.31*vein);
}
void bead(inout vec3 nearest,vec2 q,vec2 center,float r){
    vec2 s=(q-center)/r;
    s*=1.+.059*gradientNoise(s*1.6+center*42.);
    if(dot(s,s)<dot(nearest.xy,nearest.xy))nearest=vec3(s,r);
}
vec3 blade(vec2 p,float d,float a,float k,float t,float aa){
    float fold=.59+.125*sin(t+.8*k)+.07*cos(2.*t+3.*k);
    vec2 e=vec2(.003,0.);
    float v=branch(p);
    float z=heightAt(p,fold,v);
    vec2 dx=p+e,dy=p+e.yx;
    vec2 slope=(vec2(heightAt(dx,fold,branch(dx)),heightAt(dy,fold,branch(dy)))-z)/e.x;
    vec2 support=turn(a)*vec2(fold*sign(p.x)-.94*p.x+.094*p.y,.30*p.y-.17+.094*p.x);
    slope+=.034*valueNoiseD(p*68.).yz+.022*valueNoiseD(p*144.).yz;
    vec3 n=normalize(vec3(-turn(a)*slope,1.));
    vec3 L=normalize(vec3(-.86,.65,.26));
    float lambert=dot(n,L);
    float sky=pow(max(0.,dot(n,normalize(L+vec3(0,0,1)))),19.);
    float margin=bell(d/.0065);
    float sun=smoothstep(-.62,.34,-(turn(a)*p).x+.24*sin(t+.8)+.26*gradientNoise(p*4.)+.06+.39*(turn(a)*p).y);
    float trans=.07+sun*(.68+.89*abs(lambert));
    vec3 irradiance=vec3(.11,.24,.31)*(.85+.5*n.y)+vec3(1.29,1.,.42)*trans;
    vec3 albedo=tissue(p,k);
    vec3 color=albedo*irradiance;
    color+=vec3(.75,.89,.86)*sky*(.037+.26*sun);
    color+=vec3(1.,.84,.18)*margin*(.065+.69*sun)*(1.+.62*gradientNoise(p*79.));
    color*=.15+.85*smoothstep(.015,.37,p.y);
    color*=.64+.36*smoothstep(.0,.19,abs(p.x)+.032*p.y);
    color+=vec3(.21,.085,.012)*bell((d+.006)/.007)*(.52+gradientNoise(p*39.));
    // Condensation lenses in material space, pinned to the blade.
    vec3 b=vec3(20.,20.,.01);
    if(k<.5){
        bead(b,p,vec2(.224,.746),.097);
        bead(b,p,vec2(.377,.669),.032);
        bead(b,p,vec2(-.328,.828),.044);
        bead(b,p,vec2(.163,.559),.019);
    }else if(k<1.5){
        bead(b,p,vec2(.19,.62),.062);
        bead(b,p,vec2(-.31,.79),.027);
    }else{
        bead(b,p,vec2(-.22,.73),.083);
        bead(b,p,vec2(-.32,.856),.025);
        bead(b,p,vec2(.16,.51),.037);
    }
    vec2 s=turn(a)*b.xy;
    float r=length(s);
    if(r<2.6){
        vec2 l=normalize(L.xy);
        color*=1.-.8*cover(length(s+.51*l)-1.04,.38);
        color+=albedo*1.35*bell(length(s+1.13*l)*5.);
        vec3 m=normalize(vec3(s,sqrt(max(.001,1.-r*r)))-.29*vec3(support,0.));
        vec3 refl=reflect(vec3(0.,0.,-1.),m);
        float fres=.025+.74*pow(1.-max(m.z,0.),4.);
        vec3 water=tissue(p-.58*b.xy*b.z,k)*irradiance*(.18+.71*smoothstep(-.3,.98,-dot(l,s)));
        water+=vec3(1.56,1.62,.47)*bell((r-.73)*9.)*bell(length(s+.63*l)*2.7);
        float canopy=smoothstep(-.31,.23,fbm(refl.xy*2.6+refl.z,2)+.22*refl.y);
        water+=fres*(.37+2.15*canopy)*mix(vec3(.032,.057,.012),vec3(1.1,1.6,1.7),smoothstep(-.06,.29,refl.y));
        water+=vec3(16.,12.,8.)*bell(length(refl-L)*7.)+vec3(.66,.67,.61)*canopy*bell(length(refl-L)*2.6);
        water*=.46+.54*cover(r-.88,.11);
        color=mix(color,water,cover(r-1.,aa/b.z));
    }
    return color;
}
vec3 scene(vec2 uv,float t){
    vec3 c=grove(uv,t);
    vec2 p=(uv-vec2(-.055+WIND*sin(t),-.061+.024*cos(t)))*vec2(.995,1.32);
    float aa=1.55/iResolution.y;
    float x=p.x+.09*p.y-.14*p.y*p.y+.065*p.y*sin(t);
    if(p.y<0.){
        float blur=.004+.024*p.y*p.y;
        vec3 petiole=vec3(.15,.18,.031)*(.39+bell((x+.016)/(.008+blur)))*(.25+.75*smoothstep(.0,.4,-p.y));
        c=mix(c,petiole,cover(abs(x)-.022,blur));
    }
    for(int i=0;i<3;i++){
        float k=float(i),a=.22+2.094395*k+.076*sin(t+.39*k);
        vec2 q=turn(-a)*p;
        q.x/=.96+.08*cos(t+k);
        q.y/=1.-.039*k;
        if(q.y<-.02||abs(q.x)>.72)continue;
        q.x+=.045*q.y*q.y*sin(4.*q.y+k+t)+.028*q.y*sin(8.*q.y+k);
        q.y+=q.x*(.12*sin(5.*q.x+k+.33*sin(t))+.043*sin(11.*q.y+k));
        float d=sdHeart(q)+smoothstep(.0,.18,q.y)*(.013*fbm(q*12.+k,3)+.003*gradientNoise(q*90.));
        if(d>aa)continue;
        c=mix(c,blade(q,d,a,k,t,aa),cover(d,aa));
    }
    // Swollen joint where the three midribs meet.
    vec2 joint=p*vec2(1.,.86);
    float radius=length(joint);
    c=mix(c,vec3(.23,.16,.016)*(.18+bell(length(joint-vec2(-.009,.009))/.012)),cover(radius-.019,aa));
    return c;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 offset=(vec2(i%2,i/2)-.5)*.5;
        vec2 uv=(2.*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        c+=.25*tonemapAgXPunchy(scene(uv,6.2831853*fract(iTime/3.))*EXPOSURE);
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.);
}
