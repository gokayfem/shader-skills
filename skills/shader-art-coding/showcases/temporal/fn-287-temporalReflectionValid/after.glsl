// Ume • floating lights on the last night of winter
// @render time=0.35
#define DEBUG_MODE 0
const float limit=.11;
const float tau=6.2831853;
const float shutter=.34;

vec3 boat(int j,float t){
    vec3 c=vec3(-1.12,0.,4.93);
    if(j==1)c=vec3(3.35,0.,8.15);
    if(j==2)c=vec3(-8.35,0.,13.);
    if(j==3)c=vec3(1.51,0.,16.);
    float a=t+float(j)*2.;
    return c+vec3(.085*cos(a),.009*sin(2.*a)-.014,.06*sin(a));
}
float disc(float x,float r,float blur){return 1.-smoothstep(r-blur,r+blur,x);}
vec3 bank(vec3 d){
    vec2 p=d.xy/d.z;
    float mist=valueNoise(p*vec2(7.,12.));
    float tree=valueNoise(p*vec2(23.,8.));
    vec3 l=vec3(.018,.073,.107)*(.25+1.4*mist)*(.35+tree);
    l+=vec3(.045,.18,.26)*exp(-6.*length(p-vec2(.2,.22)));
    // Soft focus footbridge, stone arch and parapet
    float x=p.x-.27;
    float arch=.123-1.04*x*x;
    float top=.163-.42*x*x;
    float stone=smoothstep(arch-.013,arch+.013,p.y)*(1.-smoothstep(top-.009,top+.009,p.y));
    float rail=disc(abs(p.y-top-.039),.004,.009)+disc(abs(fract(21.*x)-.5),.1,.19)*disc(abs(p.y-top-.02),.024,.009);
    l*=1.-.87*clamp(rail+stone,0.,1.);
    l+=vec3(.08,.27,.29)*exp(-33.*abs(p.y))*(.3+mist);
    // Defocused festival lights. Kernels die before cell boundaries.
    for(int i=0;i<4;i++){
        vec2 q=p*vec2(10.,10.)+vec2(3.1,14.7)*float(i);
        vec2 id=floor(q);
        vec2 h=hash22(id);
        vec2 u=fract(q)-.27-.46*h;
        float b=length(u);
        vec3 color=mix(vec3(.23,.92,1.3),vec3(1.,.31,.058),step(.31,h.x));
        float k=exp(-abs(p.y-.089)*13.)*smoothstep(.66,.98,h.y);
        l+=color*k*(2.8*disc(b,.075+.094*h.x,.041)+.47*disc(b,.13,.14))*(1.-stone);
    }
    float j=floor(x*9.+.5);
    vec2 q=vec2(x-j/9.,p.y-.205+.42*j*j/81.);
    float b=length(q*vec2(1.25,1.));
    l+=vec3(1.,.18,.023)*(3.*disc(b,.016,.008)+.38*exp(-65.*b)*disc(b,.046,.014))*disc(abs(j),4.,.51);
    return l*.48;
}
// Brush and five-petal plum blossoms printed in paper coordinates
float brush(vec2 p,vec2 a,vec2 b,float r){
    vec2 v=b-a;
    float k=clamp(dot(p-a,v)/dot(v,v),0.,1.);
    return disc(length(p-a-v*k),r*(1.-.72*k),.003);
}
vec2 printUme(vec2 p){
    p+=.008*vec2(valueNoise(87.*p),valueNoise(94.*p));
    float wood=0.,petal=0.;
    vec2 a=vec2(-.95,-.12);
    for(int i=0;i<8;i++){
        float f=float(i);
        vec2 h=hash22(vec2(34.,f));
        vec2 b=a+vec2(.105+.123*h.x,.035+.114*h.y);
        wood=max(wood,brush(p,a,b,.046-.0049*f));
        float s=mod(f,2.)*2.-1.;
        vec2 tip=b+vec2(.32*h.y-.077,s*(.11+.29*h.x));
        wood=max(wood,brush(p,b,tip,.012));
        vec2 twig=mix(tip,b,.44);
        vec2 end=twig+vec2(-.17*s,.07);
        wood=max(wood,brush(p,twig,end,.006));
        for(int j=0;j<4;j++){
            vec2 r=hash22(vec2(f+4.,float(j)));
            vec2 u=p-(j==0?end:mix(tip,twig,float(j-1)*.39))-.078*(r-.5);
            float angle=atan(u.y,u.x+.000001)+r.x*5.;
            float rad=length(u)/(.023+.043*r.y);
            float bloom=disc(rad,.78+.17*cos(5.*angle),.073);
            petal=max(petal,bloom*(.74+.24*r.x));
            wood=max(wood,disc(rad,.19+.096*sin(9.*angle),.08));
        }
        a=b;
    }
    return vec2(wood,petal);
}
float rootHit(vec3 q,vec3 d,float radius){
    float b=dot(q,d),a=dot(d,d);
    float h=b*b-a*(dot(q,q)-radius*radius);
    if(h<=0.)return -1.;
    return (-b-sqrt(h))/a;
}
vec3 lantern(vec3 o,vec3 d,vec3 c,float t,inout float nearest,vec3 back){
    vec3 q=o-c;
    // Intersect the two collars independently, including rays born under the paper.
    vec3 axis=vec3(1.,.864,1.);
    float dist=rootHit((q-vec3(0.,.88,0.))*axis,d*axis,.803);
    vec3 p=q+d*dist;
    float rel=abs(p.y-.88);
    bool paperHit=dist>0. && dist<nearest && rel<.728;
    float collar=rootHit(vec3(q.x,0.,q.z),vec3(d.x,0.,d.z),.53);
    if(d.y<-.001){
        float cap=(1.76-q.y)/d.y;
        float radius=length(q.xz+cap*d.xz);
        if(cap>0. && cap<nearest && radius<.53){
            nearest=cap;
            return mix(vec3(.17,.025,.004),vec3(1.,.43,.085),smoothstep(.46,.515,radius));
        }
    }
    float cy=abs(q.y+d.y*collar-.88);
    if(collar>0. && collar<nearest && cy>.714 && cy<.88 && (!paperHit || collar<dist)){
        dist=collar;
        p=q+d*dist;
        rel=cy;
        nearest=dist;
        float u=atan(p.x,-p.z);
        float grain=valueNoise(vec2(8.*u,212.*p.y));
        float bead=abs(rel-.755);
        float edge=disc(bead,.013,.003)+disc(abs(rel-.831),.005,.002);
        float glint=exp(-30.*abs(u+.92))+.34*exp(-14.*abs(u-.73));
        vec3 lacquer=vec3(.083,.014,.006)*(.18+grain)+vec3(.21,.34,.44)*glint;
        return lacquer+vec3(1.,.41,.066)*(grain+.42)*(edge*(.24+glint*3.)+.46*exp(-59.*bead));
    }
    if(!paperHit)return back;
    nearest=dist;
    float u=atan(p.x,-p.z);
    vec2 uv=vec2(u*.73,(p.y-.152)/1.456);
    float theta=asin(clamp((p.y-.88)*.864/.803,-1.,1.));
    float fiber=valueNoise(uv*vec2(198.,295.));
    float pulp=valueNoise(uv*vec2(47.,88.));
    float wrap=(theta+.934)*15.5+.052*sin(4.*u+theta)+.045*pulp;
    float rib=abs(fract(wrap)-.5);
    float post=abs(fract(u*12./tau+.5)-.5);
    float f=1.+.052*sin(6.*t)+.033*sin(11.*t);
    float glow=f*exp(-8.*pow(abs(uv.y-.36-.02*sin(3.*t)),2.)-.94*(u-.28)*(u-.28));
    vec3 light=mix(vec3(.82,.048,.006),vec3(7.8,2.93,.57),glow);
    light*=.58+.5*fiber+.33*pulp+.14*sin(tau*wrap);
    light*=.37+.63*smoothstep(.009,.133,rib);
    light*=.51+.49*smoothstep(.009,.07,post);
    vec2 printUV=uv;
    if(c.x>0.)printUV.x=.3-uv.x;
    vec2 dye=printUme(printUV);
    if(c.z>7.) light*=vec3(.91,.23,.21);
    if(c.z>12.)light*=vec3(.71,.66,.62);
    light*=mix(vec3(1.),vec3(.34,.014,.012),dye.y);
    light*=1.-.998*dye.x;
    float facing=max(0.,dot(normalize((p-vec3(0.,.88,0.))*axis*axis),-d));
    return light*(.052+.948*pow(facing,.94))*(.28+.72*smoothstep(0.,.115,.728-rel));
}
vec3 viewRiver(vec3 o,vec3 d,float t,out float dist){
    vec3 col=bank(d);
    dist=36.;
    for(int j=0;j<4;j++)col=lantern(o,d,boat(j,t),t+float(j),dist,col);
    return col;
}
// slope xy and magnitude of longitudinal curvature
vec3 waves(vec2 p,float t){
    float a=15.*p.y+1.8*sin(2.*p.x+t)-2.*t;
    float b=33.*p.y-4.*p.x+3.*t;
    float k=.00075+.0048*smoothstep(.2,.82,valueNoise(1.3*p));
    vec2 delta=p-boat(0,t).xz;
    float radius=length(delta);
    float wake=27.*radius-4.*t;
    float e=.019*exp(-1.65*abs(radius-.53));
    vec2 slope=vec2(.012*cos(a)*cos(2.*p.x+t),k*(4.*cos(a)+1.4*cos(b)));
    slope+=delta/max(.01,radius)*e*cos(wake);
    float curvature=k*abs(60.*sin(a)+46.2*sin(b))+27.*e*abs(sin(wake));
    // Reduce the far field footprint aliasing and leave a sheltered foreground.
    float strength=(.18+.82*smoothstep(1.49,2.41,p.y))*(1.-.92*smoothstep(6.,16.,p.y));
    return vec3(slope,curvature)*strength;
}
vec3 bounce(vec3 eye,vec3 h,float t,out float dist,out float curv){
    vec3 w=waves(h.xz,t);
    curv=w.z;
    vec3 r=reflect(normalize(h-eye),normalize(vec3(-w.x,1.,-w.y)));
    r.y=max(.001,r.y);
    return viewRiver(h,normalize(r),t,dist);
}
vec3 cameraT(float t){return vec3(.235*sin(t),.62+.028*cos(t),0.);}
vec3 shade(vec2 uv,float t){
    vec3 eye=cameraT(t);
    vec3 d=normalize(vec3(uv.x,uv.y-.267,2.14));
    float depth;
    vec3 col=viewRiver(eye,d,t,depth);
    if(d.y<-.001){
        vec3 h=eye-eye.y/d.y*d;
        if(length(h-eye)<depth){
            float len,k;
            vec3 lit=bounce(eye,h,t,len,k);
            bool valid=temporalReflectionValid(k,len,limit);
            vec3 anchor=h;
            if(valid)anchor=temporalVirtualReflectionHit(eye,h,len);
            // Reconstruct one earlier exposure analytically at 30 Hz.
            float last=t-tau/90.;
            vec3 prev=cameraT(last);
            vec3 prevHit=prev+(anchor-prev)*prev.y/(prev.y-anchor.y);
            float oldLen,oldK;
            vec3 old=bounce(prev,prevHit,last,oldLen,oldK);
            float weight=shutter*(1.-smoothstep(.28,1.1,abs(oldLen-len)));
            col=mix(lit,old,weight)*(.19+.64*pow(1.+d.y,5.))+vec3(.003,.012,.023);
            for(int j=0;j<4;j++){
                vec2 delta=h.xz-boat(j,t).xz;
                float gap=max(.0,length(delta)-.53);
                col*=1.-.86*exp(-12.*gap);
                col+=vec3(.125,.026,.004)*exp(-2.1*gap)*smoothstep(.0,.23,gap);
            }
            if(DEBUG_MODE==5)col=valid?vec3(.04,.8,.9):vec3(1.,.28,.04);
        }
    }
    for(int j=0;j<4;j++){
        vec3 p=boat(j,t)-eye+vec3(0.,.71,0.);
        col+=vec3(.31,.048,.008)*exp(-2.57*length(p-d*dot(p,d)));
    }
    return col;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 sum=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 offset=(vec2(i%2,i/2)-.5)*.5;
        vec2 uv=(2.*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        sum+=tonemapAgXPunchy(shade(uv,tau*fract(iTime/3.))*(max(.16,1.24-.203*dot(uv,uv))));
    }
    fragColor=vec4(linearToSrgb(sum*.25)+ditherTPDF(fragCoord,0),1.);
}
