// Correspondence | capillary bridge between a matched pair of dip pens
// @render time=0.49
#define DEBUG_MODE 0 // 2 normals, 5 blend
#define AA 3
const float WIDTH=0.396; // positive dye / surface blend radius
const float TILT=0.41;
float gap, phase, sway;
vec3 localPen(vec3 p){
    return vec3(abs(p.x)-gap,p.y,p.z);
}
float span(float x){
    return 0.055+0.285*x+0.15*x*x;
}
float outline(vec2 q){
    float edge=max(-q.x,(abs(q.y)-span(q.x))*0.78);
    float slit=max(abs(q.y)-0.011,q.x-0.815);
    float hole=length(q-vec2(0.815,0.0))-0.086;
    return max(edge,-min(hole,slit));
}
float nib(vec3 q){
    float h=q.z+0.59*q.y*q.y-0.072*q.x;
    vec2 d=vec2(outline(q.xy),abs(h)-0.047)+0.017;
    return min(max(d.x,d.y),0.0)+length(max(d,0.0))-0.017;
}
float drop(vec3 p){
    p.x-=gap;
    float u=clamp(-p.x*2.4,0.0,1.0);
    p.y+=sway*u*u;
    p.z-=0.024+0.017*u*sin(phase+1.3);
    float body=length(p*vec3(0.91,1.0,1.0)+vec3(0.161,0,0))-0.255;
    // Pull a film along the slit to the breather.
    vec3 v=p-vec3(0.0,0.0,0.033+0.072*p.x);
    v.x-=clamp(v.x,0.0,0.696);
    float feed=length(v)-0.015;
    return sminBlend(body,feed,0.17).x;
}
vec2 map(vec3 p){
    vec2 ink=sminBlend(drop(vec3(-p.x,p.yz)),drop(p),WIDTH);
    float d=nib(localPen(p));
    return d<ink.x?vec2(d,2.0):ink;
}
vec3 normalAt(vec3 p){
    vec2 e=vec2(0.0006,0.0);
    return normalize(vec3(map(p+e.xyy).x-map(p-e.xyy).x,
        map(p+e.yxy).x-map(p-e.yxy).x,map(p+e.yyx).x-map(p-e.yyx).x));
}
float band(float x,float w,float s){return 1.0-smoothstep(w,w+s,abs(x));}
vec3 studio(vec3 r,float s){
    vec3 c=vec3(0.022,0.029,0.044)+vec3(0.21,0.15,0.08)*max(0.0,-r.y);
    vec2 w=vec2(r.x+0.31,r.y-0.72+0.33*r.x);
    float pane=band(w.x,0.42,s)*band(w.y,0.142,s)*(1.0-band(w.x+0.08,0.016,s*0.36));
    c+=vec3(12,14,17)*pane*smoothstep(-0.1,0.42,r.z);
    c+=vec3(2.8,2.1,1.6)*band(r.y+0.57-0.34*r.x,0.052,s)*smoothstep(-0.8,0.2,r.x);
    c+=vec3(6.0,4.6,3.3)*band(r.x-0.73,0.086,s)*band(r.y-0.35,0.2,s);
    c+=vec3(1.16,1.25,1.36)*band(r.y-0.26-0.45*r.x,0.09,s*1.4);
    return c;
}
// Recessed goldsmith's cuts in local nib coordinates.
float cuts(vec2 q){
    q.y=abs(q.y);
    vec2 v=q-vec2(0.815,0.0);
    float rad=length(v);
    float a=atan(v.y+0.00001,v.x);
    float edge=(span(q.x)-q.y)*0.8;
    float lines=min(abs(edge-0.047),abs(edge-0.071));
    float corona=min(abs(rad-0.132),abs(rad-0.155));
    float rays=abs(sin(22.0*a))*0.009+max(0.0,abs(rad-0.199)-0.023-0.012*cos(11.0*a));
    float leaf=abs(q.y-0.087-0.18*(q.x-0.5)-0.034*sin(10.0*q.x+1.2));
    float scroll=abs(length(vec2(v.x-0.44,q.y-0.24)*vec2(0.8,1))-0.14);
    float motif=mix(leaf,scroll,smoothstep(0.8,0.9,q.x));
    float d=min(corona,min(rays,max(motif,0.242-rad)));
    d=min(lines,max(d,0.101-edge));
    return band(d,0.001,0.008)*smoothstep(0.02,0.065,q.y);
}
vec3 alloy(vec3 p,vec3 n,vec3 rd){
    vec3 q=localPen(p);
    vec2 u=q.xy;
    float groove=cuts(u);
    vec2 h=vec2(0.002,0.0);
    vec2 slope=vec2(cuts(u+h)-cuts(u-h),cuts(u+h.yx)-cuts(u-h.yx));
    float grain=valueNoise(u*vec2(9,228));
    float pits=valueNoise(u*142.0);
    float wear=valueNoise(u*vec2(6,29));
    float crown=0.21*sin(q.x*3.7)-0.03;
    n.xy+=vec2(sign(p.x),1)*vec2(crown+0.017*(pits-0.5),0.09*(grain-0.5)+0.055*(wear-0.5))+0.34*slope*vec2(sign(p.x),1);
    n=normalize(n);
    vec3 silver=vec3(0.72,0.78,0.83);
    vec3 gold=vec3(1.0,0.51,0.132);
    vec3 metal=p.x<0.0?silver:gold;
    metal=mix(metal,p.x<0.0?gold:silver,band((span(q.x)-abs(q.y))*0.8-0.059,0.009,0.004));
    float ao=smoothstep(0.012,0.23,q.x)*mix(0.39,1.0,smoothstep(0.0,0.047,-outline(u)));
    float shadow=1.0;
    for(int i=1;i<=6;i++){
        float t=0.014*float(i*i);
        shadow=min(shadow,clamp(4.0*map(p+n*0.003+vec3(-0.48,0.56,0.74)*t).x/t,0.0,1.0));
    }
    return metal*studio(reflect(rd,n),0.14+wear*0.16)*(0.52+0.3*grain+0.16*pits)*(1.0-0.65*groove)*ao*(0.28+0.72*shadow);
}
vec3 liquid(vec3 p,vec3 n,vec3 rd,float w){
    vec3 dye=mix(vec3(1.0,0.018,0.061),vec3(0.004,0.61,0.84),w);
    vec3 t=refract(rd,n,0.735);
    vec3 r=reflect(rd,n);
    float f=0.054+0.946*pow(1.0-clamp(dot(n,-rd),0.0,1.0),5.0);
    vec3 q=localPen(p+t*0.24);
    float block=smoothstep(-0.08,0.04,outline(q.xy));
    // Shorter paths near the edge transmit the backlight. Focus a warm
    // strip through the underside and let the metal interrupt it.
    float facing=max(0.0,dot(n,-rd));
    float caustic=band(t.y-0.54+0.12*t.x,0.008,0.092);
    float pool=0.035+0.34*smoothstep(0.29,0.59,t.y)+2.25*caustic;
    vec3 col=pow(dye,vec3(1.15+1.6*facing))*pool*(0.18+0.82*block);
    col+=0.029*dye+0.84*dye*band(facing-0.29,0.0,0.13);
    // Mica inclusions follow the stretched bridge in material space.
    vec3 flow=vec3(p.x/gap,p.y+sway,p.z);
    float curl=valueNoise(flow*vec3(3.4,7,5)+vec3(0.0,0.18*sin(phase),0));
    flow.y+=0.062*curl+0.019*sin(phase-4.0*flow.x);
    float ribbon=valueNoise(flow*vec3(7,91,13));
    float dust=valueNoise(flow*vec3(85,142,108));
    col+=dye*(0.103*ribbon+0.32*smoothstep(0.65,0.94,dust))*(0.12+curl)*smoothstep(0.12,0.53,facing);
    // Air entrained in the two ink reservoirs. Ray distance in refracted space.
    for(int i=0;i<20;i++){
        vec3 seed=hash33(vec3(float(i),2,7));
        vec3 b=(seed-0.5)*vec3(0.224,0.225,0.18);
        b.x+=(i<10?-1.0:1.0)*(gap-0.172);
        b.y+=0.017*sin(phase+seed.z*4.0);
        vec3 v=b-p;
        vec3 off=v-t*dot(v,t);
        float size=0.004+0.010*pow(seed.x,5.0);
        float a=length(off)/size;
        float mask=band(a,0.79,0.4)*step(0.0,dot(v,t));
        col=mix(col,dye*(0.06+1.3*smoothstep(0.53,1.1,a))+vec3(0.83)*band(length(off.xy/size-vec2(0.26,-0.46)),0.18,0.34),mask);
    }
    return col*(1.0-f)+studio(r,0.024)*f;
}
vec3 desk(vec2 uv,vec2 xy){
    vec2 u=uv*vec2(1.0,1.3);
    float haze=0.61+0.53*valueNoise(u*2.7)+0.15*valueNoise(u*8.1);
    float shadow=smoothstep(-0.19,0.56,abs(xy.y+0.31)-span(abs(xy.x-0.14)-gap));
    vec3 c=mix(vec3(0.009,0.019,0.031),vec3(0.058,0.147,0.17),
         smoothstep(-0.72,1.31,uv.y+uv.x*0.22))*haze*(0.34+0.66*shadow);
    // Out-of-focus glints on the lip of a brass ink pot.
    for(int i=0;i<22;i++){
        vec3 seed=hash33(vec3(6,4,float(i)));
        vec2 center=vec2(1.59,1.38)+vec2(0.98,0.74)*vec2(cos(3.28+seed.x*1.42),sin(3.28+seed.x*1.42));
        center+=0.11*(seed.yz-0.5);
        if(i<8) center=-center*vec2(0.93,1.17);
        float d=length(uv-center);
        float bokeh=band(d,0.042+seed.y*0.083,0.056);
        c+=(i<8?vec3(0.065,0.136,0.18):vec3(0.32,0.19,0.074))*bokeh*seed.z*seed.z;
    }
    return c*(1.0-0.12*length(uv));
}
vec3 shot(vec2 uv){
    vec2 xy=mat2(0.941,0.338,-0.338,0.941)*uv;
    vec3 rd=vec3(0,sin(TILT),-cos(TILT));
    vec3 p=vec3(xy.x,xy.y/cos(TILT),0)-rd*0.74;
    vec2 hit;
    for(int i=0;i<110;i++){
        hit=map(p);
        if(hit.x<0.00024||p.z< -0.74)break;
        p+=rd*0.68*hit.x;
    }
    if(hit.x>0.00024)return desk(uv,xy);
    vec3 n=normalAt(p);
#if DEBUG_MODE == 2
    return n*0.5+0.5;
#elif DEBUG_MODE == 5
    return vec3(hit.y);
#endif
    if(hit.y>1.5)return alloy(p,n,rd);
    return liquid(p,n,rd,hit.y);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.0);
    gap=0.504+0.044*cos(phase);
    sway=0.026+0.019*sin(phase-0.4);
    vec3 c=vec3(0);
    for(int i=0;i<AA;i++)for(int j=0;j<AA;j++){
        vec2 off=(vec2(i,j)+0.5)/float(AA)-0.5;
        vec2 uv=(2.0*(fragCoord+off)-iResolution.xy)/iResolution.y;
        c+=tonemapAgXPunchy(shot(uv)*1.2);
    }
    fragColor=vec4(linearToSrgb(c/float(AA*AA))+ditherTPDF(fragCoord,0),1.0);
}
