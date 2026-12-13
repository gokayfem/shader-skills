// Morpho in a forest clearing. Wing outline, venation, melanin margin and scale reflectance are independent.
// @render time=2.0
// @variant DEBUG_MODE=3
#define DEBUG_MODE 0 // 3 scale return, pigment margin and vein masks
const float SCALE_DENSITY = 105.0;
const float LAYER_PERIOD_NM = 172.0;
const float WING_BEAT = 0.62;

// Track minimum squared distance and even-odd crossings along a cubic outline.
void wingArc(vec2 p, vec2 a, vec2 b, vec2 c, vec2 d, inout float dist2, inout float side) {
    vec2 prev = a;
    for (int i=1; i<=16; ++i) {
        float t = float(i)/16.0;
        vec2 q = mix(mix(mix(a,b,t),mix(b,c,t),t),mix(mix(b,c,t),mix(c,d,t),t),t);
        vec2 edge = q-prev;
        vec2 diff = p-prev;
        vec2 delta = diff-edge*clamp(dot(diff,edge)/max(dot(edge,edge),1e-9),0.0,1.0);
        dist2 = min(dist2,dot(delta,delta));
        if ((q.y>p.y)!=(prev.y>p.y)) {
            if (p.x < prev.x+edge.x*diff.y/edge.y) side = -side;
        }
        prev=q;
    }
}

float cover(float d,float px) { return 1.0-smoothstep(-px,px,d); }

// The same fan coordinates drive ribs, fluting, scallops and marginal markings.
vec2 fan(vec2 p,bool fore) {
    vec2 v=p-vec2(.018,.068);
    float r=max(.001,length(v));
    float a=atan(v.y,max(v.x,1e-6));
    float phase=fore ? (a-.38+.18*r-.046*sin(4.0*r))*9.8
                     : (a+.86-.18*r+.06*sin(4.5*r))*6.5;
    return vec2(r,phase);
}

float wingOutline(vec2 p, bool fore) {
    vec2 root=vec2(.018,.068);
    float d=10.0, side=1.0;
    if(fore){
        vec2 apex=vec2(1.32,.72), notch=vec2(1.25,.28), heel=vec2(1.04,-.18);
        wingArc(p,root,vec2(.36,.49),vec2(1.16,.84),apex,d,side);
        wingArc(p,apex,vec2(1.40,.66),vec2(1.28,.46),notch,d,side);
        wingArc(p,notch,vec2(1.22,.12),vec2(1.18,-.09),heel,d,side);
        wingArc(p,heel,vec2(.82,-.32),vec2(.29,-.16),root,d,side);
    }else{
        vec2 outer=vec2(1.01,-.31),tail=vec2(.43,-.81);
        wingArc(p,root,vec2(.41,.14),vec2(1.06,-.04),outer,d,side);
        wingArc(p,outer,vec2(.98,-.55),vec2(.69,-.79),tail,d,side);
        wingArc(p,tail,vec2(.17,-.85),vec2(.08,-.37),root,d,side);
    }
    vec2 f=fan(p,fore);
    float scallop=(fore?.009:.017)*smoothstep(.52,.91,f.x)*(1.0-smoothstep(.28,.65,p.y));
    return side*sqrt(d)+scallop*(.5-.5*cos(TAU*f.y));
}

// Distance to the nearest vein in wing space. Leave a closed discal cell
// between two primaries and fork the outer radials beyond its crossvein.
float ribs(float r,float phase,bool fore) {
    float u=r/(fore?9.8:6.5);
    float cap=(fore?.69:.47)-.035*abs(phase)+.017*sin(phase*3.0);
    float line=abs(fract(phase+.5)-.5)*u;
    float cell=(abs(phase)-2.0)*u;
    float primary=max(line,min(-cell,cap-r));
    float crossVein=max(abs(r-cap),cell);
    float fork=abs(fract(phase+.5-.53*smoothstep(.0,.36,r-cap))-.5)*u;
    if(phase>2.0 && r>cap) primary=min(primary,fork+.001);
    return min(primary,crossVein);
}

// In leaf coordinates, moving one unit towards the lens displaces the
// projected image by VIEW. LIGHT points from the insect towards the source.
const vec2 VIEW=vec2(.29,-.39);
const vec2 LIGHT=vec2(-.83,1.11);
const float HEIGHT=.102;

// The membrane is an arched ribbon, twisted more at the costal edge.
// Invert horizontal perspective in two steps. Use the same lift for
// camera rays and the rays through the wing that land on the leaf.
vec2 unfold(vec2 q,float hinge,bool fore,vec2 projection){
    float side=q.x<0.0?-1.0:1.0;
    float x=max(.0,abs(q.x)-.032);
    float y=q.y;
    float span=x;
    for(int j=0;j<2;j++){
        float a=hinge+.075*y+(fore?.064:-.037)-.086*min(span,1.5);
        span=x/max(.16,cos(a)+side*projection.x*sin(a));
        y=q.y-projection.y*span*sin(a);
    }
    return vec2(span+.032,y);
}

// Each curved shingle has a raised leading lip and a shaded base. Fade
// towards the row mean at seams and when scales are smaller than a pixel.
vec2 shingle(vec2 st,float footprint){
    float row=floor(st.y);
    float v=fract(st.y)-.5;
    float u=st.x+.5*mod(row,2.0)+.55*v*v;
    vec2 cell=vec2(floor(u),row);
    vec2 seed=hash22(cell)-.5;
    float lip=exp(-abs(fract(u)-.82)*12.0);
    float trough=exp(-abs(fract(u)-.12)*9.0);
    float crest=1.0-smoothstep(.26,.5,abs(v));
    float weight=smoothstep(.0,footprint*.57+.001,min(fract(u),1.0-fract(u)));
    float detail=1.0-smoothstep(.28,.94,footprint);
    return vec2((seed.x+.27*lip-.32*trough)*weight*crest,seed.y*weight*crest)*detail;
}

vec3 wingColor(vec2 p,float outline,bool fore,float tilt,float px,float side) {
    vec2 f=fan(p,fore);
    float r=f.x, phase=f.y;
    float rib=ribs(r,phase,fore);
    float width=mix(.0034,.00135,smoothstep(.04,1.31,r));
    float vein=cover(rib-width,px);
    float flute=cos(TAU*phase);
    float cavity=smoothstep(-.04,.03,max(abs(phase)*.1-.2,r-(fore?.69:.47)));
    vec2 flow=vec2(r,phase*(fore?.099:.131));
    float silk=fbm(flow*vec2(10,62)+side,3);
    vec2 st=(flow+vec2(.008*silk,.009*sin(6.0*r+phase)))*SCALE_DENSITY;
    st.y+=side*37.0;
    vec2 scales=shingle(st,px*SCALE_DENSITY*max(1.0,.92/r));
    float flecks=fbm(p*73.0+side,2);
    float mottling=fbm(p*11.0+side,3);
    float depth=-outline+.014*mottling+.013*flecks+.009*scales.x;
    float border=fore?.048+.168*smoothstep(.84,1.36,p.x)*smoothstep(-.12,.56,p.y)
                     :.049+.046*smoothstep(.31,.77,-p.y);
    border+=.024*flute+.018*sin(phase*2.7)+.052*silk;
    float margin=1.0-smoothstep(border-.022,border+.020,depth);

    // A broad skylight and a narrower warm sun reflect off tilted lamellae.
    // The distribution of their normals follows each interveinal vault.
    float vault=.119*sin(TAU*phase)*cavity+.096*sin(phase*2.38+r*4.0);
    float normalTilt=tilt+.37*cos(r*4.49-.24)+.27*sin(p.y*5.3+r*1.7)
                    +vault+.099*silk+.14*scales.y+.048*mottling;
    float bend=normalTilt-.222*side;
    float nm=braggPeakNm(LAYER_PERIOD_NM+3.2*silk,1.48,cos(bend));
    float cyan=smoothstep(435.0,516.0,nm);
    vec3 reflected=mix(vec3(.041,.019,.33),vec3(.002,.675,1.42),cyan*cyan*cyan*cyan);
    float flash=exp(-4.4*bend*bend)*(.88+.72*scales.x+.23*silk);
    float sun=exp(-13.0*pow(abs(normalTilt-.35*side),2.0));
    float light=(.20+1.28*flash+.19*sun)*(.76+.26*silk+.21*mottling-.12*flute*cavity);
    float grazing=exp(-7.4*abs(p.y-.34+.17*side+.25*p.x));
    vec3 pigment=mix(vec3(.005,.004,.009),vec3(.037,.019,.011),
                    .27+.63*sun)*max(.16,1.0+.81*scales.x+.49*flecks+.37*mottling);
    vec3 color=reflected*light+vec3(.14,.33,.46)*grazing*flash;
    // Long cover scales scatter a dim ribbon of skylight even off the peak.
    float satin=fbm(vec2(r*5.0,phase*12.0+side),2);
    color+=vec3(.012,.067,.152)*max(.0,.62+1.20*satin)*exp(-1.7*abs(bend));
    color*=smoothstep(.01,.18,depth)*smoothstep(.045,.33,r);
    // Ridged vein shoulder, narrow core, slight occlusion either side.
    color*=1.0-.56*exp(-84.0*rib);
    color+=vec3(.21,.52,.66)*flash*exp(-235.0*abs(rib-.006));
    color=pigment+color*(1.0-margin);
    color=mix(color,pigment*.58,vein*.85);
    color+=vein*vec3(.076,.080,.085)*sun;
    // Pigment windows change dimensions from apex to tornus. A second
    // broken row of small submarginal flecks follows the scalloped rim.
    float mark=hash12(vec2(floor(phase),fore?1.0:2.0));
    float spot=fract(phase)-.5;
    float radius=length(vec2(spot*(3.2+mark*2.0),(depth-(.43+.13*mark)*border)/(.25*border)));
    float windows=cover(radius-1.0-.41*mottling-.38*scales.x-.33*flecks,.24)
                  *smoothstep(.81,1.17,r)*(fore?smoothstep(-.35,.33,p.y)*smoothstep(1.01,1.20,p.x):.17);
    float beads=exp(-92.0*abs(depth-.022))*exp(-27.0*spot*spot)*smoothstep(.65,.94,r);
    color+=vec3(1,.83,.58)*(windows+.37*beads)*(.48+.28*sun+.43*scales.x+.32*flecks);
    float comb=fbm(flow*vec2(31,164),2);
    float fringe=exp(-156.0*abs(depth-.004-.007*comb))*(.59-.35*flute)*max(.0,1.0+.84*comb);
    color+=vec3(.84,.51,.23)*fringe*(.32+sun);
#if DEBUG_MODE == 3
    return vec3(flash,margin,vein);
#endif
    // Warm backscatter grazes the costal edge against the forest.
    color+=vec3(1.0,.61,.25)*exp(-158.0*abs(outline))*smoothstep(.25,.67,p.y)*(.37-.19*side);
    return color;
}
vec3 clearing(vec2 uv,float t){
    vec2 v=uv+vec2(.032*sin(t*.45),.012*cos(t*.6));
    float blur=fbm(v*1.36,4);
    float sun=exp(-1.6*dot(v+vec2(1.21,-.51),v+vec2(1.21,-.51)));
    vec3 col=mix(vec3(.002,.005,.011),vec3(.032,.073,.084),smoothstep(-.35,.48,blur));
    col+=vec3(.58,.316,.097)*sun*(.64+blur);
    for(int i=0;i<54;i++){
        vec3 h=hash32(vec2(float(i),27.0));
        vec2 c=(h.xy-.5)*vec2(4.2,2.55);
        float radius=.034+.19*h.z;
        float d=length(v-c+.017*sin(t*.65+h.z*33.0))/radius;
        float disc=1.0-smoothstep(.57,1.31,d);
        col+=mix(vec3(.035,.075,.052),vec3(.53,.39,.14),sun)*disc*(1.12-h.z);
    }
    // Soft out-of-focus flecks of skylight deep in the canopy.
    for(int i=0;i<32;i++){
        vec3 h=hash32(vec2(float(i),49.0));
        vec2 c=(h.xy-.5)*vec2(4.0,2.2);
        float l=length(v-c)/(.016+.095*h.z);
        col+=vec3(.28,.31,.18)*(.17+sun)*(1.0-smoothstep(.72,1.25,l));
    }
    return col*max(.29,1.0-.16*dot(uv,uv));
}

// Leaf in the focal plane. The lateral veins curve out from the petiole.
// Sample a warped cellular network between the ribs, with different slopes
// on opposite sides of the midrib and a glancing wax reflection.
vec3 blade(vec2 v,float edge,float shade){
    float y=abs(v.y);
    float fine=fbm(v*83.0,2);
    float broad=fbm(v*5.2,4);
    float s=v.x-1.21*y-.59*y*y+.041*sin(v.x*4.2)+.039*broad+.065*y*sin(v.x*5.9);
    float rib=fract(s*3.72+.51+.067*sin(8.0*s))-.5;
    float slope=sin(TAU*rib)*smoothstep(.0,.16,y);
    float raised=exp(-26.0*abs(rib));
    float crease=exp(-11.0*abs(rib+.072));
    vec2 cell=voronoi(vec2(s*31.0,y*17.0)+vec2(broad,fine*.16),.95).xy;
    float network=exp(-11.0*(cell.y-cell.x));
    float tissue=fbm(vec2(s*72.0,y*21.0),3);
    vec3 green=mix(vec3(.017,.089,.048),vec3(.088,.212,.038),
                   smoothstep(-.39,.68,v.y+.48*broad));
    green*=.88+.56*broad+.30*fine+.18*tissue+.11*slope-.32*crease;
    green+=vec3(.031,.052,.018)*network*(.62+fine);
    green+=vec3(.16,.21,.04)*(raised*.48+.64*exp(-91.0*abs(edge)));
    float ridge=v.y+.016;
    green*=1.0-.67*exp(-56.0*abs(ridge+.025));
    green+=vec3(.32,.39,.061)*exp(-41.0*abs(ridge))*(.79+.21*fine);
    float spec=.057*exp(-6.0*abs(v.y+.32+.065*slope+.24*broad+.14*fine));
    return green*mix(vec3(.080,.128,.163),vec3(1.13,1.03,.70),shade)
           +vec3(.45,.72,.84)*spec*(.32+shade);
}

vec2 leafCoords(vec2 q){
    vec2 v=rot2(.126)*q;
    v.y+=.378-.15*v.x*v.x-.042*sin(v.x*3.1);
    return v;
}

vec3 perch(vec3 bg,vec2 q,float front,float back,float px){
    vec2 v=leafCoords(q);
    float w=1.017*(1.0-smoothstep(-.21,3.25,v.x));
    float d=abs(v.y)-w+.023*fbm(v*8.0,4)+.004*fbm(v*81.0,2);
    if(d>.044) return bg;
    vec2 plane=q+HEIGHT*LIGHT;
    float shade=1.0;
    for(int i=0;i<2;i++){
        bool fore=i==0;
        float a=fore?front:back;
        vec2 p=unfold(plane,a,fore,-LIGHT);
        float pen=.019+.218*p.x*sin(a);
        shade*=smoothstep(-pen,pen,wingOutline(p,fore));
    }
    float shadow=sdEllipse(plane-vec2(0,-.061),vec2(.071,.335));
    shade*=smoothstep(-.026,.026,shadow);
    vec3 leaf=blade(v,d,shade);
    // Dew refracts a magnified patch of the venation. Image the overhead
    // canopy in the convex surface and focus transmitted light down-sun.
    vec2 field=rot2(.61)*q*2.37+vec2(.23,.83);
    vec2 id=floor(field);
    vec3 h=hash32(id);
    float radius=.015+.177*pow(h.z,4.65);
    vec2 z=(fract(field)-.26-.48*h.xy)/radius;
    z=rot2(-.61)*z;
    vec2 center=leafCoords(q-z*radius/2.37);
    float clearance=1.017*(1.0-smoothstep(-.21,3.25,center.x))-abs(center.y);
    float l=length(z);
    if(clearance>radius/2.37+.021 && l<2.7 && length(center-vec2(.0,.79))>.37){
        vec2 sun=normalize(LIGHT);
        leaf*=1.0-.76*shade*exp(-2.4*dot(z+.56*sun,z+.56*sun));
        vec3 drop=blade(center+(v-center)*1.51,d,shade);
        float nz=sqrt(max(0.0,1.0-l*l));
        drop*=.27+.43*nz;
        drop+=vec3(.32,.43,.102)*shade*exp(-6.0*dot(z+.63*sun,z+.63*sun));
        drop+=vec3(.051,.077,.098)*smoothstep(.0,.8,dot(sun,z));
        drop+=vec3(2.9,2.6,1.67)*shade*exp(-57.0*dot(z-.43*sun,z-.43*sun));
        drop+=vec3(.14,.17,.10)*(.21+shade)*exp(-18.0*abs(l-.93));
        leaf=mix(leaf,drop,cover(l-1.0,px*2.37/radius));
    }
    float edgeLight=1.0-smoothstep(.74,2.01,length(q));
    leaf*=mix(vec3(.32,.50,.61),vec3(1),edgeLight);
    float pool=exp(-1.9*dot(q-vec2(-.66,.54),q-vec2(-.66,.54)));
    leaf*=mix(vec3(.97,1.09,1.12),vec3(1.65,1.45,1.05),pool);
    return mix(bg,leaf,cover(d,px*1.4+.012*smoothstep(.72,1.89,length(q))));
}

// Joint centres are fixed in space. The foot lies on the blade, so
// its shadow converges with the tarsus even when the knee is raised.
float limb(vec2 q,float side,vec2 projection,float pair){
    vec2 hip=vec2(.036*side,.109-.124*pair)+projection*.082;
    vec2 knee=vec2(.126*side,.199-.35*pair)+projection*.109;
    vec2 ankle=vec2(.181*side,.298-.59*pair)+projection*.016;
    vec2 foot=vec2(.158*side,.368-.72*pair);
    float d=min(sdSegment(q,hip,knee)-.008,sdSegment(q,knee,ankle)-.005);
    d=min(d,sdSegment(q,ankle,foot)-.003);
    return min(d,min(length(q-knee)-.011,length(q-ankle)-.0065));
}

vec3 legs(vec3 col,vec2 q,float px){
    if(abs(q.x)>.35 || abs(q.y)>.46) return col;
    float side=q.x<0.0?-1.0:1.0;
    for(int i=0;i<2;i++){
        float pair=float(i);
        float shadow=limb(q,side,-LIGHT,pair);
        col*=.34+.66*smoothstep(-.005,.013,shadow);
        float d=limb(q,side,VIEW,pair);
        float lit=limb(q+.0027*LIGHT,side,VIEW,pair);
        col=mix(col,vec3(.012,.007,.006)+vec3(.31,.205,.105)*smoothstep(-.003,.003,lit),cover(d,px));
    }
    return col;
}

// Each tapered abdominal plate rolls under the one in front of it.
vec3 insect(vec3 col,vec2 q,float t,float px){
    vec2 p=vec2(abs(q.x),q.y);
    if(p.x>.36 || p.y<-.52 || p.y>.71) return col;
    float side=sign(q.x);
    vec2 tip=vec2(.271+.043*sin(t*1.41+side),.57+.026*sin(t*1.62+side));
    float ant=sdQuadraticBezier(p,vec2(.022,.22),vec2(.082,.483),tip);
    float club=smoothstep(.505,.576,p.y);
    col=mix(col,vec3(.012,.008,.009)+vec3(.13,.08,.027)*club*smoothstep(.0,.009,ant),
            cover(ant-.0039-.006*club,px));

    float tail=clamp(-q.y/.45,0.0,1.0);
    float radius=.049-.024*tail*tail;
    float seg=fract(tail*8.42+.24*cos(q.x*46.0));
    float abdomen=sdEllipse(q+vec2(.009*tail,.189),vec2(radius,.247))+.006*pow(seg,5.0);
    float roll=clamp((q.x+.009*tail)/radius,-1.0,1.0);
    float hair=fbm(vec2(q.x*272.0,q.y*124.0),2);
    float shine=exp(-9.0*(roll+.43)*(roll+.43))*(.35+.65*sin(3.14*seg));
    vec3 plate=vec3(.017,.009,.007)+vec3(.062,.091,.129)*shine;
    plate+=vec3(.41,.25,.084)*smoothstep(.64,.87,abs(roll))*cover(abs(seg-.38)-.16,.071);
    plate*=max(.16,.97-.78*pow(seg,4.0)+.51*hair);
    col*=.42+.58*smoothstep(.0,.034,abdomen);
    col=mix(col,plate,cover(abdomen,px));

    // Directional pile grows away from the thoracic centre and over the wing sockets.
    vec2 axis=(q-vec2(0,.062))/vec2(.078,.139);
    float angle=atan(axis.y,abs(axis.x)+.00001);
    float len=length(axis);
    float tuft=fbm(vec2(angle*33.0+side*8.0,len*4.2),3);
    float fur=fbm(vec2(176.0*(q.x+.011*sin(19.0*q.y)),62.0*q.y),3);
    float thorax=(len-1.0)*.082+.021*tuft+.009*fur;
    float collar=sdEllipse(q-vec2(0,.164),vec2(.070,.043))+.009*hair;
    float head=sdEllipse(q-vec2(0,.217),vec2(.06,.048))+.007*hair;
    float body=min(head,min(thorax,collar));
    float rim=smoothstep(.48,1.09,len);
    float nap=fbm(vec2((q.x-.023*sin(17.0*q.y)*side)*241.0,q.y*37.0),2);
    vec3 coat=mix(vec3(.009,.018,.034),vec3(.092,.179,.23),exp(-1050.0*(q.x+.026)*(q.x+.026)));
    coat+=vec3(.42,.226,.081)*rim*(.56-.31*side);
    coat*=max(.08,.75+.76*tuft+.55*fur+1.17*nap);
    coat*=.52+.48*smoothstep(-.01,.05,collar);
    if(collar<thorax) coat=mix(vec3(.018,.012,.008),vec3(.38,.22,.083),exp(-80.0*abs(collar+.007)))*max(.055,.7+hair+fur);
    if(head<min(collar,thorax)) coat=vec3(.023,.017,.013)*(.85+hair);
    col*=.25+.75*smoothstep(.0,.031,body);
    col=mix(col,coat,cover(body,px));
    // Paired tegulae cap the articulations where the two costae meet the thorax.
    vec2 socket=rot2(.34)*(p-vec2(.064,.105));
    float shell=sdEllipse(socket,vec2(.018,.047))+.005*fur;
    float ridge=exp(-140.0*abs(shell+.006));
    vec3 cap=mix(vec3(.018,.013,.01),vec3(.127,.157,.184),ridge);
    cap*=max(.14,.76+.69*hair-.24*side);
    col=mix(col,cap,cover(shell,px));
    vec2 eye=(p-vec2(.05,.219))/vec2(.025,.034);
    vec2 glint=eye-vec2(-.31*side,.43);
    vec3 lens=vec3(.013,.009,.008)+vec3(.18,.12,.065)*exp(-3.4*dot(glint,glint));
    lens+=vec3(1.36)*exp(-36.0*dot(glint,glint));
    lens+=vec3(.17,.24,.21)*smoothstep(.64,.94,length(eye))*max(.0,eye.y);
    col=mix(col,lens,cover(length(eye)-1.0,px*38.0));
    float palp=sdEllipse(p-vec2(.013,.257),vec2(.009,.024));
    return mix(col,vec3(.17,.107,.049)*(.9+hair),cover(palp,px));
}

vec3 sampleMorpho(vec2 fragCoord,int sampleId) {
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float px=1.42/iResolution.y;
    float t=iTime, cycle=t*WING_BEAT;
    vec2 q=rot2(.133-.011*sin(.68*t))*(uv+vec2(.053,-.058+.012*sin(.78*t)));
    q*=max(1.0,1.63*iResolution.y/iResolution.x);
    q.y/=.895;
    float side=sign(q.x);
    float beat=.5+.5*cos(cycle+.51);
    float front=.22+.48*beat*beat+.034*sin(3.0*cycle);
    float back=.165+.39*pow(.5+.5*cos(cycle+.23),2.0);
    vec2 plane=q+HEIGHT*VIEW;
    // Defocus only the leaf outside the insect's plane of focus.
    float coc=.0044*smoothstep(.91,1.91,length(plane));
    vec2 tap=rot2(1.57079633*float(sampleId))*vec2(.35,.79);
    vec3 col=legs(perch(clearing(uv,t),plane+coc*tap,front,back,px),plane,px);
    vec2 a=unfold(q,front,true,VIEW), b=unfold(q,back,false,VIEW);
    float hind=wingOutline(b,false), fore=wingOutline(a,true);
    // A few missing fringe scales break the silhouette on worn outer edges.
    if(abs(fore)<.014) fore+=.006*fbm(a*114.0+side,2)*smoothstep(.4,1.1,a.x);
    if(abs(hind)<.014) hind+=.007*fbm(b*106.0+side,2)*smoothstep(.3,.8,length(b));
    if(hind<px){
        vec3 c=wingColor(b,hind,false,back+.16,px,side);
#if DEBUG_MODE != 3
        float gap=.028+max(.0,front-back+.09)*b.x;
        c*=.29+.71*smoothstep(.0,gap*.61,fore);
#endif
        col=mix(col,c,cover(hind,px));
    }
    if(fore<px) col=mix(col,wingColor(a,fore,true,front+.09,px,side),cover(fore,px));
    return tonemapNeutral(insect(col,q,t,px));
}

void mainImage(out vec4 fragColor,in vec2 fragCoord) {
    vec3 col=vec3(0);
    for(int i=0;i<4;i++){
        vec2 offset=rot2(float(i)*1.57079633)*vec2(.125,.375);
        col+=sampleMorpho(fragCoord+offset,i)*.25;
    }
    fragColor=vec4(linearToSrgb(col),1.0);
}
