// The moult | overhead, XZ projected onto the image
// @render time=0.25
// Set tilt to zero to isolate the normal response without freezing the blades.
const float tilt = 3.6;
const float sweep = 0.101;
const int samplesF = 32;
float phase;
float sqrF(float x){return x*x;}
float fall(float a,float b,float x){return 1.0-smoothstep(a,b,x);}
vec2 localF(vec2 p){
    float a = 0.245+sweep*sin(phase);
    vec2 q = mat2(cos(a),-sin(a),sin(a),cos(a))*(p+vec2(1.36,0.39));
    q.x-=1.36;
    q.y-=0.12*(q.x*q.x-1.85)+0.027*(q.x+1.36)*sin(phase-1.8*q.x);
    return q;
}
float envelope(vec2 q){
    float s=clamp((q.x+1.22)/2.64,0.0,1.0);
    return (0.19+0.39*s)*sqrt(max(0.0,4.0*s*(1.0-s)))+0.11*exp(-5.0*sqrF(q.x-0.71));
}
float edgeF(vec2 q){
    return max(abs(q.y)-envelope(q),max(q.x-1.42,-1.22-q.x));
}
vec3 fieldF(vec2 p){
    vec2 q=localF(p);
    float w=fall(-0.08,0.35,edgeF(q));
    vec2 wind=vec2(0.11+0.07*sin(4.0*p.y-phase),0.085*cos(3.2*p.x-phase));
    float angle=0.245+sweep*sin(phase);
    vec2 tangent=vec2(cos(angle),sin(angle));
    float travel=(q.x+1.36)*(1.45*sweep*cos(phase)+0.04*cos(phase-1.8*q.x));
    vec2 push=0.16*q.x*tangent+(0.37*clamp(q.y*12.0,-1.0,1.0)+travel)*vec2(-tangent.y,tangent.x);
    return vec3(wind+w*push,w);
}
// Soft window of sun through an overhanging canopy
float windowF(vec2 p){
    return 0.09+1.2*smoothstep(0.26,0.73,valueNoise(p*1.85+3.0)+0.17*valueNoise(p*6.0)-0.14)
           +0.85*exp(-2.9*dot(p-vec2(0.67,0.36),p-vec2(0.67,0.36)));
}
vec3 meadowF(vec2 p,float px){
    vec3 f=fieldF(p);
    vec3 n=foliageCoverNormal(vec3(0,1,0),f.xy,f.z,tilt);
    vec3 sun=normalize(vec3(-0.65,0.48,0.67));
    float light=max(dot(sun,n),0.0);
    float patchF=valueNoise(p*3.0)*0.66+valueNoise(p*9.0)*0.34;
    vec3 base=mix(vec3(0.009,0.066,0.046),vec3(0.19,0.26,0.026),patchF*patchF);
    vec3 c=base*(0.09+valueNoise(p*100.0)*0.45);
    float size=0.083;
    vec3 dew=vec3(0.0);
    float wet=0.0;
    vec2 cell=floor(p/size);
    float blur=px+0.009*smoothstep(0.26,0.97,abs(p.y-0.14*p.x));
    for(int j=1;j>=-1;j--)for(int i=-1;i<=1;i++){
        vec2 id=cell+vec2(i,j);
        for(int k=0;k<10;k++){
            vec2 h=hash22(id+vec2(33*k,47*k)+19.0);
            vec2 rnd=hash22(id+vec2(43*k,29*k)-13.0);
            vec2 root=(id+0.85*rnd+0.075)*size;
            vec3 bend=fieldF(root);
            // Project a blade in XZ with elevation decreasing under load.
            float height=(0.023+0.036*h.y)*(1.0-0.6*bend.z);
            vec3 tip=vec3((h.x-0.5)*0.084,height,(h.y-0.5)*0.062);
            tip.xz+=0.044*bend.xy;
            vec2 v=tip.xz+vec2(0.005,0.34*tip.y);
            vec2 r=p-root;
            float len=max(0.001,length(v));
            float u=clamp(dot(r,v)/(len*len),0.0,1.0);
            float across=dot(r,vec2(-v.y,v.x))/len-0.08*(h.x-0.5)*u*(1.0-u);
            float d=length(vec2(across,dot(r,v)/len-u*len));
            float width=(0.003+0.005*rnd.x)*(1.0-u*u);
            float fold=0.6+0.68*smoothstep(-blur,blur,across);
            vec3 b=mix(base,vec3(0.46,0.27,0.045),smoothstep(0.965,1.0,rnd.y));
            b*=fold*(0.13+u*1.9)*(0.25+1.75*h.y*h.y);
            b+=vec3(0.49,0.58,0.22)*smoothstep(0.68,1.0,u)*pow(h.x,6.0);
            // Rare beads ride the bent blade. A dark meniscus surrounds
            // a focused underside and an upper reflection of the canopy.
            if(h.x>0.989 && h.y>0.45){
                float radius=0.005+0.013*rnd.y;
                vec2 pos=0.77*v+vec2(-v.y,v.x)/len*0.08*(h.x-0.5)*0.1771;
                vec2 z=(r-pos)/radius;
                float dist=length(z);
                float fuzz=blur/radius;
                float cover=fall(1.0-fuzz,1.0+fuzz,dist)*min(1.0,0.72/fuzz);
                float glint=exp(-dot(z+vec2(0.36,-0.43),z+vec2(0.36,-0.43))/(0.038+fuzz*fuzz));
                float caustic=exp(-8.0*dot(z-vec2(0.34,-0.46),z-vec2(0.34,-0.46)));
                vec3 drop=base*(0.12+5.0*caustic)+vec3(0.045,0.085,0.1)*smoothstep(-0.1,0.5,z.y);
                drop+=vec3(2.5,2.45,2.1)*glint/(1.0+9.0*fuzz*fuzz);
                dew=mix(dew,drop,cover);
                wet=max(wet,cover);
            }
            c=mix(c,b,fall(width-blur,width+blur,d)*min(1.0,width/blur));
        }
    }
    vec2 q=localF(p);
    float edge=edgeF(q);
    float shadow=edgeF(localF(p+vec2(-0.067,0.081)));
    float shade=0.22+0.78*smoothstep(-0.12,0.095,shadow+0.055*valueNoise(p*33.0));
    float ao=0.56+0.44*smoothstep(-0.085,0.12,edge);
    ao*=0.36+0.64*smoothstep(0.0,0.05,length(vec2(min(q.x+1.41,0.0),q.y+0.012)));
    c=c*(1.0-wet)+dew;
    return c*(vec3(0.15,0.28,0.42)+light*vec3(3.1,2.55,1.15)*shade*windowF(p))*ao;
}
vec3 plumeF(vec3 c,vec2 q,float px){
    float x=q.x,y=abs(q.y);
    if(y>0.81 || abs(x)>1.49)return c;
    // Parabolic barb paths, bundled near the rachis
    float s=x-0.16*y-1.85*y*y-0.38*y*(1.0-smoothstep(-0.7,0.48,x));
    float side=smoothstep(0.0,0.21,y)*sign(q.y);
    float flutter=sin(phase-3.3*x+side);
    float split=valueNoise(vec2(10.0*s+side,3.0*y+0.09*flutter));
    float a=s*71.0+1.35*(split-0.5)+0.27*sin(64.0*s-9.0*y+side)
          +0.15*sin(112.0*s+16.0*y+side)+0.64*y*flutter;
    float band=valueNoise(vec2(s*8.5,side));
    float seed=hash12(vec2(floor(a),0.0));
    float line=fract(a);
    float outer=smoothstep(0.35,0.63,length(vec2(x-0.69,y)));
    float cut=edgeF(q)+(band-0.51)*0.21+0.127*(seed-0.55)+outer*(0.065*sin(21.0*s+side)+0.035*flutter*y);
    cut=max(cut,max(-1.26-x,x-1.46));
    cut=max(cut,0.14*(0.38-split)*outer-0.014-0.065*(1.0-outer)-0.09*fall(0.0,0.18,y));
    float thickness=mix(0.49,0.082+0.18*seed,outer*smoothstep(0.0,0.115,y));
    thickness*=fall(-0.055,0.018,cut);
    float fringe=clamp(px*220.0*(1.0+2.7*y),0.045,0.46);
    float m=fall(thickness-fringe,thickness+fringe,abs(line-0.5));
    m=mix(m,2.0*thickness,smoothstep(0.22,0.46,fringe))*fall(0.0,0.018,cut);
    float ridge=0.69+0.22*sin(6.28318*(line-0.18))+0.17*seed;
    float eye=length(vec2((x-0.72)*0.82,y*(1.0+0.24*(x-0.72))))+0.023*(seed-0.5)+0.014*sin(14.0*q.y+3.0*x);
    float notch=0.13*exp(-194.0*y*y)*fall(0.55,0.72,x);
    float pupil=length(vec2((x-0.73)*0.77,y))+notch+0.015*seed;
    vec3 ink=mix(vec3(0.018,0.09,0.036),vec3(0.12,0.32,0.053),band);
    ink=mix(ink,vec3(0.009,0.30,0.21),fall(0.403,0.49,eye));
    ink=mix(ink,vec3(0.33,0.095,0.016),fall(0.36,0.402,eye));
    ink=mix(ink,vec3(0.78,0.45,0.061),fall(0.32,0.35,eye));
    ink=mix(ink,vec3(0.002,0.039,0.055),fall(0.287,0.31,eye));
    ink=mix(ink,vec3(0.005,0.49,0.54),fall(0.262,0.286,eye));
    ink=mix(ink,vec3(0.009,0.065,0.39),fall(0.173,0.24,pupil));
    ink=mix(ink,vec3(0.0007,0.001,0.008),fall(0.141,0.16,pupil));
    // Structural color shifts with a rolling transverse fold.
    float rib=valueNoise(vec2(floor(a),y*28.0));
    float wave=sin(9.0*x+phase+side*0.45);
    ink=mix(ink,ink.brg,0.11*(0.5+0.5*wave));
    float arch=q.y-0.18+0.103*sin(4.0*x+phase)+0.055*(band-0.5)+0.023*wave+0.021*(rib-0.5);
    float sheen=exp(-50.0*arch*arch)+0.46*exp(-110.0*sqrF(arch+0.43));
    vec3 barb=ink*(0.17+seed*0.61+sheen*2.7)*(0.48+band)*ridge;
    barb+=sqrt(ink)*sheen*pow(max(0.0,ridge),8.0)*0.25;
    barb*=0.32+1.14*rib;
    barb+=vec3(1.5,1.18,0.47)*exp(-420.0*arch*arch)*smoothstep(0.63,0.95,rib)*seed*fall(0.31,0.34,abs(eye-0.36))*smoothstep(0.17,0.31,eye);
    c=mix(c,barb,m);
    float rad=0.013*clamp((0.61-x)/1.9,0.0,1.0);
    float d=length(vec2(min(0.0,x+1.41),y));
    float quill=fall(rad-px,rad+px,d)*fall(0.11,0.55,x);
    float h=q.y/max(rad,0.001);
    vec3 bone=mix(vec3(0.84,0.53,0.24),vec3(0.16,0.092,0.033),smoothstep(-1.33,0.37,x));
    return mix(c,bone*(0.16+exp(-3.0*sqrF(h-0.39))+1.5*exp(-62.0*sqrF(h-0.58))),quill);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.0);
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float px=2.0/iResolution.y;
    vec3 turf=meadowF(p,px*0.58);
    vec3 c=vec3(0);
    for(int k=0;k<samplesF;k++){
        // Fixed low-discrepancy subpixels keep the fine gaps stable in motion.
        vec2 off=fract((float(k)+0.5)*vec2(1.0,13.0)/float(samplesF))-0.5;
        c+=plumeF(turf,localF(p+px*off),px*0.11);
    }
    c*=1.24/(float(samplesF)*(1.0+0.27*dot(p,p)));
    fragColor=vec4(linearToSrgb(tonemapAgX(c)),1);
}
