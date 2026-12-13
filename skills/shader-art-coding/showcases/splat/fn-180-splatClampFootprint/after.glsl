// Matins • suspended dew. Coordinates in pixels at 540p.
const float FILTER_VAR=.27;
float tau,scalePx;
float grain(vec2 d,vec2 axis,float along,float across){
    vec3 cov=vec3(1,0,1)*across*across+axis.xxy*axis.xyy*(along*along-across*across);
    float energy;
    vec4 f=splatClampFootprint(cov*scalePx*scalePx,FILTER_VAR,1.e6,energy);
    d*=scalePx;
    if(dot(d,d)>f.w*f.w)return 0.;
    return energy*exp(-.5*dot(f.xyz,d.xxy*d.xyy*vec3(1,2,1)));
}
float sq(float x){return x*x;}
vec3 sunTint=vec3(1.,.47,.118);
vec3 garden(vec2 p){
    vec2 s=p-vec2(-.56,.39);
    float v=fbm(p*2.5,4);
    vec3 col=vec3(.003,.022,.028)*exp(3.6*v+1.6*p.y);
    col+=sunTint*.37*exp(-6.*dot(s,s)+v*3.);
    for(int i=0;i<90;i++){
        vec3 h=hash32(vec2(i,111));
        vec2 pos=(h.xy-.5)*vec2(2.12,1.33);
        vec2 q=p-pos;
        float r=.018+.1*h.z;
        float d=length(q)/r;
        float hot=exp(-4.*sq(length(pos-vec2(-.53,.38))));
        vec3 light=mix(vec3(.012,.12,.15),sunTint*1.45,hot);
        col+=light*pow(hash12(vec2(i,8)),3.)*(1.-smoothstep(.86,1.1,d))*(.52+.37*d*d);
    }
    return col;
}
// Distant landscape seen through two water interfaces
vec3 valley(vec2 p,float aa){
    vec2 s=p-vec2(-.245,.185);
    float haze=exp(-9.*abs(p.y-.12));
    vec3 c=mix(vec3(.018,.091,.17),vec3(2.8,.84,.105),haze);
    c+=sunTint*(1.7*exp(-16.*dot(s,s))+32.*(1.-smoothstep(.036,.036+aa,length(s))));
    c*=1.+.45*fbm(p*vec2(4,23),4);
    for(int i=0;i<3;i++){
        float k=float(i);
        float x=p.x+17.*k;
        float ridge=.063-.177*k+.22*fbm(vec2(x*3.,7.),6);
        // Pine crowns with irregular tiers on the nearer slopes.
        float density=56.-20.*k;
        float z=x*density;
        vec2 h=hash22(vec2(floor(z),33));
        float treeH=(.6+2.6*h.x)/density;
        float base=.055-.177*k+.22*fbm(vec2((floor(z)+.5)*3./density,7.),4);
        float v=(p.y-base)/treeH;
        float crown=abs(fract(z)-.5);
        float tier=fract(v*7.+h.y);
        float width=.49*(1.-v)*(.63+.37*tier);
        float leaf=(crown-width)/density;
        float sdf=min(p.y-ridge,max(leaf,p.y-base-treeH));
        float fog=exp(-6.*abs(s.x)-3.*abs(p.y-.06));
        float facets=fbm(vec2(x*31.+p.y*9.,p.y*12.),4);
        vec3 rock=vec3(.052,.105,.165)*exp(-1.66*k+1.55*facets);
        rock+=sunTint*(.67+.38*facets)*fog*exp(-1.73*k);
        c=mix(c,rock,1.-smoothstep(-aa,aa,sdf));
    }
    return c;
}
float swing;
float wire(float x){return .21*x+.00076*x*x+swing+.022*x*sin(tau);}
float tilt(float x){return .21+.00152*x+.022*sin(tau);}
void sampleWater(inout vec3 col,vec2 p,float x,float r){
    float m=tilt(x);
    vec2 axis=normalize(vec2(1,m));
    vec2 q=p-vec2(x,wire(x));
    float aa=.44/scalePx;
    vec2 a=q/r;
    a+=vec2(.026*sin(tau-.7),.58);
    a.y*=.935;
    a.x*=1.+.076*a.y;
    float line=(p.y-wire(p.x))*normalize(vec2(1,tilt(p.x))).x/r;
    float l=length(a);
    float neck=exp(-abs(line)*12.);
    float edge=l-1.-.22*neck;
    if(edge*r>aa+2.)return;
    vec2 normal=a+vec2(-axis.y,axis.x)*clamp(line*65.,-1.,1.)*neck*.65*smoothstep(.67,1.,l);
    vec3 n=normalize(vec3(normal,sqrt(max(.0001,1.-sq(1.+edge)))));
    vec3 b=refract(vec3(0,0,-1),n,.75019);
    vec3 exitN=n-2.*dot(b,n)*b;
    vec3 ray=refract(b,-exitN,1.333);
    vec3 R=reflect(vec3(0,0,-1),n);
    float F=.021+.979*pow(max(0.,1.-n.z),5.);
    vec2 parallax=vec2(x*.00056+.017*sin(tau),.018*cos(tau));
    vec3 water=valley(ray.xy+parallax,min(.15,aa/r/max(.19,n.z)));
    vec3 reflected=valley(R.xy,.03)*(.16+.84*smoothstep(-.2,.7,R.z));
    water=mix(water,reflected,F);
    water*=.16+.84*smoothstep(.08,.39,n.z);
    water+=vec3(.32,.71,1)*.24*exp(-sq((edge+.035)*64.));
    water+=sunTint*1.4*exp(-sq((edge+.065)*37.)-sq((a.x-.47)*4.))*max(0.,-a.y);
    water*=1.-.68*exp(-sq(line*r/1.3));
    col=mix(col,water,1.-smoothstep(-aa,aa,edge*r));
}
// Integrate the curved silhouettes and miniaturized tree line separately
// from the EWA highlights so that they do not get filtered twice.
void bead(inout vec3 col,vec2 p,float x,float r){
    vec2 q=p-vec2(x,wire(x));
    if(abs(q.x)>1.6*r+5.||abs(q.y)>2.*r+5.)return;
    vec3 sum=vec3(0);
    for(int i=0;i<4;i++){
        vec2 offset=vec2(i%2,i/2)-.5;
        vec3 pixel=col;
        sampleWater(pixel,p+.5*offset/scalePx,x,r);
        sum+=pixel;
    }
    col=.25*sum;
    vec2 glint=q-r*vec2(-.47+.018*sin(tau),.07);
    col+=vec3(16,13,8)*grain(glint,normalize(vec2(1,.63)),.032*r+.23,.01*r+.11);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    scalePx=iResolution.y/540.;
    tau=6.2831853*fract(iTime/3.);
    swing=10.*sin(tau)+1.6*sin(2.*tau);
    vec2 p=(fragCoord-.5*iResolution.xy)/scalePx;
    vec3 c=garden(p/540.+.006*vec2(sin(tau),cos(tau)));
    // Out-of-focus threads of the same web.
    for(int i=0;i<3;i++){
        float j=float(i);
        vec2 dir=normalize(vec2(1.,-.54+j*.32));
        vec2 b=vec2(dot(p,dir),dot(p,vec2(-dir.y,dir.x)));
        b.y-=.00054*b.x*b.x-288.+j*183.+6.*sin(tau+.52*j);
        float cell=floor(b.x/47.+.5);
        vec3 h=hash32(vec2(cell,76.+j));
        b.x-=47.*(cell+.45*(h.x-.5));
        float blur=4.+j*3.;
        c+=vec3(.62,.89,1.)*.095/blur*exp(-sq(b.y/blur));
        float rr=length(b)/blur;
        c+=mix(sunTint,vec3(.44,.75,1),smoothstep(-400.,90.,p.x))*
           (.28+.24*rr)*h.z*h.z*(1.-smoothstep(.76,1.2,rr));
    }
    vec2 u=normalize(vec2(1,tilt(p.x)));
    float y=(p.y-wire(p.x))*u.x;
    c+=vec3(.83,1.,.96)*grain(vec2(-u.y,u.x)*y,u,5.,.31);
    // Tiny condensate between the larger beads, bound to the moving silk.
    for(int neighbor=-1;neighbor<=1;neighbor++){
        float index=floor(p.x/6.+.5)+float(neighbor);
        vec2 rnd=hash22(vec2(index,29));
        float at=6.*(index+.41*(rnd.x-.5));
        c+=vec3(3,2.4,1.6)*rnd.y*grain(p-vec2(at,wire(at)),u,.66,.21);
    }
    for(int neighbor=-1;neighbor<=1;neighbor++){
        float id=floor(p.x/18.+.5)+float(neighbor);
        vec3 h=hash32(vec2(id,39));
        float x=18.*(id+.4*(h.x-.5));
        if(abs(x-95.)>133.&&abs(x+228.)>58.&&abs(x-325.)>31.)
            bead(c,p,x,.7+5.6*pow(h.y,3.));
    }
    bead(c,p,-228.,44.);
    bead(c,p,95.,106.);
    bead(c,p,325.,21.);
    fragColor=vec4(linearToSrgb(tonemapAgX(c*1.36))+ditherTPDF(fragCoord,0),1.);
}
