// Lockets | Lamprocapnos
// @render time=0.35
#define DEBUG_MODE 0
const float SWAY=.135;
float phase;
// Bud closure and individual growth variation for the current flower.
float age,seed;
float branch(float x){
    return .805-.157*(x+.22)*(x+.22)+.031*sin(phase-.8*x)+.012*sin(6.*x);
}
vec3 garden(vec2 p){
    p.x+=.022*sin(phase+p.y);
    float a=valueNoise(p*2.45+8.)+.51*valueNoise(p*4.8)+.14*valueNoise(p*10.);
    float sun=exp(-1.3*dot(p+vec2(1.4,-.8),p+vec2(1.4,-.8)));
    vec3 c=vec3(.002,.009,.014)+vec3(.013,.061,.052)*a*a*a+sun*vec3(.45,.38,.13)*a;
    for(int i=0;i<72;i++){
        vec2 h=hash22(vec2(i,27));
        vec2 v=p-(h-.5)*vec2(4,2.5);
        float r=.018+.155*hash12(h*42.);
        float b=length(v)/r;
        c+=mix(vec3(.041,.15,.17),vec3(2.8,1.92,.72),sun)*h.y*h.y*(1.-smoothstep(.67,1.35,b))*(.66+.48*b);
    }
    // Out-of-focus blades in the near field.
    for(int i=0;i<9;i++){
        vec2 h=hash22(vec2(33,i));
        vec2 v=rot2(h.y*2.4-1.2)*(p-vec2(4.*h.x-2.,-1.29+.27*h.y));
        float a=length(vec2(v.x+.14*v.y*v.y,v.y*.25));
        c=mix(c,vec3(.014,.049,.024)*(.3+h.x),1.-smoothstep(.045,.218,a));
    }
    return c;
}
// Two enclosing petals, recurved lips, inner white keels and stalk.
vec2 bloom(vec3 p){
    float y=p.y;
    float x=abs(p.x);
    float a=smoothstep(.58,1.12,y);
    float lobe=.202-.062*age;
    vec3 b=vec3(x-lobe+.116*a,y-.59+.043*p.x*sin(seed+1.),p.z+.05*p.x);
    b.x*=1.+.27*a;
    float rib=sin(46.*b.x+3.*sin(y*5.)+seed);
    float d=length(b*vec3(1.,.66,1.13))-.295+.0017*rib+.0016*sin(35.*y+p.x*11.);
    float reach=.355-.26*age+.036*sin(seed+p.x*3.);
    float u=clamp((x-.108)/reach,0.,1.);
    float lip=1.033+.092*sin(3.14*u)-(.124+.06*sin(seed+2.*p.x))*u*u*u;
    float curl=length(vec3(x-.108-reach*u,y-lip,(p.z+.066*u)*.61))-.12*(1.-u)-.007;
    d=smin(d,curl+.13*age,.091);
    float k=y+.26*age;
    float white=length(vec3(x-.043-.012*sin(13.*k),(k-1.172)*.39,p.z*.81))-.095+.004*sin(k*28.);
    float stem=length(vec2(p.x-.056*sin(8.*y),p.z))-.015-.029*smoothstep(.16,.36,y);
    stem=max(stem,abs(y-.18)-.211);
    return stem<min(d,white)?vec2(stem,1):white<d?vec2(white,2):vec2(d,3);
}
vec3 shade(vec3 p,vec3 n,float id,vec3 sunDir,vec3 restN){
    vec3 l=normalize(vec3(-.84,-.63,-.46));
    float visibility=1.;
    float h=.009;
    for(int i=0;i<15;i++){
        float d=bloom(p+h*sunDir).x;
        visibility=min(visibility,clamp(5.*d/h,0.,1.));
        h+=clamp(d,.009,.065);
    }
    float rim=1.-clamp(n.z,0.,1.);
    float x=abs(p.x),y=p.y;
    float flow=(x-.16)*(.93+1.8*(y-.64)*(y-.64))+.03*sin(5.7*y+2.*x)+.013*valueNoise(p*10.);
    if(id==2.) flow=p.x+.009*sin(15.*y);
    vec2 st=vec2(flow+seed,y+.16*p.z);
    vec3 fiber=valueNoiseD(st*vec2(86,16));
    vec3 cells=valueNoiseD(st*147.);
    float vein=valueNoise(st*vec2(33.,4.7));
    n=normalize(n+vec3(.052*sign(p.x)*fiber.y,.012*fiber.z,0)+.044*vec3(cells.yz,0));
    float ndl=dot(n,l);
    float edge=smoothstep(.33,.54,x)+smoothstep(.84,1.22,y);
    vec3 base=mix(vec3(.87,.002,.053),vec3(1.,.225,.335),clamp(edge*.72+.31*vein,0.,1.));
    base*=.71+.19*fiber.x+.26*cells.x;
    if(id==1.) base=vec3(.155,.221,.034);
    if(id==2.) base=mix(vec3(.49,.06,.12),vec3(1.,.93,.78),smoothstep(1.01,1.173,y+.26*age))*(1.29+.39*fiber.x);
    if(id==3.) {
        float ridge=abs(sin(91.*flow+2.*valueNoise(st*23.)));
        base+=vec3(.14,.045,.036)*(1.-smoothstep(.05,.36,ridge))*vein;
    }
    float occlusion=clamp(.44+9.*bloom(p+restN*.063).x,.22,1.);
    float gloss=max(0.,dot(n,normalize(l+vec3(0,0,1))));
    vec3 illumination=vec3(.184,.16,.247)*(1.+.52*n.x)+vec3(2.7,2.08,1.22)*visibility*max(0.,ndl);
    vec3 c=base*illumination*occlusion;
    c+=base*vec3(2.4,1.22,.77)*pow(max(0.,.5+.5*ndl),2.)*(.54+2.15*rim)*(.45+.55*visibility);
    c+=vec3(1,.89,.69)*visibility*(.13*pow(gloss,14.)+.58*pow(gloss,85.));
    c+=vec3(.15,.25,.32)*pow(max(0.,dot(n,normalize(vec3(.78,-.3,.55)))),14.)*.18;
    return c;
}
// Pin spherical caps to the actual corrugated petal, then intersect in world space.
vec3 dew(vec3 c,vec2 pixel,vec3 p,mat3 frame,vec2 pose,float flatten){
    for(int i=0;i<12;i++){
        vec2 h=hash22(vec2(float(i)+3.,seed+5.));
        vec2 xy=vec2((h.x-.5)*.64,.34+.459*h.y);
        float r=.007+.016*h.x*h.y;
        if(i==0){xy=vec2(-.183,.627); r=.052;}
        if(i==1){xy=vec2(.263,.507); r=.031;}
        if(i==2){xy=vec2(-.159,.735); r=.019;}
        if(seed>0.) {xy.x*=-.92; xy.y-=.075; r*=.62;}
        if(seed>5.) {xy.y+=.123; r*=.78;}
        if(i>=3 && length(xy-vec2(-.183,.627))<.089) continue;
        if(abs(xy.y-p.y)>r*1.36 || bloom(vec3(xy,0)).x>-.04) continue;
        float lo=0.,hi=.34;
        for(int k=0;k<10;k++){
            float z=.5*(lo+hi);
            if(bloom(vec3(xy,z)).x>0.) hi=z; else lo=z;
        }
        vec3 center=foliageDeformPoint(vec3(xy,lo),vec3(0),frame,1.42,pose,flatten);
        vec2 offset=(pixel-center.xy)/r;
        float d=length(offset);
        if(d>1.28) continue;
        float depth=foliageDeformPoint(p,vec3(0),frame,1.42,pose,flatten).z-center.z;
        if(depth>r) continue;
        c*=.43+.57*smoothstep(.95,1.28,d);
        if(d>=1.) continue;
        float z=sqrt(1.-d*d);
        if(r*z<depth) continue;
        vec3 n=vec3(offset,z);
        vec3 ref=reflect(vec3(0,0,-1),n);
        float fres=.022+.978*pow(1.-clamp(n.z,0.,1.),5.);
        vec3 sky=mix(vec3(.03,.09,.08),vec3(3.,4.,5.),smoothstep(.03,.68,-ref.y));
        float glint=max(0.,dot(ref,normalize(vec3(-.68,-.65,.35))));
        vec3 focus=vec3(1.9,.43,.17)*pow(max(0.,dot(n,normalize(vec3(.58,.59,.46)))),14.);
        c=mix(c*(.81+1.6*d*d)+focus,sky,fres)+vec3(8.,7.,5.)*pow(glint,34.);
    }
    return c;
}
vec3 photo(vec2 uv){
    vec3 c=garden(uv);
    float dy=branch(uv.x)-uv.y;
    float w=(.025-.008*uv.x)*(1.+.045*sin(18.*uv.x));
    if(abs(dy)<w){
        float u=dy/w;
        float thread=valueNoise(vec2(uv.x*24.,u*7.));
        vec3 bark=mix(vec3(.065,.007,.012),vec3(.211,.224,.027),smoothstep(-.42,.53,u));
        c=bark*(.29+1.39*pow(.5-.5*u,2.))*(.59+.93*thread)
          +vec3(.81,.71,.14)*pow(.5-.5*u,6.)+.054*exp(-33.*(u+.46)*(u+.46));
    }
    for(int i=0;i<4;i++){
        float j=float(i); seed=j*4.2; age=j*j*j/27.;
        float x=i==0?-.939:i==1?.194:i==2?.996:1.495;
        float scale=i==0?1.:i==1?.858:i==2?.57:.414;
        vec2 v=vec2(uv.x-x,branch(x)-uv.y)/scale;
        // A tapered bract covers the pedicel joint.
        vec2 leaf=rot2(.47+.21*sin(j*3.+phase))*v;
        float u=clamp((leaf.x+.024)/(.21+.041*cos(seed)),0.,1.);
        float h=leaf.y+.028*sin(4.*u);
        float wLeaf=.039*pow(max(0.,sin(3.1415926*u)),.76)*(1.39-u);
        if(abs(h)<wLeaf){
            float z=h/max(wLeaf,.0001);
            float veins=valueNoise(vec2(u*18.+abs(z)*4.,z*3.));
            c=mix(vec3(.043,.013,.008),vec3(.45,.66,.083),u)*
                (.71-.36*z+.28*veins+.38*exp(-66.*z*z));
        }
        if(abs(v.x)>.79||v.y<.006||v.y>1.5) continue;
        float t=phase-.39*j;
        vec2 pose=vec2(SWAY*(sin(t)+.26*sin(2.*t)),.27*sin(t-.78)+.54*cos(3.*j));
        mat3 frame=foliageWindFrame(vec3(0,1,0),vec3(1,0,0));
        float flatten=.022*(1.-cos(2.*t));
        vec3 p=foliageRestPoint(vec3(v,0),vec3(0),frame,1.42,pose,flatten);
        vec3 ray=foliageRestPoint(vec3(v,1),vec3(0),frame,1.42,pose,flatten)-p;
        // Along this orthographic ray the axial coordinate is constant.
        // The inverse is affine here, so these two samples suffice for every step.
        p+=.68*ray;

        for(int k=0;k<92;k++){
            vec2 hit=bloom(p);
            if(hit.x<.00065){
                vec2 e=vec2(.001,0);
                vec3 n=normalize(vec3(bloom(p+e.xyy).x-bloom(p-e.xyy).x,bloom(p+e.yxy).x-bloom(p-e.yxy).x,bloom(p+e.yyx).x-bloom(p-e.yyx).x));
                vec3 restN=n;
                n=foliageDeformNormal(p,n,vec3(0),frame,1.42,pose,flatten);
                vec3 light=normalize(vec3(-.84,-.63,-.46));
                // Linearize the shadow ray at the surface, including roll shear.
                vec3 world=foliageDeformPoint(p,vec3(0),frame,1.42,pose,flatten);
                vec3 ld=foliageRestPoint(world+light*.01,vec3(0),frame,1.42,pose,flatten)-p;
                c=shade(p,n,hit.y,normalize(ld),restN);
                if(hit.y==3. && i<3) c=dew(c,v,p,frame,pose,flatten);
                if(DEBUG_MODE==2) c=.5+.5*n;
                if(DEBUG_MODE==3) c=hit.y==1.?vec3(.1,.6,.1):hit.y==2.?vec3(1):vec3(.7,.04,.07);
                break;
            }
            p-=ray*.65*hit.x;
            if(dot(p,ray)<-.67) break;
        }
    }
    return c;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=TAU*fract(iTime/3.);
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 col=vec3(0);
    for(int i=0;i<4;i++){
        vec2 offset=rot2(1.5707963*float(i))*vec2(.25,.75);
        vec3 sampleColor=photo(uv+offset/iResolution.y);
        col+=.25*pow(max(tonemapAgX(sampleColor*1.43),vec3(0)),vec3(1.25));
    }
    fragColor=vec4(linearToSrgb(col),1);
}
