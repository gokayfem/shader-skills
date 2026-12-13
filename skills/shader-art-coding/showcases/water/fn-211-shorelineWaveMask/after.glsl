// Ochre tide • a sea star in the last light
// @render time=0.85
const float spacing = 0.82;
const vec2 center = vec2(-0.42,-0.105);
const vec3 sun = vec3(-0.72,0.48,0.50);

float fall(float a,float b,float x){return 1.0-smoothstep(a,b,x);}
float joinSoft(float a,float b,float k){
    float h=max(k-abs(a-b),0.0);
    return min(a,b)-h*h*0.25/k;
}
// Bent tapering rays. Keep local coordinates on the nearest ray for ossicle growth.
float star(vec2 p,out vec2 uv){
    float d=2.0, best=2.0;
    for(int i=0;i<5;i++){
        float j=float(i);
        float a=0.08+j*TAU/5.0+0.08*sin(j*17.0);
        vec2 q=mat2(cos(a),-sin(a),sin(a),cos(a))*p;
        float len=0.63+0.072*sin(4.0*j+1.0);
        float u=clamp(q.x/len,0.0,1.0);
        q.y+=u*u*(0.085*sin(4.0*u+j*3.0)+0.049*cos(j));
        float width=mix(0.168,0.032,u);
        float dist=length(vec2(q.x-len*u,q.y))-width;
        if(dist<best){best=dist;uv=vec2(u,q.y/width);}
        d=joinSoft(d,dist,0.116);
    }
    return d;
}
// Cell-local displacement and stable variation for sand fragments and bubbles.
vec3 grain(vec2 p){
    vec3 cell=vec3(2.0);
    for(int i=-1;i<=1;i++)for(int j=-1;j<=1;j++){
        vec2 id=floor(p)+vec2(i,j);
        vec3 h=hash32(id);
        vec2 v=p-id-0.5-0.72*(h.xy-0.5);
        if(dot(v,v)<dot(cell.xy,cell.xy))cell=vec3(v,h.z);
    }
    return cell;
}
vec3 animal(vec2 p,out vec3 dye){
    vec2 uv;
    float d=star(p,uv);
    float mottling=fbm(13.0*p,4);
    d+=0.009*fbm(p*58.0,3);
    vec3 g=grain(62.0*p+0.26*mottling);
    float r=length(g.xy);
    float plate=fall(0.04,0.47,r);
    float ridge=fall(0.0,0.54,abs(uv.y));
    float spine=length(vec2(fract(uv.x*8.1+2.7*uv.x*uv.x+0.16*mottling)-0.5,uv.y*1.56));
    float knob=fall(0.01,0.43,spine)*smoothstep(0.17,0.34,uv.x);
    float bulge=sqrt(max(0.0,-d));
    float h=0.235*bulge+0.021*knob+0.004*plate+0.013*mottling;
    float pigment=clamp(0.42+0.83*mottling+0.43*ridge+0.36*(g.z-0.5),0.0,1.0);
    dye=mix(vec3(0.28,0.012,0.007),vec3(1.0,0.217,0.017),pigment);
    float pearl=plate*smoothstep(0.58,0.91,g.z+0.22*abs(uv.y));
    dye=mix(dye,vec3(1.0,0.69,0.35),max(pearl,knob));
    dye*=0.73+0.46*plate;
    return vec3(d,h,bulge);
}
vec3 beach(vec2 q,float dry,float px,out float relief){
    float bed=fbm(q*3.5,6);
    float grainy=valueNoise(q*258.0);
    float drift=fbm(vec2(12.0,3.0)*q+bed,4);
    vec3 sand=mix(vec3(0.29,0.132,0.052),vec3(0.86,0.60,0.34),dry);
    sand*=0.9+bed*0.52+drift*0.4+0.45*(grainy-0.5);
    // Broken shell grit collects in the darker troughs.
    for(int i=0;i<2;i++){
        float scale=i==0?21.0:77.0;
        vec3 g=grain(q*scale);
        float rad=(i==0?0.235:0.29)*smoothstep(i==0?0.92:0.68,1.02,g.z-0.25*drift);
        float edge=px*scale*0.54;
        float size=length(g.xy*vec2(1.0,1.36));
        float visible=smoothstep(0.01,0.105,rad);
        sand*=1.0-0.72*visible*fall(rad-edge,rad+edge+0.08,length(g.xy+sun.xy*rad*0.69));
        vec3 grit=mix(vec3(0.096,0.046,0.02),vec3(1.0,0.83,0.58),fract(g.z*37.0));
        sand=mix(sand,grit*(0.68+2.6*dot(g.xy,sun.xy)),visible*fall(rad-edge,rad+edge,size));
    }
    relief=0.0;
    vec2 v=q-center;
    if(length(v)>1.0)return sand;
    vec2 dummy;
    float sh=star(v+sun.xy*0.064,dummy);
    sh=joinSoft(sh,star(v+sun.xy*0.128,dummy)+0.045,0.028);
    vec3 dye,aux;
    vec3 shell=animal(v,dye);
    float d=shell.x;
    sand*=mix(vec3(0.13,0.19,0.28),vec3(1.0),smoothstep(-0.025,0.034,sh));
    sand*=0.31+0.69*smoothstep(0.0,0.037,d);
    if(d>px)return sand;
    vec2 e=vec2(max(0.002,px*0.54),0);
    vec3 n=normalize(vec3(animal(v-e.xy,aux).y-animal(v+e.xy,aux).y,
                          animal(v-e.yx,aux).y-animal(v+e.yx,aux).y,2.0*e.x));
    vec3 lit=dye*(vec3(0.22,0.29,0.42)+vec3(1.54,1.23,0.87)*max(0.0,dot(n,sun)));
    float spec=max(0.0,dot(n,normalize(sun+vec3(0,0,1))));
    lit+=vec3(1,0.83,0.59)*(0.31*pow(spec,53.0)+0.085*pow(spec,9.0));
    relief=max(0.0,shell.y)*fall(-px,px,d);
    return mix(sand,lit,fall(-px,px,d));
}
float chop(vec2 p,vec2 flow){
    return 0.009*fbm(p*vec2(4,8)+flow*0.42,3)+0.0014*fbm(p*vec2(19,36)-flow*0.54,3);
}
vec3 exposeBeach(vec2 fragCoord){
    float px=2.0/iResolution.y;
    vec2 p=(fragCoord-0.5*iResolution.xy)*px;
    float a=TAU*fract(iTime/3.0);
    vec2 flow=vec2(cos(a),sin(a));
    vec2 across=vec2(0.81,0.586);
    float coast=dot(p,across)-0.092+0.078*sin(4.1*p.y)+0.14*fbm(3.3*p,6);
    float d=coast+0.233*sin(a-0.64)+0.032*fbm(p*12.0+flow,4);
    float depth=max(0.0,d*0.51);
    float t=a/waterDispersion(TAU/spacing,max(depth,0.05),9.81);
    vec2 w=shorelineWaveMask(max(0.0,d),depth,t,spacing,fwidth(d));
    vec2 e=vec2(max(px,0.004),0);
    vec2 slope=vec2(chop(p+e.xy,flow)-chop(p-e.xy,flow),chop(p+e.yx,flow)-chop(p-e.yx,flow))/(2.0*e.x);
    slope+=across*(w.x*5.0+0.04*sin(d*18.0+2.0*a));
    float dry=fall(-0.53,-0.24,coast+0.075*fbm(6.0*p,4));
    float relief;
    vec3 col=beach(p-clamp(slope,vec2(-0.16),vec2(0.16))*min(depth,0.23)*0.145,dry,px,relief);
    depth=max(0.0,depth-relief);
    vec3 tr=exp(-depth*vec3(8.9,3.65,3.25));
    vec3 sea=mix(vec3(0.001,0.091,0.114),col,tr);
    sea*=0.94+11.0*w.x+0.78*slope.y;
    float sky=smoothstep(-0.08,0.12,slope.y-slope.x);
    sea+=vec3(0.042,0.112,0.153)*sky;
    vec2 glint=slope-vec2(0.09,-0.109)-vec2(0.023,-0.035)*(p.x-0.7*p.y);
    sea+=vec3(1.0,0.86,0.64)*1.71*exp(-390.0*dot(glint,glint));
    vec2 adv=p+across*0.195*sin(a-0.64)+0.025*flow;
    adv+=0.048*fbm(adv*6.0+flow*0.2,4);
    float lace=fbm(adv*11.0,5);
    vec3 bubble=grain(adv*32.0);
    float radius=length(bubble.xy);
    float foam=w.y+0.52*lace;
    float film=smoothstep(0.215,0.43,foam);
    // Drainage leaves thin translucent patches with bright capillary rims.
    float hole=radius-0.43*smoothstep(0.16,0.98,bubble.z-0.35*lace);
    float rim=fall(0.0,0.084,abs(hole))*smoothstep(0.24,0.62,bubble.z);
    float holes=fall(-0.09,0.051,hole)*smoothstep(0.23,0.53,bubble.z);
    float pore=length(grain(adv*83.0).xy);
    float bubbles=0.67+0.23*valueNoise(adv*161.0)+0.22*smoothstep(0.08,0.38,pore);
    vec3 cream=mix(vec3(0.32,0.51,0.59),vec3(1.29,1.16,0.94),
                   smoothstep(0.24,0.68,foam+lace*0.43));
    cream*=bubbles*(1.0+0.38*dot(bubble.xy,sun.xy))+0.44*rim;
    sea*=1.0-0.42*smoothstep(0.16,0.31,foam);
    sea=mix(sea,cream,film*(1.0-holes*0.78));
    col=mix(col,sea,smoothstep(0.0,0.011,depth));
    // Soft shade at the frame edges and a shoulder for reflected sunlight.
    float shade=smoothstep(-0.98,0.04,p.x*0.49+p.y*0.76+0.19*fbm(p*2.5,3));
    col*=mix(vec3(0.32,0.43,0.61),vec3(1.19,1.12,1.08),shade);
    col*=1.08-0.096*dot(p,p);
    col=max(col,vec3(0));
    vec3 over=max(col-0.58,vec3(0));
    return min(col,vec3(0.58))+0.42*(1.0-exp(-over/0.42));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 col=vec3(0);
    for(int i=0;i<2;i++)for(int j=0;j<2;j++)
        col+=0.25*exposeBeach(fragCoord+0.5*vec2(i,j)-0.25);
    fragColor=vec4(linearToSrgb(col),1.0);
}
