// A passenger in the rye
// @render time=1.2
#define DEBUG_MODE 0
const float WIND = 0.24;
const float ROLL = -0.59;
const float SPAN = 4.8;
const vec3 ROOT = vec3(-2.35,-0.4,0);
const mat3 F = mat3(vec3(0,0,-1),vec3(0,1,0),vec3(1,0,0));
float bell(float x){return exp(-x*x);}
float cover(float d,float w){return 1.0-smoothstep(-w,w,d);}
vec3 meadow(vec2 p,float t){
    float sun=bell(length((p-vec2(-.84,.75))*vec2(.67,1.0)));
    vec3 c=mix(vec3(.001,.012,.018),vec3(.28,.29,.066),sun);
    for(int i=0;i<31;i++){
        vec3 r=hash33(vec3(float(i),13,7));
        float x=p.x+2.8-5.6*r.x+(r.y-.5)*2.7*p.y+.055*sin(t+5.0*r.x);
        c=mix(c,mix(vec3(.002,.018,.021),vec3(.086,.16,.035),r.z)*(.27+sun),.76*bell(x/(.04+.32*r.y)));
    }
    for(int i=0;i<88;i++){
        vec3 r=hash33(vec3(float(i),5,38));
        vec2 q=p-(r.xy-.5)*vec2(4.1,2.5)+vec2(.022*sin(t+r.z*5.0),0);
        float d=length(q)-.016-.137*r.z;
        float w=.019+.055*r.x;
        c+=mix(vec3(.22,.57,.53),vec3(1,.69,.28),sun)*(.04+.75*pow(r.z,5.0))*
            (cover(d,w)+.18*bell(d/w))*(.13+sun*sun);
    }
    c+=vec3(.37,.176,.042)*sun*sun*sun;
    return c;
}
vec3 blade(float x,float y,vec2 pose,float f){
    return foliageDeformPoint(ROOT+vec3(x,y,-.38*y*y),ROOT,F,SPAN,pose,f);
}
vec3 surfaceN(float x,float y,vec2 pose,float f,float rib){
    vec3 point=ROOT+vec3(x,y,-.38*y*y);
    vec3 normal=normalize(vec3(0,.76*y+rib,1));
    return foliageDeformNormal(point,normal,ROOT,F,SPAN,pose,f);
}
float lineDist(vec2 p,vec2 a,vec2 b){
    vec2 v=b-a;
    return length(p-a-v*clamp(dot(p-a,v)/max(1e-8,dot(v,v)),0.0,1.0));
}
float spot(vec3 n,vec3 dir,float size){
    return cover(distance(n,normalize(dir))-size,.016);
}
vec3 beetle(vec2 p,vec3 col,mat3 basis,float t,float px,vec2 pose,float f,vec3 pos,float seat){
    vec3 rd=transpose(basis)*vec3(0,0,-1);
    vec3 ro=transpose(basis)*vec3(p,0);
    vec3 l=transpose(basis)*normalize(vec3(-.72,.65,.23));
    // Tarsi stay on the exact bent surface. Tibiae reach out from the thorax.
    for(int i=0;i<8;i++){
        float side=i<4?1.0:-1.0;
        float j=mod(float(i),4.0)-1.0;
        float reach=.31*j+.018;
        float across=side*(.323-.048*j*j);
        vec2 a=(basis*vec3(.19*j,side*.12,.083)).xy;
        vec2 b=(basis*vec3(.259*j+.014,side*(.293-.036*j*j),.124+.027*j)).xy;
        vec2 c=blade(seat+reach,across,pose,f).xy-pos.xy;
        vec2 d=blade(seat+reach+.068*sign(j+.25),across*.985,pose,f).xy-pos.xy;
        float w=.018;
        if(j>1.5){
            a=(basis*vec3(.41,side*.057,.11)).xy;
            b=a+vec2(.065,side*.072+.024*sin(t*2.0+side));
            c=b+vec2(.065,side*.04-.022*cos(t*2.0));
            d=c+vec2(.017,.005);
            w=.004;
        }else{
            col*=1.0-.68*cover(min(lineDist(p,c,d),lineDist(p,c,b+vec2(.024,-.08)))-.01,.021);
        }
        vec2 knee=mix(b,c,.25)+vec2(.009,-.002);
        vec2 ankle=mix(c,d,.46)-vec2(.001,.004);
        float dist=min(lineDist(p,a,b)-w,lineDist(p,b,knee)-.73*w);
        dist=min(dist,lineDist(p,knee,c)-.53*w);
        dist=min(dist,min(lineDist(p,c,ankle)-.41*w,lineDist(p,ankle,d)-.32*w));
        dist=min(dist,min(length(p-b)-w*.98,length(p-c)-w*.65));
        if(j<1.5){
            vec2 claw=vec2(.016*sign(j+.25),.009);
            dist=min(dist,min(lineDist(p,d,d+claw),lineDist(p,d,d+claw*vec2(1,-1)))-.003);
            dist=min(dist,length(p-ankle)-w*.51);
        }else dist=min(dist,length(p-d)-.007);
        vec3 chitin=vec3(.013,.006,.003)+vec3(.18,.087,.033)*bell((dist+.004)/.0023)*smoothstep(-.11,.16,p.y-c.y);
        chitin+=vec3(.35,.34,.31)*bell(length(p-b+vec2(.006,-.006))/(.33*w));
        col=mix(col,chitin,cover(dist,px));
    }
    float best=2.0;
    for(int i=0;i<5;i++){
        vec3 center=vec3(-.055,0,.087), r=vec3(.34,.29,.279);
        if(i==1){center=vec3(.22,0,.09);r=vec3(.158,.218,.17);}
        if(i==2){center=vec3(.36,0,.086);r=vec3(.105,.121,.095);}
        if(i>=3){center=vec3(.375,i==3?-.102:.102,.106);r=vec3(.056,.038,.047);}
        vec3 o=(ro-center)/r,v=rd/r;
        float b=dot(o,v),a=dot(v,v),h=b*b-a*(dot(o,o)-1.0);
        if(h<0.0)continue;
        float hit=(-b-sqrt(h))/a;
        vec3 q=o+v*hit;
        if(hit>best || q.z<-.22)continue;
        best=hit;
        vec3 ns=vec3(q.x,abs(q.y),q.z);
        float black=max(spot(ns,vec3(.49,.39,.8),.209),spot(ns,vec3(-.35,.68,.64),.23));
        black=max(black,max(spot(ns,vec3(.08,.96,.23),.165),spot(ns,vec3(-.89,0,.45),.23)));
        vec3 base=mix(vec3(.91,.038,.003),vec3(.006,.003,.002),black);
        if(i>0)base=mix(vec3(.004,.003,.002),vec3(.94,.82,.53),
            spot(ns,i==1?vec3(.48,.71,.52):vec3(.5,.33,.83),i==1?.52:.19));
        if(i>=3)base=vec3(.002,.003,.002);
        vec2 shell=vec2(q.x,q.y+.36*q.z);
        float pores=valueNoise(shell*92.0);
        vec3 pit=valueNoiseD(shell*64.0+valueNoise(shell*33.0)*.57);
        vec3 n=normalize(normalize(q/r)+vec3(pit.yz,0)*.016);
        float rim=bell((q.z+.147)/.047);
        float seam=bell(q.y/.018);
        if(i==0){
            base*=1.0-.88*seam;
            base=mix(base,vec3(.29,.006,.001),.45*rim);
            n=normalize(n-vec3(0,.23*sign(q.y)*bell(q.y/.036),.13*rim));
        }
        vec3 ref=basis*reflect(rd,n);
        float diff=max(0.0,dot(n,l));
        float fres=.032+.81*pow(1.0-clamp(dot(n,-rd),0.0,1.0),4.0);
        // Broad reflected sky, breaks in the canopy, dark stalks and sun.
        float sky=smoothstep(-.14,.36,ref.y+.36*ref.x);
        float leaves=valueNoise(ref.xy*4.3+ref.z);
        vec3 env=vec3(.49,.76,1.0)*sky*(.22+2.85*leaves);
        float gap=ref.y+.23*ref.x+.09*valueNoise(ref.xy*7.0);
        env*=.36+.64*smoothstep(.21,.28,gap);
        env+=vec3(1,.9,.68)*115.0*bell(length(ref-basis*l)/.082);
        env+=vec3(.23,.4,.04)*max(0.0,-ref.y);
        env+=vec3(1,.87,.68)*27.0*bell(length((ref-basis*l)*vec3(1,2,1))/.207);
        env+=vec3(.76,.88,1)*5.0*bell((ref.y-.33*ref.x-.35)/.125)*smoothstep(.13,.74,ref.x);
        env+=vec3(1,.55,.18)*12.0*bell((ref.x+.72)/.23)*smoothstep(.06,.48,ref.y);
        float occlusion=smoothstep(-.3,.25,q.z);
        if(i==0)occlusion*=1.0-.89*smoothstep(.74,.98,q.x);
        if(i==1)occlusion*=smoothstep(-.73,.04,q.x);
        if(i==2)occlusion*=smoothstep(-.68,.03,q.x);
        base*=.78+.32*pores+.12*pit.x;
        col=base*(.09+1.36*diff+vec3(.18,.037,.012)*max(0.0,q.z)) +env*fres;
        col*=.12+.88*occlusion;
        if(i==0)col*=1.0-.68*seam;
    }
    return col;
}
vec3 scene(vec2 uv,float t,float px){
    vec3 col=meadow(uv,t);
    vec2 p=rot2(-.245)*(uv*.767+vec2(-.018,-.051));
    vec2 pose=vec2(.61+WIND*sin(t),2.0*ROLL+.29*cos(t));
    float f=.083+.038*sin(t);
    float x=(p.x-ROOT.x)/(1.0-.42*f);
    float angle=pose.y*smoothstep(0.0,SPAN,x);
    float dy=p.y-blade(x,0.0,pose,f).y;
    float y=2.0*dy/(max(.001,cos(angle))+sqrt(max(0.0,cos(angle)*cos(angle)+1.52*sin(angle)*dy)));
    float seat=2.29;
    vec3 pos=blade(seat,0.0,pose,f);
    vec3 z=surfaceN(seat,0.0,pose,f,0.0);
    vec3 axis=normalize(blade(seat+.001,0.0,pose,f)-blade(seat-.001,0.0,pose,f));
    mat3 basis=mat3(axis,cross(z,axis),z);
    float width=.46-.17*x/SPAN;
    float edge=abs(y)-width+.003*valueNoise(vec2(x*160.0,sign(y)));
    if(edge<.025){
        float v=y+.005*sin(x*6.0+y*4.0)+.013*valueNoise(vec2(x*2.0,y*7.0));
        float fiber=valueNoise(vec2(x*7.0,v*231.0));
        vec3 strand=valueNoiseD(vec2(x*1.4,v*66.0));
        float mainRib=bell(y/.023);
        float rib=.112*strand.z+.19*sign(y)*bell(y/.029)+.05*(fiber-.5);
        vec3 n=surfaceN(x,y,pose,f,rib);
        vec3 light=normalize(vec3(-.72,.65,.23));
        float pigment=valueNoise(vec2(x*3.0,v*14.0));
        float cells=valueNoise(vec2(x*86.0,v*184.0));
        vec3 leaf=mix(vec3(.007,.069,.019),vec3(.262,.371,.019),.55*pigment+.34*strand.x);
        leaf*=.57+.43*fiber+.24*cells;
        leaf+=vec3(.21,.24,.048)*(mainRib+bell(edge/.008));
        leaf*=.16+1.43*max(0.0,dot(n,light));
        leaf+=vec3(.63,.81,.99)*(.04+.14*fiber)*pow(max(0.0,dot(n,normalize(light+vec3(0,0,1)))),38.0);
        leaf+=vec3(1.45,1.05,.19)*bell(edge/.005)*(.55+.45*sign(y));
        vec2 rel=vec2(x-seat,y);
        float shade=cover(length((rel+vec2(-.09,.03))*vec2(.73,1))-.262,.055);
        float shadowMask=cover(length((rel+vec2(-.19,.17))*vec2(.86,1))-.288,.094);
        leaf*=1.0-.91*max(shade,.85*shadowMask);
        // Condensation beads adhere in rest space. Project each cap to a disk
        // with a dark refracting limb and a bright crescent on the lee side.
        vec2 grid=vec2(x,y)*vec2(6.0,7.0);
        vec3 seed=hash33(vec3(floor(grid),31));
        vec2 delta=(fract(grid)-.5-.25*(seed.xy-.5))/vec2(6,7);
        float radius=.001+.033*pow(seed.z,5.0);
        if(abs(y-delta.y)<.46-.17*(x-delta.x)/SPAN-.046 && length(rel-delta)>.5){
            vec2 q=vec2(delta.x,delta.y*max(.84,cos(angle))+.115*delta.x)/radius;
            float r=length(q);
            float w=px/radius;
            float dark=cover(length(q-vec2(.5,-.49))-.97,.42+w);
            leaf*=1.0-.65*dark;
            vec3 cap=vec3(q,sqrt(max(.0,1.0-r*r)));
            float glint=bell(length(q-vec2(-.56,.5))/(.118+w));
            float crescent=bell((r-.69)/.16)*smoothstep(.28,.95,q.x-q.y);
            vec3 water=leaf*(.21+.49*cap.z)+vec3(.71,1.24,.097)*crescent;
            water+=vec3(.27,.41,.46)*max(0.0,cap.y)+vec3(6,5,3)*glint;
            leaf=mix(leaf,water,cover(r-1.0,w)*smoothstep(.7,2.2,radius/px));
        }
        if(DEBUG_MODE==2)leaf=n*.5+.5;
        col=mix(col,leaf,cover(edge,px*1.4));
    }
    if(distance(p,pos.xy)<.71)col=beetle(p-pos.xy,col,basis,t,px,pose,f,pos,seat);
    return col;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float px=2.0/iResolution.y;
    vec3 c=vec3(0);
    for(int i=0;i<4;i++){
        vec2 d=vec2(i%2,i/2)*.5-.25;
        vec3 sampleCol=scene(uv+px*d,6.2831853*mod(iTime,3.0)/3.0,px*.41);
        c+=.25*tonemapAgXPunchy(sampleCol*1.62/(1.0+.24*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1);
}
