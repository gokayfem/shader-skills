// Moving through staggered curtains of kelp below a shoal and a gliding manta.
// @render time=3.0
// @variant DEBUG_MODE=3
#define DEBUG_MODE 0 // 3 fronds, wildlife, shafts
const float CURRENT = 0.7;
const float SHAFTS = 0.8;

// Looking up into the refracted skylight. The same angular coordinate
// indexes the broad shadows and the finer pencils of scattered light.
float fall(float a,float b,float x){return 1.0-smoothstep(a,b,x);}
float sq(float x){return x*x;}
const vec2 SUN=vec2(.51,.79);
vec3 openWater(vec2 p,out float rays){
    float t=iTime;
    vec2 r=p-SUN;
    float a=r.x/(1.35-p.y);
    float v=valueNoise(vec2(a*5.0,.16*t))*.48+
            valueNoise(vec2(a*17.0+.21*t,.28*t))*.32+
            valueNoise(vec2(a*49.0,.31*t))*.14+
            valueNoise(vec2(a*117.0,.33*t))*.06;
    float glow=exp(-dot2(r*vec2(.94,1.12)));
    rays=sq(v)*exp(-.38*a*a)*smoothstep(-1.4,.88,p.y);
    float light=exp(1.57*(p.y-.93)-.38*sq(p.x+.2));
    vec3 c=vec3(.002,.031,.059)+vec3(.005,.247,.46)*light;
    c+=vec3(.03,.32,.42)*glow*glow;
    c+=vec3(.31,.96,1.05)*SHAFTS*rays*(.31+glow);

    // Sky transmission changes rapidly around the edge of Snell's window.
    vec3 ray=normalize(vec3(p,1.44));
    ray.yz=rot2(-.28)*ray.yz;
    vec2 q=ray.xz*4.1/max(.42,ray.y);
    vec2 slope=vec2(0);
    mat2 turn=rot2(.78);
    mat2 basis=mat2(1.);
    float amp=.182;
    for(int i=0;i<5;i++){
        vec3 w=valueNoiseD(q+vec2(.21,-.14)*t);
        slope+=amp*(w.yz*basis);
        q=turn*q*2.07+vec2(2.,3.)+.32*w.x;
        basis=turn*basis;
        amp*=.71;
    }
    vec3 n=normalize(vec3(slope.x,1.,slope.y));
    float f=dot(n,ray);
    float window=smoothstep(.60,.72,f);
    float wave=smoothstep(.42,.84,ray.y);
    vec2 sparkle=r+1.8*slope;
    vec3 sky=vec3(.33,.66,.63)*(.24+glow)+vec3(4.,3.9,2.8)*exp(-22.*dot2(sparkle));
    c=mix(c,c*(.4+.36*f)+sky*window,wave);
    return c+vec3(2.2,1.91,1.39)*exp(-12.*dot2(r));
}

// Blades grow upward from staggered joints on a shared stipe. Measure
// their width across the local tangent and rotate the lamina about its rib.
float stemX(float u,float phase,float scale){
    return scale*(currentBend(u,.48*CURRENT,phase)+.092*CURRENT*u*sin(7.*u+phase*.24));
}
vec4 kelpCurtain(vec2 p,float layer,float px,float rays,vec3 water){
    vec4 bed=vec4(0);
    float z=layer/3.;
    float scale=.29+.21*layer+.061*layer*layer;
    float spacing=.39*scale;
    // Preserve clearance for the outer tips at full extension.
    if(layer>1.5)p.x-=sign(p.x)*.095;
    p.x+=.085*sin(.33*iTime)*scale;
    float aa=px*(1.+2.6*sq(1.-z));
    for(int k=-3;k<=3;k++){
        float id=floor(p.x/spacing)+float(k);
        vec3 h=hash32(vec2(id,layer+4.));
        float root=(id+.18+.64*h.x)*spacing;
        if(abs(p.x-root)>1.15*scale)continue;
        float bank=smoothstep(.41+.47*z,1.25+.25*z,abs(root));
        float height=.08+.35*h.y+bank*(1.4+1.98*h.z)+.09*layer;
        if(layer>1.5 && abs(root)<1.12)continue;
        float y=p.y+1.08+.24*layer;
        if(y>height+scale*.76)continue;
        float phase=.59*iTime+.78*root+1.6*h.z;
        float u=clamp(y/height,0.,1.);
        float x=p.x-root-stemX(u,phase,scale);
        float radius=(.008-.005*u)*scale;
        float cover=fall(-aa,aa,max(abs(x)-radius,y-height));
        float light=(.31+.69*u)*(.47+2.8*SHAFTS*rays);
        vec3 dark=vec3(.002,.016,.014);
        vec3 gold=vec3(.43,.31,.052)*light;
        vec4 plant=vec4(dark+gold*.18*smoothstep(-radius,radius,-x),1)*cover;
        float pitch=(.092+.045*h.x)*scale;
        float row=y/pitch;
        for(int j=-1;j<=8;j++){
            float r=floor(row)-float(j);
            vec3 g=hash32(vec2(r+91.*layer,id+71.));
            float joint=r+.53*(g.y-.5);
            float b=joint*pitch/height;
            if(b<0. || b>1.)continue;
            float len=scale*(.32+.42*g.z);
            float s=(row-joint)*pitch/len;
            if(s<-.03 || s>1.03)continue;
            float l=clamp(s,0.,1.);
            float side=mod(r,2.)*2.-1.;
            float base=root+stemX(b,phase,scale);
            float wave=6.28*g.x+CURRENT*(1.+z*.56)*sin(phase-3.*l+b);
            float arc=side*(.14+.25*g.y)*l*(1.68-l);
            float sway=l*(.053*sin(wave+8.*l)+.11*CURRENT*sin(phase-2.*l));
            float dx=p.x-base-scale*(arc+sway);
            if(abs(dx)>.09*scale)continue;
            float twist=wave+4.5*l+1.17*sin(5.*l+4.*g.z);
            float roll=cos(twist);
            float outline=sqrt(max(0.,4.*l*(1.-l)));
            float hem=.089*sin(48.*l+wave)+.053*sin(87.*l+side)+.042*sin(139.*l+wave);
            float width=scale*(.014+.034*g.x)*outline*(.21+.79*abs(roll)+hem);
            width*=.84+.24*valueNoise(vec2(l*18.,joint));
            float dist=max(abs(dx)-width,max(-s,s-1.)*len);
            float bulb=length(vec2(dx,(s-.033)*len*.65));
            dist=min(dist,bulb-(.006+.008*g.y)*scale);
            float alpha=fall(-aa,aa,dist);
            float v=clamp(dx/(width+.001),-1.,1.);
            float rib=exp(-18.*abs(v));
            float structure=valueNoise(vec2(v*7.+.52*sin(27.*l),l*4.+joint));
            float fibers=valueNoise(vec2(v*19.+.8*sin(38.*l),l*11.+id));
            float crease=sin(44.*l+wave+4.*abs(v));
            float facing=abs(roll+.28*v+.16*crease);
            float depth=(.73-.42*g.y+.34*structure+.26*fibers+.22*rib)/(.14+facing);
            vec3 transmit=exp(-vec3(1.27,1.46,3.85)*depth);
            float edge=smoothstep(.6,1.,abs(v));
            vec3 blade=dark+gold*transmit*(.82+.21*crease+1.22*edge);
            blade+=vec3(.025,.084,.056)*light*pow(max(0.,sin(twist+.41*v+.19*crease)),12.)*structure;
            blade+=gold*(.23*rib+.5*exp(-sq(bulb/(.008*scale))));
            blade*=.6+.4*smoothstep(0.,.22,l);
            plant=mix(plant,vec4(blade,1.),alpha);
        }
        float fog=mix(.76,.016,z)*(.62+.38*h.z);
        plant.rgb=mix(plant.rgb,water*plant.a,fog);
        bed=bed*(1.-plant.a)+plant;
    }
    return bed;
}

// Project a swept foil into the image. X is distance along the span.
// Delayed tip rotation bends the leading edge out of the image plane.
// Z relief below is in the same units as span before foreshortening.
vec4 mantaShape(vec2 p,float px){
    float t=iTime;
    float phase=1.32*t+.21*sin(.77*t);
    float beat=sin(phase-1.18*abs(p.x));
    float bank=.062+.08*sin(.67*t);
    float x=abs(p.x)*(1.+sign(p.x)*.085+.16*sq(beat)*abs(p.x));
    float bend=.57*x*x*beat+bank*p.x;
    float pitch=.86;
    float y=(p.y+.56*bend)/pitch;
    float lead=.306-.091*smoothstep(.127,.274,x)-.219*(sqrt(.004+x*x)-.041)+.129*x*x;
    float chord=.54*pow(max(0.,1.-x),1.16)+.162*exp(-sq(x/.267));
    chord+=.019*sin(10.*x+phase-.8)*x*max(0.,1.-x);
    float aft=lead-chord;
    float wing=max(x-1.,max(y-lead,aft-y)*pitch);
    float u=clamp((y-aft)/max(chord,.001),0.,1.);
    float body=exp(-sq(x/.196));
    float h=sqrt(max(0.,4.*u*(1.-u)))*(.033*chord+.105*body);
    float z=bend+h*(.54+.89*u);
    float wingFold=sin(28.*x+5.*u+phase);
    z+=.009*wingFold*chord*sin(PI*u)+.011*sqrt(max(0.,chord))*sin(PI*u*2.);
    z+=.016*exp(-sq((x-.18)/.051)-sq((y-.179)/.087));
    float hornY=clamp((y-.228)/.206,0.,1.);
    float curl=.128+.021*sin(PI*hornY)-(.032+.009*sin(t*1.32))*hornY;
    float hornX=x-curl;
    float horn=sdSegment(vec2(hornX,y),vec2(0,.228),vec2(0,.434))-
               (.047-.027*hornY);
    float pelvic=sdSegment(vec2(x,y),vec2(.054,-.311),vec2(.036,-.413))
                 -mix(.008,.068,smoothstep(-.42,-.312,y));
    float whip=.196+.111*sin(.88*t);
    float tail=sdQuadraticBezier(p,vec2(0,-.302),vec2(-.019,-.645),vec2(whip,-.935))-
            mix(.0032,.012,smoothstep(-.87,-.265,p.y));
    float d=min(min(wing,horn),min(pelvic,tail));
    float alpha=fall(-px,px,d);
    float mouth=y-.258+1.12*x*x;
    float jaw=fall(.097,.135,x);
    z+=.013*jaw*exp(-sq((mouth+.022)/.022));
    float slit=0.,lip=0.;
    for(int i=0;i<5;i++){
        float r=float(i);
        float g=y-.15+.043*r+3.7*sq(x-.077)+.046*x-.0016*r*r;
        float span=fall(.029,.071-.005*r,abs(x-.107+.006*r));
        slit+=span*exp(-sq(g/(.004+.004*span)));
        lip+=span*exp(-sq((g+.012)/.01));
    }
    z+=.0039*lip-.0028*slit;
    z+=.005*exp(-sq((x-.052)/.036))*body;
    vec3 normal=normalize(vec3(-dFdx(z)/px,-dFdy(z)/px,1.));
    float facing=clamp(dot(normal,normalize(vec3(.71,.72,.08))),0.,1.);
    vec2 skin=vec2(sign(p.x)*x,y);
    float mottling=valueNoise(skin*19.)+.43*valueNoise(skin*74.);
    float stripe=abs(y-.012-.24*x+.015*mottling);
    float mark=x+.28*abs(y)+.049*mottling-.095*exp(-sq(stripe/.052));
    float belly=fall(.192,.366,mark)*smoothstep(.06,.28,u)*fall(.91,.985,u);
    belly*=.64+.36*fall(.223,.258,mark);
    vec2 stipple=skin*vec2(23.,28.);
    vec3 dots=hash32(floor(stipple));
    float fleck=fall(.054,.219,length(fract(stipple)-(.24+.52*dots.xy)))*
                smoothstep(.43,.74,dots.z)*fall(-.138,.018,y)*smoothstep(.015,.106,x+.09*dots.z);
    vec3 ink=vec3(.003,.019,.034);
    float ridge=exp(-sq((u-.88-.049*wingFold)/.084));
    ink+=vec3(.016,.044,.056)*(.19+.81*ridge)*(.42+mottling);
    vec3 base=mix(ink,vec3(.242,.405,.438)*(1.-.9*fleck),belly);
    vec3 c=base*(.25+.81*facing+.29*normal.z)*(.78+.24*mottling);
    c*=1.-.94*slit;
    c+=vec3(.009,.027,.038)*ridge*(.57+.53*wingFold);
    c*=.92+.16*valueNoise(128.*skin);
    c+=vec3(.05,.11,.105)*lip;
    c+=vec3(.022,.082,.118)*sq(facing)*(.45+.65*mottling);
    c+=vec3(.11,.195,.19)*pow(max(0.,1.-normal.z),3.);
    c=mix(c,ink*.38,jaw*fall(.008,.011+.016*jaw,abs(mouth)));
    if(horn<wing){
        float fold=hornX/(.047-.027*hornY);
        fold+=.17*sin(6.*hornY);
        vec3 scroll=mix(ink,vec3(.15,.31,.31),exp(-sq((fold+.52)/.29)));
        scroll+=vec3(.045,.083,.092)*exp(-sq((fold-.41)/.21))*hornY;
        scroll*=.56+.44*hornY;
        c=mix(c,scroll,smoothstep(.205,.286,y));
    }
    float eye=length((vec2(x,y)-vec2(.174,.237))*vec2(.95,1.2));
    c=mix(c,ink,fall(.011,.023,eye));
    c+=vec3(.067,.14,.135)*exp(-sq((eye-.015)/.004));
    if(min(tail,pelvic)<wing && y<-.29)
        c=ink+vec3(.006,.017,.022)*body*exp(-sq((x-.056)/.023));
    c+=vec3(.22,.34,.29)*exp(-168.*abs(d))*smoothstep(-.08,.29,y);
    return vec4(c,alpha);
}

vec3 expose(vec2 fragCoord){
    vec2 p=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float px=2./iResolution.y;
    float t=iTime;
    float rays;
    vec3 water=openWater(p,rays);
    vec2 centerRay=vec2(-.071+.079*sin(.32*t),.208+.048*sin(.94*t));
    vec2 hero=rot2(-.204-.065*sin(.69*t))*(p-centerRay)/1.02;
    vec4 manta=mantaShape(hero,px/1.02);
    float shadow=exp(-sq((hero.x+.28*hero.y)/.48))*smoothstep(0.,.26,-hero.y);
    vec3 col=water*(1.-.36*shadow);
    col+=vec3(.004,.039,.044)*exp(-sq((p.x-.38)/.41)-sq((p.y+.51)/.59));
    float mask=0.,animals=0.;
    for(int i=0;i<4;i++){
        float z=float(i);
        vec4 kelp=kelpCurtain(p,z,px,rays,water);
        col=col*(1.-kelp.a)+kelp.rgb;
        mask=max(mask,kelp.a);
        if(i==1) col=mix(col,manta.rgb+water*.018,manta.a);
    }
    for(int j=0;j<26;j++){
        vec3 h=hash32(vec2(float(j),31.));
        float swim=.11*sin(.44*t);
        // A golden-angle disk keeps neighbors apart. Shear its long
        // axis along a traveling wave so the school turns head first.
        float angle=2.399963*float(j);
        vec2 school=sqrt((float(j)+.4)/26.)*vec2(cos(angle),sin(angle));
        float along=.395+.388*school.x+.028*(h.x-.5);
        float beat=sin(t*6.+9.*h.x);
        vec2 center=vec2(-.956+along+swim,-.437+.153*school.y+.043*h.y
                          +.061*sin(5.*along-t)+.137*along+.009*beat);
        float size=.019+.028*h.z;
        vec2 q=rot2(-.12-.14*cos(5.*along-t))*(p-center)/size;
        q.y+=.11*beat*smoothstep(.2,1.2,-q.x);
        float body=length(q*vec2(1.14,2.96))-1.;
        float fin=max(abs(q.y)+.69*(q.x+.54),-q.x-1.04-.58*abs(q.y));
        fin=max(fin,abs(q.y)-.43);
        float dorsal=max(abs(q.x+.28+.35*q.y)+.58*q.y-.25,abs(q.y-.23)-.16);
        fin=min(fin,dorsal);
        float fish=fall(-px,px,size*min(body*.4,fin));
        animals=max(animals,fish);
        vec3 silver=vec3(.011,.076,.099)+vec3(.27,.42,.36)*smoothstep(-.03,.32,q.y)*(.55+.44*beat);
        silver*=1.-.91*fall(.05,.13,length(q-vec2(.54,.083)));
        col=mix(col,mix(water,silver,.73+.26*h.z),fish);
    }
    for(int i=0;i<2;i++){
        float z=float(i);
        vec2 silt=p*(23.-13.*z)+vec2(.19*t,-.17*t)+.31*sin(p.yx*2.+.44*t);
        vec3 mote=hash32(floor(silt));
        float dust=exp(-(168.-99.*z)*dot2(fract(silt)-(.28+.44*mote.xy)));
        col+=vec3(.41,.57,.38)*smoothstep(.61,.99,mote.z)*dust*(.18+rays)*(.72-.47*z)*(1.-.81*manta.a);
    }
#if DEBUG_MODE == 3
    col=vec3(mask,max(animals,manta.a),rays);
#endif
    return tonemapNeutral(col);
}

void mainImage(out vec4 fragColor,in vec2 fragCoord){
    // Rotated grid in pixel units keeps the fine fins and hems stable.
    vec2 offset=vec2(.375,.125);
    vec3 sum=vec3(0);
    for(int i=0;i<4;i++){
        sum+=expose(fragCoord+offset);
        offset=vec2(offset.y,-offset.x);
    }
    fragColor=vec4(linearToSrgb(sum*.25),1.);
}
