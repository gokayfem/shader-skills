// ECHO / type foundry
// @render time=1.2
#define DEBUG_MODE 0 // 2 normals, 4 brick transitions
#define AA 4 // square root of camera samples per pixel
const vec3 pitch=vec3(1,1.32,.5);
const ivec3 dims=ivec3(24,19,10);
const vec3 low=vec3(-12,-12.54,-2);
const float travel=.45;
const float aperture=.020;
float phase;
int transitions;

float glyph(vec2 p,int k){
    vec2 a=abs(p);
    float ring=abs(length(vec2(p.x,max(a.y-.15,0.0)))-.28)-.077;
    float stem=sdBox(vec2(a.x-.268,p.y),vec2(.074,.486));
    float bar=sdBox(p,vec2(.29,.069));
    float ends=sdBox(vec2(p.x,a.y-.417),vec2(.336,.069));
    float serif=sdBox(vec2(a.x-.266,a.y-.455),vec2(.134,.031));
    if(k==0){
        float tip=sdBox(vec2(p.x-.301,a.y-.38),vec2(.035,.07));
        return min(tip,min(min(ends,sdBox(p+vec2(.055,0),vec2(.255,.059))),max(stem,p.x)));
    }
    if(k==1)return max(ring,min(p.x-.12,.128-a.y));
    if(k==2)return min(serif,min(stem,bar));
    if(k==3)return ring;
    if(k==4)return min(sdBox(p,vec2(.073,.44)),ends);
    if(k==5)return min(stem,sdBox(vec2(p.x+.53*p.y,p.y),vec2(.076,.486)));
    if(k==6)return min(max(stem,p.x),max(ends,p.y));
    if(k==7)return min(sdBox(p,vec2(.078,.48)),max(ends,-p.y));
    if(k==8)return min(bar,abs(length(vec2(p.x,p.y*.98))-.275)-.069);
    return min(ends,sdBox(vec2(p.x-.59*p.y,p.y),vec2(.08,.45)));
}
// One moving sort can occupy several vertical bricks.
vec4 sortData(ivec2 cell){
    vec2 id=vec2(cell)-vec2(10,9);
    float seed=hash12(vec2(cell));
    bool hero=id.y==0. && id.x>=0. && id.x<4.;
    float w=phase-1.18*id.x-.52*abs(id.y);
    float lift=pow(.5+.5*cos(w),4.);
    float h=hero?.29+travel*lift:-.18+.21*seed+.13*lift;
    return vec4(h,hero?id.x:floor(10.*seed),hero?1.:0.,seed);
}
vec2 metal(vec3 q,vec4 s){
    float body=sdBox(q+vec3(0,0,1.5),vec3(.452,.61,1.465))-.030;
    // Foundry nick on the near wall, cut across the shank.
    body=max(body,.039-length(q.yz+vec2(.643,.235)));
    float letter=glyph(q.xy,int(s.y));
    vec2 v=vec2(letter+.019+min(q.z-.109,0.)*.19,abs(q.z-.070)-.069);
    float face=length(max(v,0.))+min(max(v.x,v.y),0.)-.021;
    return vec2(min(body,face),float(face<body));
}
bool trace(vec3 ro,vec3 rd,out vec3 q,out vec4 s,out float t,out float visibility){
    ivec3 brick,stepDir;
    vec3 tNext,tDelta;
    brickDdaInit(ro,rd,0.,low,low+pitch*vec3(dims),dims,brick,stepDir,tNext,tDelta);
    transitions=0; t=0.; visibility=1.;
    for(int i=0;i<32 && brickInBounds(brick,dims);i++){
        // Each interval is half open. Corner ties can give an empty interval.
        float stop=brickDdaNextT(tNext);
        s=sortData(brick.xy);
        vec3 base=vec3(low.xy+pitch.xy*(vec2(brick.xy)+.5),s.x);
        if(low.z+float(brick.z)*pitch.z<s.x+.161){
            for(int j=0;j<56 && t<stop;j++){
                q=ro+rd*t-base;
                float d=metal(q,s).x;
                if(d<.00035)return true;
                visibility=min(visibility,8.*d/max(.001,t));
                t+=.80*d; // bound the sloping stems and flared bases
            }
        }
        t=stop;
        transitions++;
        brickDdaStep(brick,stepDir,tNext,tDelta);
    }
    return false;
}
vec3 photo(vec2 uv,vec2 lens){
    vec3 rd=normalize(vec3(-.255,.81,-1));
    vec3 right=normalize(cross(rd,vec3(0,0,1)));
    vec3 ro=3.05*(uv.x*right+uv.y*cross(right,rd))*.52+vec3(0,0,.43);
    rd=normalize(rd+.065*(ro-vec3(0,0,.43)));
    // Tilt the focus plane toward the line of type.
    ro+=rd*(.61-ro.z)*.76/rd.z;
    rd=normalize(rd+aperture*(lens.x*right+lens.y*cross(right,rd)));
    ro-=rd*(2.9-ro.z)/(-rd.z);
    vec3 q;vec4 s;float t,vis;
    if(!trace(ro,rd,q,s,t,vis))return vec3(.003);
    if(DEBUG_MODE==4)return vec3(.015,.08,.19)*float(transitions);
    vec3 p=ro+t*rd;
    vec2 e=vec2(.0006,0);
    vec3 n=normalize(vec3(metal(q+e.xyy,s).x-metal(q-e.xyy,s).x,
      metal(q+e.yxy,s).x-metal(q-e.yxy,s).x,metal(q+e.yyx,s).x-metal(q-e.yyx,s).x));
    float face=metal(q,s).y;
    vec3 light=normalize(vec3(-.91,.56,1)+vec3(.11*lens,0.));
    vec3 tmp;vec4 data;float len,sh;
    if(trace(p+n*.002,light,tmp,data,len,sh))sh=0.;
    float ao=clamp(metal(q+.085*n,s).x*11.,.1,1.);
    float top=max(n.z,0.);
    float polish=face*smoothstep(.108,.144,q.z);
    vec2 st=q.xy+q.z*vec2(.24,.47)+s.w*15.;
    vec2 cut=mix(vec2(q.x+q.y,q.z),q.xy,smoothstep(.3,.9,top))+s.w*13.;
    cut.y+=cut.x*(s.w-.5)*.35;
    float grain=valueNoise(cut*vec2(13,181));
    float patina=fbm(st*6.,5);
    float fleck=valueNoise(st*150.);
    float stain=smoothstep(.16,.49,patina+.23*(fleck-.5));
    float pits=smoothstep(.78,.98,fleck);
    vec2 bump=valueNoiseD(st*68.).yz*.013+vec2(.008,.079)*(grain-.5);
    bump+=.055*valueNoiseD(st*5.).yz+.038*pits;
    vec3 r=reflect(rd,normalize(n+vec3(bump,0.)));
    vec3 tint=mix(vec3(.36,.49,.60)*(.65+.48*s.w),vec3(1,.49,.135),s.z);
    float att=mix(.24,1.,s.z)*ao;
    float shine=mix(.053,1.,polish)*mix(.48,1.,s.z);
    float score=smoothstep(.79,.96,valueNoise(cut*vec2(5.,196.)));
    float scuff=smoothstep(.78,.93,valueNoise(vec2(st.x+st.y*.65,st.y-st.x*.65)*vec2(4.,158.)));
    float finish=(1.-.58*score)*(1.-.52*scuff)*(1.-.76*stain)*(1.-.69*pits)*(.69+.62*grain);
    vec3 base=tint*finish;
    // Rectangular skylights and low edge cards reflected in the platen.
    vec3 w=p+r*(3.4-p.z)/max(.15,r.z);
    float panel=1.-smoothstep(.14,1.04,abs(w.x+.35*w.y+.54));
    float rim=1.-smoothstep(.14,.88,abs(w.x+.37*w.y-2.65));
    vec3 env=vec3(.13,.17,.24)+vec3(6.7,6.4,5.65)*panel+vec3(4.7,5.,5.7)*rim;
    env*=smoothstep(.03,.55,r.z);
    env+=vec3(3.,2.6,2.)*smoothstep(.63,.98,-r.x)*smoothstep(-.2,.2,r.z);
    env+=vec3(1.8,2.,2.6)*smoothstep(.72,.99,r.x)*smoothstep(-.2,.2,r.z);
    // Long white edge reflection along the rolled shoulders.
    env+=vec3(6.,5.8,5.)*exp(-90.*(r.z-.29)*(r.z-.29));
    float key=sh*max(dot(n,light),0.);
    float edge=pow(max(0.,1.-abs(dot(rd,n))),3.);
    vec3 col=base*(att*(.028+.049*top)+(.11+.08*s.z+.15*polish)*key);
    col+=mix(base,vec3(1),.32)*edge*ao*(.18+1.2*sh);
    col+=base*env*att*shine*(.38+.62*sh);
    col+=mix(tint,vec3(1.),.4)*pow(max(dot(r,light),0.),35.)*sh*5.;
    col+=tint*finish*.014*exp(min(0.,q.z*4.));
    if(DEBUG_MODE==2)return .5+.5*n;
    return col*exp(-.29*dot(uv,uv));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*(fract(iTime/3.)-.18);
    vec3 c=vec3(0);
    for(int j=0;j<AA;j++)for(int i=0;i<AA;i++){
        vec2 uv=(2.*(fragCoord+(vec2(i,j)+.5)/float(AA)-.5)-iResolution.xy)/iResolution.y;
        vec2 lens=fract(vec2(.75487767,.56984029)*float(i+AA*j)+hash22(fragCoord));
        c+=tonemapAgXPunchy(photo(uv,2.*lens-1.));
    }
    fragColor=vec4(linearToSrgb(c/float(AA*AA))+ditherTPDF(fragCoord,0),1);
}
