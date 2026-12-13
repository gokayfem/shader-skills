// Velvet circuit | a seven-spot crossing a wet moss cushion
// @render time=0.21
const float RADIUS=.71;
const float GRID=.145;
const float WIND=.041;
const float PRESS=.127;
const float T=6.283185307;
float px;
float sq(float x){return x*x;}
float disc(float d){return 1.0-smoothstep(-px,px,d);}
float stick(vec2 p,vec2 a,vec2 b){
    vec2 v=b-a;
    return length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.0,1.0));
}
vec2 perp(vec2 v){return vec2(-v.y,v.x);}
vec2 project(vec2 p){return p*vec2(1,.64);}
float noiseV(vec2 p){
    vec2 i=floor(p),u=fract(p);
    u=u*u*(3.0-2.0*u);
    return mix(mix(hash12(i),hash12(i+vec2(1,0)),u.x),
               mix(hash12(i+vec2(0,1)),hash12(i+1.0),u.x),u.y);
}
// Each shoot remembers its last pass through the footprint by angular age.
vec4 motion(vec2 root,float t){
    float angle=dot(root,root)>1e-9 ? atan(root.y,root.x) : 0.0;
    float age=mod(t-angle+.64,T)-.64;
    float w=(1.0-smoothstep(.11,.39,abs(length(root)-RADIUS)))*
            smoothstep(-.64,-.24,age)*(1.0-smoothstep(.25,1.85,age));
    float gust=2.0*t+root.x*4.0+root.y*2.0;
    return foliageCombineWindContact(WIND*vec2(sin(gust),.6*cos(t+root.y*4.0)),
        .34*cos(gust),PRESS*w*perp(root)/RADIUS,w);
}
vec3 moss(vec2 p,float t,vec2 bug,float coc){
    vec2 cell=floor(p/GRID);
    float clump= noiseV(2.3*p)+.45*noiseV(5.1*p);
    vec3 c=vec3(.006,.024,.016)*(.3+noiseV(p*25.0));
    float shade=0.0, weight=.001;
    c*=weight;
    float aa=px;
    for(int y=-3;y<=3;y++) for(int x=-3;x<=3;x++){
        vec2 id=cell+vec2(x,y);
        vec3 r=hash32(id);
        vec2 base=(id+.12+.76*r.xy)*GRID;
        vec2 root=(base-vec2(0,.064))/vec2(1,.64);
        vec4 pose=motion(root,t);
        float lift=(.065+.079*r.z)*(1.0-.86*pose.w);
        vec2 crown=base+project(pose.xy)+vec2(0,lift-.064);
        vec2 q=p-crown;
        if(dot(q,q)>.063)continue;
        vec2 s=q-vec2(.049,-.032);
        shade+=exp(-90.0*dot(s,s))*lift;
        for(int j=0;j<15;j++){
            float k=float(j);
            vec2 rnd=hash22(id+vec2(k*37.0,137.0));
            float a=T*r.x+k*2.4+pose.z*(.32+.06*k)+.65*rnd.y;
            vec2 v=vec2(cos(a),sin(a));
            vec2 axis=project(v)*(.224-.0104*k)*(.72+.39*rnd.x);
            axis.y+=.003*k;
            float len=max(.003,length(axis));
            float h=dot(q,axis)/(len*len);
            if(h<0.0||h>1.0)continue;
            float u=dot(q,perp(axis))/len-.064*(rnd.y-.5)*sin(3.14159*h);
            float width=(.026+.018*rnd.y)*(1.0-.032*k)*sqrt(h)*(1.0-h)*2.6;
            float z=lift+.005*k-.042*h*h+.019*sin(4.0*h+rnd.y);
            if(abs(u)>width+aa)continue;
            float f=u/(width+.002);
            float facing=dot(v,vec2(-.8,.6));
            float ridge=exp(-sq(f*10.0));
            float glint=exp(-sq((f-.48+.27*sin(5.0*h+a))*5.0));
            float edge=smoothstep(.68,1.0,abs(f));
            float cells=noiseV(vec2(h*22.0,u*200.0)+id*3.0);
            float light=.16+.78*sq(.54+.44*facing+.43*f*sin(a+.7));
            vec3 albedo=mix(vec3(.008,.084,.066),vec3(.36,.47,.039),
                smoothstep(.34,1.59,.63*clump+.41*r.y+.28*h+.021*k-.43*pose.w));
            vec3 leaf=albedo*(.5+cells*.44)*(light+.43*ridge+.48*edge)
                     +vec3(.19,.31,.28)*glint*sq(rnd.x)*(.3+cells);
            leaf*= (.22+1.28*h)*(.38+.056*k)*(1.0-.62*pose.w);
            // Beads caught in the trough, in leaf coordinates
            if(rnd.x>.936 && k>5.0){
                vec2 b=vec2((h-.46)*len,u)/(.009+.006*rnd.y);
                float m=length(b);
                vec2 L=vec2(dot(axis,vec2(-.6,.8)),dot(perp(axis),vec2(-.6,.8)))/len;
                vec3 water=leaf*(.38+1.9*exp(-5.0*dot(b+.51*L,b+.51*L)));
                water+=vec3(.7,.89,1.0)*(.22*smoothstep(.6,1.0,m)+(4.2/(1.0+14.0*coc))*exp(-22.0/(1.0+11.0*coc)*dot(b-.49*L,b-.49*L)));
                leaf=mix(leaf,water,1.0-smoothstep(.77,1.1,m));
            }
            float alpha=1.0-smoothstep(width-aa,width+aa,abs(u));
            // Soft depth ordering across swaying leaves
            float coverage=alpha*smoothstep(.0,.005,len*min(h,1.0-h))*exp(99.0*(z-.112));
            c+=leaf*coverage;
            weight+=coverage;
        }
    }
    vec2 d=(p-bug-vec2(.047,-.053))*vec2(1,1.28);
    float shadow=smoothstep(.28,.58,length(d));
    float fleck=smoothstep(.21,.94,noiseV(1.44*p+1.1)+.21*noiseV(4.2*p));
    return c/weight*exp(-1.62*shade)*(.022+.978*shadow)*(.39+clump)*(.46+2.65*fleck);
}
// Glossy cuticle under a canopy opening. Environment lives in camera space.
vec3 lacquer(vec3 base, vec3 n,mat2 frame,float pits){
    n.xy=frame*n.xy;
    vec3 r=reflect(vec3(0,0,-1),n);
    float fres=.03+.28*pow(1.0-clamp(n.z,0.0,1.0),4.0);
    float sun=max(0.0,dot(n,normalize(vec3(-.64,.76,.67))));
    vec2 uv=r.xy+vec2(.46,-.61);
    float canopy=noiseV(uv*8.0)+.5*noiseV(uv*19.0);
    float sky=smoothstep(.16,.68,r.y+.3*r.z);
    float slot=1.0-smoothstep(.09,.15,abs(uv.x+.43*uv.y));
    vec3 env=vec3(.16,.24,.15)*(.3+canopy);
    env+=sky*vec3(.86,1.25,1.68)*(.27+1.64*smoothstep(.46,.96,canopy));
    env+=vec3(1,.93,.74)*exp(-8.0*dot(uv,uv))*(4.0+slot*110.0)*smoothstep(-.4,.1,r.z);
    return (base*(.14+1.21*sun)+env*fres)*(1.0-.26*pits);
}
vec3 limb(vec3 c,vec2 p,vec2 a,vec2 b,float w){
    float d=stick(p,a,b);
    c*=.32+.68*smoothstep(w,w+.026,stick(p,a+vec2(.008,-.012),b+vec2(.008,-.012)));
    float shine=exp(-sq((d-.46*w)/(.21*w+px)));
    return mix(c,vec3(.015,.007,.004)+vec3(.073,.067,.058)*shine,disc(d-w));
}
vec3 lady(vec2 p,float t,mat2 frame,vec3 c){
    if(dot(p,p)>.45)return c;
    float side=p.y<0.0?-1.0:1.0;
    vec2 q=vec2(p.x,abs(p.y));
    for(int i=0;i<3;i++){
        float k=float(i)-1.0;
        float phase=8.0*t+3.14159*(float(i)+step(0.0,p.y));
        // Alternating tripods, slow stance and faster swing
        float stride=.081*sin(phase+.25*sin(phase));
        float raised=smoothstep(-.32,.72,cos(phase));
        vec2 a=vec2(.139*k,.102),b=vec2(.217*k+.32*stride-.031,.232+.027*raised);
        vec2 foot=b+vec2(.068*k+.68*stride+.046,.105-.04*abs(k)-.033*raised);
        c=limb(c,q,a,b,.023);
        c=limb(c,q,b,foot,.012);
        vec2 toe=foot+vec2(.023+.013*k,.016);
        c=limb(c,q,foot,toe,.008);
        c=limb(c,q,toe,toe+vec2(.016,-.003),.005);
    }
    vec2 antenna=vec2(.399,.125+.022*sin(t*5.0+side));
    c=limb(c,q,vec2(.326,.053),antenna,.005);
    c=limb(c,q,antenna,antenna+vec2(.034,.017),.009);
    for(int i=0;i<3;i++){
        vec2 axes=vec2(.115,.129);
        vec2 center=vec2(.258,0);
        if(i==1){axes=vec2(.158,.195);center.x=.139;}
        if(i==2){axes=vec2(.297,.237);center.x=-.067;}
        vec2 e=(p-center)/axes;
        float d=(length(e)-1.0)*axes.y;
        if(i==2)d=max(d,p.x-.19+.61*p.y*p.y);
        if(d>px+.024)continue;
        c*=.07+.93*smoothstep(.0,.024,d);
        float z=sqrt(max(.0001,1.0-dot(e,e)));
        vec2 uv=vec2(e.x,abs(e.y));
        vec2 tex=e*20.0;
        vec2 hole=fract(tex)-.5+.55*(hash22(floor(tex))-.5);
        float pits=exp(-25.0*dot(hole,hole));
        vec3 n=normalize(vec3(e*vec2(.83,1)+.32*hole*pits,z));
        vec3 pigment=vec3(.008,.004,.003);
        if(i==0){
            float eye=length((uv-vec2(.32,.72))*vec2(1.3,1));
            if(eye<.28){
                vec2 pupil=(uv-vec2(.32,.72))*vec2(1.3,1)/.28;
                n=normalize(vec3(pupil.x,pupil.y*side,.64));
                pigment=vec3(.026)*noiseV(e*22.0);
            }
            pigment+=vec3(.73,.61,.39)*(1.0-smoothstep(.115,.15,length(uv-vec2(.61,.29))));
        }
        if(i==1){
            float ivory=min(length(uv-vec2(.21,.89))-.39,length(uv-vec2(.61,.55))-.22);
            pigment+=vec3(.98,.84,.56)*disc(.18*ivory);
        }
        if(i==2){
            float spot=min(length(uv-vec2(.03,.578))-.198,length(uv-vec2(-.562,.323))-.15);
            spot=min(spot,length(uv-vec2(.512,.54))-.133);
            spot=min(spot,length(uv-vec2(.681,0))-.179);
            spot+=.024*(noiseV(e*24.0)-.5);
            vec3 red=mix(vec3(.52,.009,.001),vec3(1.23,.084,.002),.52*z+.34*noiseV(e*4.0));
            pigment=mix(red,pigment,disc(.24*spot));
            pigment+=vec3(.86,.69,.42)*disc(.21*(length(uv-vec2(.749,.225))-.086));
            pigment*=.17+.83*smoothstep(.0,.006,q.y);
            n.y-=side*.34*exp(-sq(q.y/.009));
            n=normalize(n);
        }
        pigment*=.18+.82*smoothstep(0.0,.018,-d);
        if(i==2){
            float lip=exp(-sq((d+.007)/.004));
            n=normalize(n+vec3(.14*lip*e,0));
            pigment+=lip*vec3(.18,.028,.002);
        }
        c=mix(c,lacquer(pigment,n,frame,pits),disc(d));
    }
    return c;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=1.09*(2.0*fragCoord-iResolution.xy)/iResolution.y;
    px=1.57/iResolution.y;
    float t=T*fract(iTime/3.0);
    vec2 bug=project(RADIUS*vec2(cos(t),sin(t)));
    vec2 dir=normalize(project(vec2(-sin(t),cos(t))));
    mat2 frame=mat2(dir,perp(dir));
    // A tilted focus plane passes through the moving subject.
    float coc=smoothstep(.18,1.27,abs(p.y-bug.y+.28*(p.x-bug.x)));
    vec3 c=vec3(0);
    for(int i=0;i<12;i++){
        float a=float(i)*2.39996;
        vec2 aperture=vec2(cos(a),sin(a))*sqrt((float(i)+.5)/12.0);
        c+=moss(p+aperture*(.0016+.014*coc),t,bug,coc);
    }
    c/=12.0;
    c=lady(transpose(frame)*(p-bug)/1.24,t,frame,c);
    c*=2.55*exp(-.59*dot(p,p));
    fragColor=vec4(linearToSrgb(tonemapAgXPunchy(c))+ditherTPDF(fragCoord,0),1);
}
