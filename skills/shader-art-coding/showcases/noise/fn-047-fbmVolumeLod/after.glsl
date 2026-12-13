// Last breath • macro study of a spent match
// @render time=1.2
const vec2 HEAD=vec2(-.465,-.338);
const int SLICES=96;
const float DENSITY=.72;
float sqM(float x){return x*x;}
mat2 turnM(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}

vec3 bar(vec2 u){
    vec3 c=vec3(.004,.009,.013)+vec3(.028,.07,.085)*exp(-2.*length(u-vec2(-1.,.68)));
    for(int i=0;i<19;i++){
        vec3 seed=hash33(vec3(i,4,15));
        vec2 p=vec2(3.9,2.2)*(seed.xy-.5);
        float r=.038+.214*seed.z;
        float d=length(u-p)/r;
        float b=.44*(1.-smoothstep(.76,1.24,d))+.48*exp(-4.*d*d)+.21*exp(-45.*sqM(d-.88));
        c+=mix(vec3(.08,.27,.34),vec3(1.,.32,.065),smoothstep(-1.,.4,p.x))*b*(.006+.105*seed.z*seed.z)*smoothstep(.42,1.35,length(p));
    }
    return c;
}

// Distance between the nearest two grains shrinks at a fissure.
vec2 plates(vec2 p){
    vec2 d=vec2(8.);
    float tone=0.;
    for(int i=-1;i<=1;i++)for(int j=-1;j<=1;j++){
        vec2 id=floor(p)+vec2(i,j);
        vec3 s=hash33(vec3(id,7.));
        float r=length(id+.08+.84*s.xy-p);
        if(r<d.x){tone=s.z;d=vec2(r,d.x);}
        else d.y=min(d.y,r);
    }
    return vec2(d.y-d.x,tone);
}

// Orthographic relief. The head and the rounded split stick overlap at the collar.
vec3 matchLight(vec2 v,float t,float px,vec3 bg){
    vec2 p=turnM(-.34)*v;
    p.y-=.045*(cos(3.2*clamp(p.x,-.981748,0.))-1.);
    if(abs(p.y)>.30||p.x>.35)return bg;
    float x=p.x;
    float fiber=fbmVolumeLod(vec3(p*vec2(4.,75.),3.),6,75.*px);
    float chip=fbmVolumeLod(vec3(p*26.,4.),6,26.*px);
    float scar=fbmVolumeLod(vec3(p*8.,7.),8,8.*px);
    float burn=smoothstep(-1.08,-.71,x+.31*fiber+.19*scar);
    float r=.214+.068*scar+.039*chip-.048*smoothstep(.04,.24,-x);
    float end=x-clamp(x,-.185,.052);
    float cap=length(vec2(end,p.y))-r;
    float stick=abs(p.y)-.112+.018*burn+.012*fiber;
    float edge=min(cap,max(stick,x));
    if(edge>px)return bg;
    float head=smoothstep(-.012,.012,max(stick,x)-cap);
    float z=sqrt(max(.00001,r*r-end*end-p.y*p.y));
    float bevel=1.-smoothstep(-.022,0.,stick);
    vec3 woodN=normalize(vec3(0.,sign(p.y)*(1.-bevel)+.22*tanh(155.*(p.y-.054)),.14+.86*bevel));
    vec3 n=normalize(mix(woodN,normalize(vec3(end,p.y,z)),head));
    vec3 pos=vec3(p,mix(.09,z,head));
    float coarse=fbmVolumeLod(pos*11.,7,11.*px);
    float grit=fbmVolumeLod(pos*57.,5,57.*px);
    vec2 cells=plates((p+vec2(.039*chip,.051*coarse))*mix(vec2(7.,34.),vec2(13.,15.),head));
    float gap=1.-smoothstep(.004,.128,cells.x+.32*grit);
    float dust=fbmVolumeLod(vec3(p*86.,1.2),4,86.*px);
    float flake=smoothstep(.02,.27,cells.x);
    vec2 bump=vec2(chip+dust*.84,grit)*2.05+vec2(coarse,scar)*.86;
    n=normalize(n+vec3(mix(vec2(.035*chip,.46*fiber),bump,burn),0.));
    float key=max(0.,dot(n,normalize(vec3(-.52,.84,.17))));
    float rim=pow(max(0.,dot(n,normalize(vec3(.61,.78,-.13)))),3.);
    float pores=exp(3.2*grit+2.7*dust+1.5*chip)*(.12+.85*flake)*(.42+cells.y);
    float ash=smoothstep(.014,.34,coarse+.24*scar+.23*grit+.14*p.y);
    vec3 coal=mix(vec3(.019,.017,.016),vec3(.24,.235,.22),ash)*pores;
    float split=fbmVolumeLod(vec3(p*vec2(11.,149.),7.6),4,149.*px);
    vec3 wood=vec3(.55,.28,.115)*exp(2.7*fiber+.9*coarse+1.36*split+.62*dust);
    vec3 albedo=mix(wood,coal,burn);
    float ao=mix(.18+.82*smoothstep(0.,.16,cap),1.,head);
    vec3 c=albedo*ao*(vec3(.22,.21,.24)+vec3(1.17,1.69,2.12)*key+vec3(3.8,2.1,1.)*rim);
    float pulse=.088*sin(3.*t-9.*x)+.045*sin(7.*t+12.*p.y);
    float oxygen=fbmVolumeLod(pos*6.2+5.8,7,6.2*px);
    float heat=smoothstep(-.69,-.14,x+.24*scar)*clamp(.23-coarse*1.75+chip*.49+pulse+.74*p.y+1.54*oxygen+.46*x,0.,1.);
    float fire=heat*(.18+gap*1.58+.39*grit+.22*cells.y);
    c+=vec3(6.,.49*fire,.016*fire*fire)*fire*fire;
    c+=vec3(.28,.026,.001)*heat*pores;
    return mix(c,bg,smoothstep(-px,px,edge));
}

// Unwind a buoyant eddy before integrating a folded sheet along the optical axis.
vec3 vapor(vec2 v,float t,float px,vec3 c,float layer){
    vec2 q=v-vec2(.072,.151);

    // Two staggered upward translations exchange weight at zero visibility.
    float a=fract(t/6.2831853);
    float b=fract(a+.5);
    vec3 stream=vec3(q*3.2,2.7);
    float wind=mix(fbmVolumeLod(stream-vec3(0.,1.9*a,0.),3,3.2*px),
                   fbmVolumeLod(stream-vec3(0.,1.9*b,0.),3,3.2*px),.5+.5*cos(t));
    q+=smoothstep(.02,.9,q.y)*vec2(.23*wind,.149*wind);
    vec2 center=vec2(.55+.066*sin(t),.67+.041*cos(t));
    center+=layer*vec2(.055,.048);
    vec2 d=q-center;
    float spin=(3.82+.51*sin(t)-.85*layer)*exp(-11.*dot(d,d));
    q=center+turnM(spin)*d;
    vec2 counter=vec2(.17+.06*cos(t),.53+.054*sin(t));
    vec2 e=q-counter;
    q=counter+turnM(-1.94*exp(-36.*dot(e,e)))*e;
    float y=q.y;
    float w=.026+(.255+.084*layer)*max(y,0.);
    float x=q.x-.84*y*y-.071*y*sin(10.*y-2.*t);
    // Evaluate the pixel footprint through both eddies before any ray exits.
    vec3 bound=vec3(x,y,1.8*w);
    float pixel=max(px,max(length(dFdx(bound)),length(dFdy(bound))));
    if(abs(x)>3.8*w||y<=0.)return c;
    float dz=3.6*w/float(SLICES);
    float footprint=4.6*max(pixel,dz);
    float mass=0.;
    for(int i=0;i<SLICES;i++){
        float s=(float(i)+.5)*3.6/float(SLICES)-1.8;
        vec3 p=vec3(x,y,s*w);
        float f=fbmVolumeLod(4.6*p+vec3(.32*cos(t),.6*sin(t),3.),7,footprint);
        float phase=layer+9.*y-2.*t+2.6*s+1.6*f;
        float fold=.76*sin(phase)+.23*sin(2.4*s+14.*y-3.*t);
        float offset=x/w+2.35*f+fold;
        mass+=exp(-62.*offset*offset-1.45*s*s)*max(.1,1.+2.*f)*dz;
    }
    float opacity=1.-exp(-DENSITY*mix(.79,.37,layer)*mass*smoothstep(0.,.08,y)/(w*(.15+y)));
    return mix(c,vec3(.52,.78,1.03)+vec3(5.,.78,.04)*exp(-8.*y),opacity);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float t=6.2831853*fract(iTime/3.);
    float px=2./iResolution.y;
    vec2 v=uv-HEAD;
    vec3 bg=bar(uv);
    vec3 c=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 sub=vec2(i%2,i/2)-.5;
        c+=.25*matchLight(v+sub*.5*px,t,.5*px,bg);
    }
    c+=vec3(.109,.016,.001)*exp(-5.*length(v-vec2(.086,.093)))*(1.+.17*sin(3.*t));
    c+=vec3(.19,.024,.001)*exp(-16.*length(v-vec2(.102,.125)))*(1.+.23*sin(3.*t));
    c=vapor(v,t,px,c,1.);
    c=vapor(v,t,px,c,0.);
    c*=1.52*exp(-.32*dot(uv,uv));
    fragColor=vec4(linearToSrgb(tonemapAgX(c))+.009*(hash12(floor(fragCoord))-.5),1.);
}
