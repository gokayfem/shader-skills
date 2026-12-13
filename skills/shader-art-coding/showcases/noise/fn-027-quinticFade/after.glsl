// Last breath | copper dipping wand
// @render time=1.2
const float tau=6.283185307;
const float rim=.054;
const float stretch=1.46;
vec2 flow(vec2 p){
    vec2 i=floor(p), w=quinticFade(fract(p));
    return mix(mix(hash22(i),hash22(i+vec2(1,0)),w.x),
               mix(hash22(i+vec2(0,1)),hash22(i+vec2(1)),w.x),w.y)-.5;
}
vec2 drift(float t){return vec2(cos(t),sin(t));}

// Deep focus falloff behind the film. Aperture discs sample a distant hedge.
vec3 garden(vec2 p){
    vec2 haze=flow(p*1.7)+.43*flow(p*3.);
    float sun=exp(-1.65*dot(p+vec2(1.28,-.8),p+vec2(1.28,-.8)));
    vec3 c=vec3(.002,.006,.011)+vec3(.026,.084,.085)*max(0.,.25+haze.x+.3*p.y)
          +sun*vec3(.44,.22,.075)*(.6+haze.y);
    for(int j=0;j<62;j++){
        vec2 h=hash22(vec2(j,71));
        float r=.036+.24*hash12(vec2(j,25));
        vec2 pos=(h-.5)*vec2(4,2.55);
        float d=length(p-pos)/r;
        float energy=pow(h.y,3.)*exp(-abs(pos.x+1.4)*.93);
        c+=mix(vec3(.07,.21,.24),vec3(1.,.58,.19),smoothstep(.38,.76,h.y))*
        energy*(.14+.31*smoothstep(.45,1.,d))*(1.-smoothstep(.74,1.22,d));
    }
    return c;
}
// Differential rotation stretches neighboring lamellae around a moving core.
vec2 eddy(vec2 p,vec2 center,float width,float spin){
    vec2 d=(p-center);
    float a=spin*exp(-dot(d,d)/(width*width));
    return center+mat2(cos(a),sin(a),-sin(a),cos(a))*d;
}
vec3 film(vec2 p,float gap,float t){
    vec2 q=p+.056*flow(p*4.1+.26*drift(t))+.014*flow(p*10.-.23*drift(t));
    q=eddy(q,vec2(-.49,.08)+.04*drift(t),.34,5.3+.75*sin(t));
    q=eddy(q,vec2(.27,-.13)+.046*drift(-t),.3,-4.6+.7*cos(t));
    q=eddy(q,vec2(-.05,.33)+.025*drift(t),.17,-3.8-.5*sin(t));
    q=eddy(q,vec2(-.86,-.28)+.018*drift(t),.14,-4.+.55*sin(t));
    q=eddy(q,vec2(.55,.18)+.02*drift(t),.173,4.2+.45*sin(t));
    q=eddy(q,vec2(-.33,-.34)+.04*drift(t),.123,-3.8+.4*sin(t));
    q=eddy(q,vec2(-.62,.35)+.03*drift(-t),.093,3.2+.4*cos(t));
    vec2 a=flow(q*2.56+drift(t)*.25);
    vec2 b=flow(q*6.+a*1.7-drift(t)*.34);
    vec2 c=flow(q*13.+b*1.8+drift(t)*.36);
    float y=q.y+.31*a.x+.117*b.y+.043*c.x+.014*flow(28.*q+c).y;
    float nm=max(6.,465.-790.*y+22.*sin(t+q.x*3.));
    nm+=220.*exp(-gap*47.);
    // RGB band integration, Gaussian spectral rolloff with increasing order.
    vec3 phase=tau*2.59*nm/vec3(626,531,452);
    vec3 ir=.5-.5*cos(phase)*exp(-.00092*phase*phase);
    ir=1.31*ir-.31*ir.yzx;
    float panel=exp(-1.25*pow(abs(p.x+.42*p.y+.53+.09*a.y),2.));
    float dark=1.-.935*smoothstep(-.22,.15,p.x+.6*p.y+.1*b.x);
    vec3 light=vec3(1.,.94,.96)*(.03+panel*panel*dark*1.25)+
               vec3(.38,.64,.88)*exp(-35.*pow(abs(p.x-.45+p.y*.5+.06*b.x),2.));
    float line=p.x+.39*p.y+.82+.06*a.y;
    light+=vec3(1.2,1.14,1.)*exp(-170.*line*line);
    return max(ir,vec3(.001))*light*(1.-exp(-gap*60.));
}
// Cylindrical metal with longitudinal drawing marks and tarnished pits.
vec3 metal(vec3 n,vec2 uv){
    vec2 grit=flow(uv*vec2(48,185));
    float draw=flow(uv*vec2(6.,155.)+grit*.54).x;
    float stain=flow(uv*vec2(4.,18.)).x+.55*flow(uv*31.).y+.35*grit.y;
    float oxide=smoothstep(.31,.62,stain);
    n=normalize(n+vec3(grit*.085+draw*.14,.04*grit.x));
    vec3 v=reflect(vec3(0,0,-1),n);
    float key=exp(-22.*pow(abs(v.y-.68),2.));
    float strip=exp(-230.*pow(abs(v.x+.53),2.));
    float card=smoothstep(.82,.92,v.z)*smoothstep(-.5,.5,-v.x+v.y);
    vec3 copper=vec3(.91,.32,.103)*(.009+key*1.55+strip*3.5+.13*max(0.,-v.y)+card*.82)
           +vec3(.42,.67,.98)*smoothstep(.81,.96,v.x)*.88;
    copper+=vec3(4.,3.3,2.4)*exp(-290.*pow(abs(v.y-.76),2.));
    return mix(copper*(1.+.42*draw+.38*grit.y),vec3(.013,.064,.056)*(.65+.5*n.y),oxide);
}
// Air pockets pinned to the Plateau border. Coordinates are local to the rim.
// Shorter highlights on the far side and a caustic at the foot of each lens.
vec3 foam(vec3 col, float arc,float gap,vec2 radial,float t,float cells,float offset){
    float u=(arc/tau+.5)*cells+offset;
    float id=floor(u);
    vec2 h=hash22(vec2(mod(id,cells),cells));
    float center=((id+.5-offset)/cells-.5)*tau;
    vec2 axis=normalize(drift(center)/vec2(stretch,1));
    float wet=clamp(.22-.54*dot(axis,vec2(-.341,.94))+.24*sin(13.*center)+.21*sin(27.*center),0.,1.);
    if(h.x>wet)return col;
    float pitch=tau*.754*length(vec2(stretch*sin(center),cos(center)))/cells;
    float radius=pitch*(.108+.32*h.y*h.y);
    float height=radius+.003+.003*h.x;
    if(cells>150.){
        // Clear the neighboring primary pockets over the entire oscillation.
        float base=(center/tau+.5)*78.+.1;
        float spacing=pitch*cells/78.;
        float clearance=.012+.017*h.y;
        for(int k=-1;k<=1;k++){
            float idx=floor(base)+float(k);
            vec2 hh=hash22(vec2(mod(idx,78.),78.));
            float big=spacing*(.108+.32*hh.y*hh.y);
            float dx=(idx+.5-base)*spacing;
            float reach=big+radius+.003;
            if(abs(dx)<reach)clearance=max(clearance,big+sqrt(max(0.,reach*reach-dx*dx))+.009-radius);
        }
        height+=clearance+.002*sin(t+mod(id,cells));
    }
    vec2 v=vec2((fract(u)-.5)*pitch,gap-height)/radius;
    float r=length(v);
    if(r>1.55)return col;
    vec2 xy=vec2(-radial.y,radial.x)*v.x-radial*v.y;
    float edge=1.-smoothstep(.91,1.06,r);
    vec3 n=vec3(xy,sqrt(max(0.,1.-r*r)));
    float fres=.055+.93*pow(1.-n.z,2.);
    float glint=exp(-68.*dot(xy-vec2(-.32,.53),xy-vec2(-.32,.53)));
    float caustic=exp(-55.*pow(abs(r-.81),2.))*max(0.,-xy.y);
    vec3 lens=col*.21+vec3(.12,.32,.46)*fres+vec3(1.,.84,.6)*(glint*4.+caustic);
    return mix(col*(.28+.72*smoothstep(.9,1.45,r)),lens,edge);
}
vec3 shot(vec2 p,float t){
    vec3 bg=garden(p);
    mat2 rot=mat2(.94,.341,-.341,.94);
    vec2 q=rot*(p+vec2(.19,-.032));
    vec2 a=q/vec2(stretch,1);
    float r=length(a);
    vec2 unit=a/max(.00001,r);
    vec2 g=unit/vec2(stretch,1);
    float d=(r-.754)/max(.001,length(g));
    float arc=atan(a.y,a.x+.000001);
    vec2 radial=transpose(rot)*normalize(g+vec2(.000001));
    // Neck, ferrule and wound grip.
    if(q.x>1.066 && abs(q.y)<.105){
        float x=q.x-1.1;
        float band=smoothstep(.104,.116,x)*(1.-smoothstep(.184,.196,x));
        float width=.05+.023*band+.026*smoothstep(.192,.203,x);
        float coil=fract((x-.193+.1*q.y)/.046);
        float roll=coil*2.-1.;
        float top=sqrt(max(0.,1.-roll*roll));
        if(x>.193)width+=.022*top;
        float s=q.y/width;
        if(abs(s)<1.){
            vec3 n=vec3(0,s,sqrt(max(0.,1.-s*s)));
            if(x>.193)n=vec3(.91*roll,n.yz*sqrt(1.-.8281*roll*roll));
            n.xy=transpose(rot)*n.xy;
            bg=metal(n,vec2(x,s*.1))*(1.-.8*exp(-18.*max(0.,x-.05)));
            if(x>.193)bg*=.17+.83*top;
        }
    }
    float gap=-d-rim;
    if(gap>0.){
        bg=bg*.12+film(p,gap,t);
        float m=exp(-gap*84.);
        bg+=vec3(.8,.46,.16)*m*(.18+.76*max(0.,-radial.y));
        bg+=vec3(1.,.86,.67)*exp(-240000.*pow(abs(gap-.009),2.))*
             (.035+1.3*pow(max(0.,-radial.y),8.));
    }
    if(gap>0. && gap<.135){
        bg=foam(bg,arc,gap,radial,t,78.,.1);
        bg=foam(bg,arc,gap,radial,t,192.,.63);
    }
    if(abs(d)<rim){
        float s=d/rim;
        vec3 n=vec3(radial*s,sqrt(max(0.,1.-s*s)));
        vec2 uv=vec2(arc+.32*unit.y,.054*asin(s));
        bg=metal(n,uv);
        if(arc< -2.85)bg=mix(bg,metal(n,uv+vec2(tau,0)),smoothstep(2.85,3.12,-arc));
        bg*=.42+.58*smoothstep(-1.,-.55,s);
    }
    return bg;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float t=tau*fract(iTime/3.);
    vec3 c=vec3(0);
    for(int j=0;j<9;j++){
        vec2 p=(2.*(fragCoord+(vec2(j%3,j/3)-1.)/3.)-iResolution.xy)/iResolution.y;
        c+=(1./9.)*tonemapAgX(shot(p,t)*1.07/(1.+.17*dot(p,p)));
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1);
}
