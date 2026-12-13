// R8 layout 16 x 13. Row 0 reserved. Each hex digit stores R/17, LSB first.
const uint rows[26] = uint[26](
 0u,0u,
 0u,0x000ff000u,
 0u,0x00eeee00u,
 0x00066000u,0x00dddd00u,
 0x00666600u,0x0abbbba0u,
 0x05555550u,0x08999980u,
 0x34444443u,0x67888876u,
 0x000ff000u,0u,
 0x00eeee00u,0u,
 0x00dddd00u,0x00066000u,
 0x0abbbba0u,0x00666600u,
 0x08999980u,0x05555550u,
 0x67888876u,0x34444443u);
const ivec3 dims = ivec3(8,6,4);
float boundAt(ivec3 b) {
    if(all(equal(textureSize(iChannel0,0),ivec2(16,13))))
        return brickMajorantFetch(iChannel0,b,dims,2,1);
    ivec2 q=atlasCoord3D(b,dims,2)+ivec2(0,1);
    return float((rows[q.y*2+q.x/8] >> uint(4*(q.x%8))) & 15u)/15.0;
}
// Vespers • @render time=1.2
const vec2 origin=vec2(-.31,-.36);
const float radius=.192;
const float wind=.47;
const float smokeLight=1.35;

vec3 sanctuary(vec2 p,float a){
    vec3 c=vec3(.0016,.0033,.006);
    vec2 q=p-vec2(.57,.75);
    c+=vec3(.032,.103,.132)*exp(-1.45*dot(q,q));
    c*=.64+.36*cos(6.*p.x-1.32*p.y+.3*sin(8.*p.x));
    for(int i=0;i<24;i++){
        vec2 r=hash22(vec2(i,7));
        float side=i<13?-1.:1.;
        vec2 d=p-vec2(side*(1.04+.87*r.x),-.58+1.55*r.y);
        float b=.06+.167*hash12(vec2(i,4));
        float l=length(d*vec2(1.16,1.)) / b;
        float flame=.84+.16*sin(a*2.+r.y*52.+sin(a));
        c+=vec3(1.,.37,.093)*flame*pow(r.y,3.)*(.11*exp(-l*l*.24)+
           (.23+.13*l*l)*(1.-smoothstep(.79,1.14,l)));
    }
    return c;
}

// The atlas lives in a frame following the plume. Horizontal bending
// translates an entire depth ray, leaving its z distances unchanged.
vec3 plume(vec2 uv,float a,vec3 bg){
    float h=uv.y-origin.y-.155;
    if(h<=0. || h>=1.5)return bg;
    float wave=7.6*h-a;
    float x=uv.x-origin.x+.052-wind*h*h-h*(.115*sin(wave)+.023*sin(15.*h-2.*a));
    float width=.045+.432*h;
    if(abs(x)>=width)return bg;
    vec3 ro=vec3(x,h,-.4),rd=vec3(0,0,1);
    ivec3 b,dir;
    vec3 next,delta;
    brickDdaInit(ro,rd,0.,vec3(-.8,0,-.4),vec3(.8,1.5,.4),dims,b,dir,next,delta);
    vec2 flow=vec2(x/width,wave);
    vec2 loop=vec2(cos(a),sin(a));
    float n=fbm(vec2(x,h)*vec2(6.,4.)+.39*loop,5);
    float f=fbm(vec2(x,h)*vec2(14.,7.)+.25*loop.yx,4);
    vec2 v=vec2(flow.x-.24*sin(wave),sin(wave-.83)*.61);
    float spin=3.82*smoothstep(.14,.68,h)*exp(-6.*dot(v,v));
    float u=flow.x+.17*n+.056*f+dot(v,vec2(cos(spin)-1.,sin(spin)));
    float depth=.045+.23*h;
    float veil=1.-smoothstep(.58,1.,abs(flow.x));
    float tau=0., t=0.;
    for(int j=0;j<4;j++){
        float m=boundAt(b);
        if(m>0.){
            int count=int(floor(36.*m+.5))+34;
            float dt=(next.z-t)/float(count);
            for(int k=0;k<70;k++){
                if(k>=count)break;
                float z=(t+(float(k)+.5)*dt-.4)/depth;
                float s=u+.32*sin(wave+z*2.+n)+.14*sin(z*4.2-wave+f);
                float edge=1.-smoothstep(.6,1.,abs(z));
                // Taper the outer depth slabs before their narrower x support ends.
                float limit=.20+.20*smoothstep(.75,1.,h);
                edge*=1.-smoothstep(.155,.20,abs(z)*depth)*smoothstep(limit-.08,limit,abs(x));
                float sheet=.09*exp(-10.*s*s)+.63*exp(-490.*s*s)
                          +.28*exp(-410.*(s-.18)*(s-.18));
                // Continuous density cap within each precomputed bound.
                float fall=exp(-.91*h)*(1.-.56*z*z);
                tau+=dt*min(m,edge*sheet*fall*veil);
            }
        }
        t=next.z;
        brickDdaStep(b,dir,next,delta);
    }
    vec3 light=vec3(.44,.76,1.)*smokeLight+vec3(5.,.66,.066)*exp(-11.*h);
    return mix(bg,light,1.-exp(-tau*1.95/depth));
}

// Distances to the two nearest fracture nuclei, with cell-specific height.
vec2 fault(vec2 p){
    vec2 id=floor(p);
    float d=8.,e=8.,seed=0.;
    for(int i=-1;i<=1;i++)for(int j=-1;j<=1;j++){
        vec2 cell=id+vec2(i,j);
        vec2 r=hash22(cell);
        vec2 q=cell-p+.13+.74*r;
        float l=dot(q,q);
        if(l<d){e=d;d=l;seed=r.x;}else e=min(l,e);
    }
    return vec2(sqrt(e)-sqrt(d),seed);
}

vec3 bark(vec2 p,float a,vec3 c){
    float ash=smoothstep(.018,.135,p.x);
    float lump=fbm(p*19.,4);
    float rad=radius+.006*lump+ash*(.031*lump+.008*sin(25.*p.x)-.013);
    float y=clamp(p.y/rad,-1.,1.);
    float z=sqrt(max(0.,1.-y*y));
    float end=p.x-.48-.054*z-.037*lump+.007*y+.058*y*y;
    float dist=max(end,abs(p.y)-rad);
    float blur=.0016;
    vec2 q=vec2(p.x,asin(y)*radius);
    vec2 w=q+.014*vec2(fbm(q*27.,4),fbm(q*33.+7.,4));
    float grain=fbm(q*vec2(50,106),4);
    float powder=valueNoise(q*317.);
    vec2 plate=fault(w*vec2(16.,10.));
    vec2 chips=fault(w*vec2(42.,35.));
    float burned=smoothstep(-.175,-.024,p.x+.03*lump);
    float crack=1.-smoothstep(.008,.094,plate.x+.045*grain);
    float seam=1.-smoothstep(.0,.084,chips.x);
    float ridges=sin(178.*w.x+3.*grain);
    float front=w.x+.076*fbm(q*12.,4)+.025*grain+.033*(plate.y-.5);
    float charred=smoothstep(-.21,-.075,front);
    float crust=smoothstep(.015,.14,front+.046*(plate.y-.5));
    crack*=burned;
    seam*=burned;
    float h=.004*grain+.0018*powder+.006*plate.y*burned-.009*crack-.002*seam+.002*ridges*ash;
    vec2 slope=vec2(dFdx(h),dFdy(h))*iResolution.y*.5;
    vec3 normal=normalize(vec3(-.316*y,.949*y,z)-vec3(slope*.48,0));
    float key=max(0.,dot(normal,vec3(.26,.87,.42)));
    float rim=pow(1.-z,2.)*max(0.,y);
    float cavity=(1.-.84*crack)*(1.-.55*seam);
    float fleck=clamp(.53+.43*grain+.42*powder,0.,1.);
    vec3 wood=vec3(.16,.058,.019)*(.35+fleck)*(.50+valueNoise(q*vec2(23.,194.)));
    vec3 base=mix(wood,vec3(.017,.013,.012),charred);
    base=mix(base,vec3(.58,.55,.50)*(.31+.87*plate.y+.19*ridges),crust);
    vec3 surface=base*cavity*(vec3(.047,.062,.076)+vec3(.68,.87,1.04)*(key*smoothstep(-.95,.13,y)+rim*2.2))*fleck;
    float breath=.67+.33*sin(a-15.*q.y+2.*lump);
    float fire=exp(-abs(front)*16.)*(.09+crack*(1.25+2.6*powder)+seam+.43*powder+.62*max(0.,grain));
    float T=fire*(.53+breath);
    surface+=vec3(3.7*T,.54*T*T,.037*T*T*T);
    surface+=vec3(.46,.054,.004)*exp(-abs(front)*10.)*breath;
    surface*=1.-.65*smoothstep(-.025,.003,end);
    return mix(c,surface,1.-smoothstep(-blur,blur,dist));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float a=6.2831853*fract(iTime/3.);
    vec2 r=uv-origin;
    vec2 p=mat2(.9486833,-.3162278,.3162278,.9486833)*r;
    vec3 c=plume(uv,a,sanctuary(uv,a));
    // Fixed aperture samples. Keep derivatives in uniform control flow.
    vec3 sum=vec3(0.);
    float coc=.032*smoothstep(.19,1.32,-p.x)+.003*smoothstep(.28,.62,p.x);
    for(int i=0;i<12;i++){
        float phi=2.399963*float(i);
        vec2 lens=vec2(cos(phi),sin(phi))*sqrt((float(i)+.5)/12.);
        sum+=bark(p+lens*(coc+1.35/iResolution.y),a,c);
    }
    c=sum/12.;
    c+=vec3(.29,.028,.002)*(.85+.15*sin(a))*exp(-6.*length(p*vec2(1.4,1.)));
    c*=1.22/(1.+.27*dot(uv,uv));
    fragColor=vec4(linearToSrgb(c/(1.+c)),1);
}
