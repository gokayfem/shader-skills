// Last light • Physalis
#define DEBUG_MODE 0 // 2 normals, 4 steps, 5 membrane opacity
const int refinements=8;
const float wind=.106;
const float pitch=.022;
const float wall=.007;
float phase;
vec3 localPoint(vec3 p){
    p.y-=.61;
    float a=-.31+wind*sin(phase)+.019*sin(2.*phase+.6);
    p.xy=mat2(cos(a),sin(a),-sin(a),cos(a))*p.xy;
    p.y+=.61;
    float b=.08+.145*cos(phase-.45);
    p.xz=mat2(cos(b),sin(b),-sin(b),cos(b))*p.xz;
    return p;
}
// Evaluate a virtual 3D grid in a deformed coordinate frame.
// Each vector holds the four distances in one xy slab.
float sampledBall(vec3 q){
    vec3 u=q/pitch, a=floor(u)*pitch, b=a+pitch, f=fract(u);
    vec4 s=vec4(a.x,b.x,a.x,b.x), t=vec4(a.yy,b.yy);
    vec4 r=s*s+t*t;
    vec4 d=mix(sqrt(r+a.z*a.z),sqrt(r+b.z*b.z),f.z);
    vec2 e=mix(d.xy,d.zw,f.y);
    return mix(e.x,e.y,f.x)-.62;
}
float longitude(vec3 p){
    return atan(p.z,p.x+1e-7)+.23*p.y+.058*sin(p.y*6.+p.x*4.);
}
float skin(vec3 p){
    float u=(p.y+.155)/.815;
    float a=longitude(p);
    float lobe=cos(5.*a);
    float fold=1.+.052*lobe+.038*cos(10.*a)+.016*cos(20.*a)+.02*sin(3.*a);
    float w=max(.24,.85+.48*u)*fold;
    return sampledBall(vec3(p.xz/w,.62*u))*min(w,1.);
}
vec2 map(vec3 p){
    p=localPoint(p);
    float d=abs(skin(p))-wall;
    // Normalize the compressed field near the zero set. The narrow-band
    // step cap still keeps a single advance below the membrane thickness.
    d*=mix(1.82,1.,smoothstep(.009,.03,abs(d)));
    float y=max(0.,p.y-.61);
    float stem=length(vec3(p.x+.62*y*y,p.z,min(0.,p.y-.51)))-.018-.057*exp(-18.*y);
    float collar=length(vec2(length(p.xz)-.054,.96*(p.y-.652)))-.037-.009*cos(5.*longitude(p));
    stem=min(stem,collar);
    return d<stem?vec2(d,1.):vec2(stem,2.);
}
// The canopy is outside the focus plane. Group the discs in sunlit gaps.
vec3 grove(vec2 uv){
    vec2 v=uv+vec2(.036*sin(phase),.012*cos(phase));
    float f=fbm(v*1.65,4);
    float gap=exp(-1.38*dot(v+vec2(1.,-.57),v+vec2(1.,-.57)));
    vec3 c=mix(vec3(.004,.013,.019),vec3(.066,.139,.124),smoothstep(-.52,.62,f+.19*v.y));
    c+=gap*(.52+.42*f)*vec3(.43,.49,.27);
    for(int i=0;i<65;i++){
        vec3 h=hash33(vec3(i,8,25));
        float d=length(v-(h.xy-.5)*vec2(4.,2.5))/(.045+.16*h.z);
        c+=mix(vec3(.03,.075,.066),vec3(1.45,1.36,.68),gap*gap)*
            (.23+.58*h.z)*(1.-smoothstep(.72,1.04,d))*smoothstep(-.25,.54,f+.14);
    }
    // Defocused branch with a younger calyx behind the focus plane.
    vec2 k=v-vec2(1.12,.315);
    k.x-=.13*k.y+.046*sin(phase-.84);
    float stalk=abs(k.x+.53*k.y*k.y-.046);
    c=mix(c,vec3(.009,.019,.008),.7*(1.-smoothstep(.0,.074,stalk))*smoothstep(.2,.39,k.y));
    float shape=length(vec2(k.x/max(.24,.69+.94*k.y),k.y))-.39;
    vec3 distant=mix(vec3(.064,.029,.015),vec3(.72,.214,.041),smoothstep(-.23,.36,k.y-1.65*k.x));
    distant*=.87+.093*cos(k.x*33.-k.y*4.);
    c=mix(c,distant,.75*(1.-smoothstep(-.12,.12,shape)));
    return c;
}
const vec3 seed=vec3(.008,.184,.0);
const float radius=.337;
vec3 fruit(vec3 p,vec3 d,vec3 sun,float t){
    vec3 n=(p+t*d-seed)/radius;
    vec3 g=radius*n;
    vec3 m=normalize(n+.032*(vec3(valueNoise(g*86.),valueNoise(g*83.+9.),valueNoise(g*89.+3.))-.5));
    float wax=fbm(g*27.,3,2.,.5);
    float nv=clamp(-dot(d,n),0.,1.);
    float nl=dot(n,sun);
    vec3 r=reflect(d,m);
    // Project the ribs onto the wax along the incident light.
    float along=dot(g,sun);
    vec3 filterPoint=seed+g+sun*(sqrt(max(0.,along*along+.55*.55-dot(g,g)))-along);
    float slat=pow(.5+.5*cos(10.*longitude(filterPoint)),6.);
    float filterLight=(1.-.78*slat)*(.44+.56*smoothstep(-.45,.46,filterPoint.z+.5));
    float sky=smoothstep(.56,.98,r.y-.22*r.x);
    vec2 window=r.xy-vec2(-.46,.46);
    float shine=exp(-dot(window*vec2(62.,112.),window))*smoothstep(.28,.76,r.z);
    shine*=.35+.65*smoothstep(.003,.029,abs(window.x+.024));
    float rim=pow(1.-nv,3.);
    float mottled=.85+.29*wax+.15*valueNoise(g*122.);
    vec3 c=vec3(.78,.032,.003)*mottled*(.043+.39*max(0.,dot(n,normalize(vec3(-.45,.5,.56))))+filterLight*3.65*pow(max(0.,.72*nl+.36),2.));
    c+=vec3(.98,.065,.005)*rim*(.066+max(0.,nl));
    c+=vec3(.48,.75,.97)*sky*(.107+.31*rim)+vec3(2.9,2.69,2.32)*shine+vec3(.17,.24,.27)*rim*smoothstep(.44,.95,r.x);
    return c*(1.-.76*smoothstep(.65,1.,n.y));
}
// Reticulation follows twisting seams. Corrosion removes whole cells first.
vec4 tissue(vec3 q,float nl,float nv,float back,vec3 sun){
    float a=longitude(q);
    if(a<-.96)a+=6.2831853;
    float u=(q.y+.155)/.815;
    float width=max(.12,.53+.29*u);

    float grain=fbm(q*27.,4,2.08,.56);
    float flake=valueNoise(q*173.);
    float offset=.021*grain+.008*sin(45.*q.y+a*3.);
    float seam=abs(fract(a*1.59155+.5)-.5);
    float rib=1.-smoothstep(.005,.023,.628*seam*width+.002*grain);
    vec2 field=vec2(a*.54,q.y-.11*seam-.02*sin(9.*a));
    vec2 net=field*vec2(19.,14.)+offset*10.+.44*vec2(sin(q.y*22.),cos(a*18.));
    vec4 cell=voronoi(net,.92);
    float edge=cell.y-cell.x;
    float vein=1.-smoothstep(.012,.155,edge);
    vec4 fine=voronoi(net*2.68+grain*.21,.88);
    float capillary=1.-smoothstep(.02,.24,fine.y-fine.x);
    float decay=fbm(q*3.8,4,2.,.62)+.36*hash12(cell.zw);
    float dry=smoothstep(.16,.32,decay+.55*q.x-.4*q.y+.26);
    float torn=smoothstep(.14,.43,q.z+.46*q.y-.13+.34*grain+.21*decay);
    dry=max(dry,torn);
    // Leave short lateral branches attached to the harder ribs.
    float branch=1.-smoothstep(.06,.35,seam+.105*grain+.09*sin(22.*q.y+a*2.));
    float erosion=torn-.53*branch-.31*smoothstep(.28,.49,q.y);
    float lace=max(rib,max(vein*(1.-smoothstep(.55,.91,erosion+.13*grain)),
                           .49*(1.-torn)*capillary));
    float alpha=mix(1.,lace,dry);
    float shadow=smoothstep(.24,.44,length((q-seed)-min(dot(q-seed,sun),0.)*sun));
    float contact=smoothstep(.025,.19,length(q-vec3(0,.66,0)));
    float glow=contact*exp(2.32*nl)*(.19+.81*shadow);
    float stain=smoothstep(.33,.72,grain+.32*flake);
    vec3 orange=mix(vec3(.58,.086,.008),vec3(.99,.45,.074),smoothstep(-.44,.76,q.y+.35*grain));
    orange*=1.+.44*grain-.24*vein-.19*capillary-.55*stain;
    vec3 straw=vec3(.93,.58,.227)*(.56+.52*flake+.32*grain);
    vec3 c=mix(orange,straw,max(.83*rib,dry));
    c*=1.+rib*.44*sin(60.*a+.45*grain);
    c*=.12+glow*(1.3+dry*.66)+.25*max(nl,0.);
    c+=vec3(.19,.23,.26)*pow(1.-nv,3.);
    return vec4(c*mix(1.,.42,back),alpha);
}
vec3 scene(vec2 uv){
    vec3 ro=vec3(.47,-.115,4.3),rd=normalize(vec3(uv,-4.06));
    vec3 h=raymarchRefined(ro,rd,2.96,5.6,.62,pitch,refinements);
    if(DEBUG_MODE==4)return vec3(h.z/95.);
    if(h.x<0.)return grove(uv);
    vec3 p=ro+h.x*rd,n=calcNormal(p,.005);
    if(DEBUG_MODE==2)return .5+.5*n;
    vec3 q=localPoint(p),d=normalize(localPoint(p+rd)-q);
    vec3 l=normalize(vec3(-.84,.61,-.53));
    vec3 sun=localPoint(p+l)-q;
    float nl=dot(n,l);
    if(h.y>1.5){
        float fiber=valueNoise(vec3(q.x+.62*pow(max(0.,q.y-.61),2.),q.y*.1,q.z)*135.);
        return vec3(.32,.205,.052)*(.55+fiber)*(.48+6.*max(nl,0.)+pow(1.-abs(dot(n,rd)),2.));
    }
    vec4 face=tissue(q,nl,abs(dot(n,rd)),0.,sun);
    if(DEBUG_MODE==5)return vec3(face.a);
    if(face.a>.999)return face.rgb;
    float b=dot(d,seed-q);
    float disc=b*b-dot(seed-q,seed-q)+radius*radius;
    vec3 inside;
    if(disc>0. && b>0.)inside=fruit(q,d,sun,b-sqrt(disc));
    else{
        // Trace in reverse to resolve the far membrane independently.
        vec3 farHit=raymarchRefined(ro+rd*6.,-rd,.4,6.-h.x,.62,pitch,refinements);
        inside=grove(uv)*.71;
        if(farHit.x>0.){
            vec3 fp=ro+rd*(6.-farHit.x);
            vec3 fn=calcNormal(fp,.005);
            vec4 rear=tissue(localPoint(fp),dot(fn,l),abs(dot(fn,rd)),1.,sun);
            inside=mix(inside,rear.rgb,rear.a);
        }
    }
    return mix(inside,face.rgb,face.a);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.);
    vec3 col=vec3(0.);
    for(int j=0;j<4;j++){
        vec2 offset=vec2(float(j%2),float(j/2))*.5-.25;
        vec2 uv=(2.*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        col+=tonemapAgXPunchy(scene(uv)*exp(-.26*dot(uv,uv)))*.25;
    }
    fragColor=vec4(linearToSrgb(col)+ditherTPDF(fragCoord,0),1.);
}
