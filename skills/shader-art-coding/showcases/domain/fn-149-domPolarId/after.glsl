// Pelagia | a travelling flash in the midnight zone
// @render time=2.45
const float COUNT=32.0;
const float TILT=0.72;
const float BEARING=1.33;
const vec3 ice=vec3(0.064,0.72,1.0);
const vec3 amber=vec3(1.0,0.136,0.026);
float bell(float x){return exp(-x*x);}
float satJ(float x){return clamp(x,0.0,1.0);}
vec3 ocean(vec2 uv,float t){
    vec2 w=uv+vec2(0.025*sin(t),0.018*cos(t));
    float rays=valueNoise(vec2(7.0*w.x+3.0*w.y,w.y));
    float haze=valueNoise(w*2.6)*0.5+valueNoise(w*5.3)*0.18;
    vec3 c=vec3(0.00044,0.007,0.014)*(0.17+haze+0.24*rays)*exp(1.35*uv.y-0.73*uv.x);
    for(int i=0;i<4;i++){
        float f=float(i);
        vec2 p=uv*(2.0+4.1*f)+f*43.0+0.12*vec2(cos(t+f),sin(t));
        vec2 h=hash22(floor(p));
        float d=length(fract(p)-0.18-0.64*h);
        c+=vec3(0.045,0.27,0.38)*pow(h.x,10.0)*bell(d/(0.018+0.081*h.y))/(1.0+f*f);
    }
    return c;
}
float scallop(float a){return 1.0-0.023*cos(COUNT*a)+0.017*sin(5.0*a)+0.009*cos(9.0*a);}
float signalJ(float id,float t){return pow(0.5+0.5*cos(t-TAU*id/COUNT),9.0);}
// Projected frills. Their edges fold more tightly toward the tips.
vec3 oral(vec2 p,float t,vec3 c){
    for(int i=0;i<5;i++){
        float j=float(i);
        float a=2.4*j;
        float u=(0.28-p.y)/(1.49+0.29*cos(a));
        if(u<0.0||u>=1.0)continue;
        float drag=sin(5.0*u-t);
        float x=0.138*(j-2.0)*(0.49+u)+u*(0.102*drag+0.055*sin(10.0*u+a-t));
        float w=0.147*pow(1.0-u,0.71)*(1.0+0.22*sin(20.0*u+a-t));
        float l=(p.x-x)/(w+0.004);
        if(abs(l)>2.0)continue;
        vec2 st=vec2(l*2.1,u*53.0+a*7.0);
        float g=valueNoise(st*2.7);
        float fold=st.y+1.8*abs(l)+2.1*sin(st.y*0.36-t+a)+l*0.96+g*0.68-t;
        float h=sin(fold)+0.35*sin(3.0*fold+l*2.0);
        float d=abs(l+0.23*h)-0.86-0.23*h-0.35*(g-0.5);
        float veins=bell(5.0*sin(fold+2.5*abs(l)));
        float grain=valueNoise(st*vec2(8.0,3.2));
        float lace=bell(d*11.0)+bell((d+0.18)*19.0)*grain;
        float light=(0.5+0.45*cos(fold))*(0.24+grain);
        vec3 col=mix(amber,vec3(1.0,0.69,0.53),grain*0.65);
        col*=0.04+0.71*light+0.24*veins+lace*(0.26+light);
        col+=ice*(0.13*bell(l*12.0)+lace*0.26);
        float fade=smoothstep(0.0,0.11,u)*(1.0-smoothstep(0.78,1.0,u))*(0.54+0.46*sin(j+1.0)*sin(j+1.0));
        c*=1.0-0.35*fade*bell((d-0.05)/0.27);
        c=mix(c,col*fade,0.83*(1.0-smoothstep(-0.06,0.07,d))*fade);
        c+=col*0.13*lace*fade;
    }
    return c;
}
vec3 jelly(vec2 uv,float t){
    vec3 c=ocean(uv,t);
    vec2 p=rot2(-BEARING)*(uv-vec2(-0.49-0.061*sin(t),0.084+0.018*sin(t)));
    float R=0.768+0.057*cos(t);
    float H=0.50-0.062*cos(t);
    float k=TILT,s=sqrt(1.0-k*k);
    // Back, oral arms, then near tentacles in camera order.
    for(int i=0;i<int(COUNT);i++){
        if(i==int(COUNT)/2)c=oral(p,t,c);
        float id=float(i);
        float a=TAU*id/COUNT;
        vec2 b=R*scallop(a)*vec2(cos(a),k*sin(a));
        float u=b.y-p.y;
        float seed=hash11(id);
        float m=u/(b.y+0.81+1.18*seed);
        if(m<0.0||m>1.0)continue;
        float phase=6.0*u-t+11.0*seed;
        float x=b.x*(1.0-0.62*m)+m*(0.092*sin(phase)+0.15*sin(4.0*u-t)-0.08);
        float d=p.x-x;
        float beads=bell(2.9*sin((46.0+18.0*seed)*u+2.3*sin(14.0*u+a)+a));
        float w=0.0026+0.004*(1.0-m)*(seed+beads);
        vec3 dye=mix(ice,amber,0.22*seed+0.62*signalJ(id,t-u));
        float f=(0.45-0.34*sin(a))*(1.0-m*m);
        c=c*(1.0-0.3*f*bell(d/w))+dye*f*((0.7+beads)*bell(d/w)+0.068*bell(d/0.018));
    }
    vec2 rim=p/vec2(R,R*k);
    float ar=atan(rim.y,rim.x+1e-8);
    float dr=length(rim)-scallop(ar);
    float front=0.54-0.45*sin(ar);
    float rib=cos(COUNT*ar);
    c+=ice*front*(0.83*bell(dr/0.012)+0.21*bell(dr/0.067)+0.27*bell((dr+0.041)/0.011));
    c+=amber*front*bell((dr+0.012)/0.032)*bell(3.0*(1.0-rib));
    // Orthographic quadric, with displaced lip and surface corrugation.
    float h=length(vec2(R*k,H*s));
    vec2 q=p/vec2(R,h);
    q/=1.0+(scallop(ar)-1.0)*smoothstep(0.72,1.0,length(rim))*(1.0-smoothstep(0.0,0.32,p.y));
    float z=sqrt(max(0.0,1.0-dot(q,q)));
    vec3 local=vec3(q.x,(R*k*q.y-H*s*z)/h,(H*s*q.y+R*k*z)/h);
    vec2 v=local.xy;
    float r=length(v);
    float a=atan(v.y,v.x+1e-8);
    float mask=(1.0-smoothstep(0.995,1.005,length(q)))*smoothstep(-0.012,0.012,local.z);
    c+=ice*0.13*bell((length(q)-1.0)/0.058)*smoothstep(0.0,0.26,local.z);
    if(mask<=0.0)return c;
    float id=domPolarId(v,COUNT);
    float seed=hash11(id);
    float pulse=signalJ(id,t);
    vec2 ray=domPolarSector(v,id,COUNT);
    float along=acos(clamp(local.z,0.0,1.0));
    float d=ray.y+0.009*sin(along*12.0+seed*13.0)*r;
    vec2 skin=q/(1.0+0.62*z);
    vec3 fine=valueNoiseD(skin*68.0);
    vec3 lump=valueNoiseD(skin*23.0);
    float cells=valueNoise(skin*126.0);
    float grain=0.5*fine.x+0.5*cells;
    vec3 n=normalize(local/vec3(R,R,H));
    n.xy+=vec2(-v.y,v.x)*(0.169*sin(COUNT*a)+0.045*sin(2.0*COUNT*a))+0.068*lump.yz+0.022*fine.yz;
    n=normalize(vec3(n.x,k*n.y+s*n.z,-s*n.y+k*n.z));
    float edge=pow(1.0-satJ(n.z),3.0);
    float key=satJ(dot(n,normalize(vec3(0.8,0.39,0.48))));
    float shine=pow(key,65.0)+0.22*pow(key,11.0);
    float fill=0.43+0.57*key;
    vec3 tissue=ice*(0.025+0.46*edge+0.115*lump.x*grain)*fill;
    tissue+=vec3(0.48,0.87,1.0)*shine*(0.84+grain);
    float dots=smoothstep(0.69,0.94,grain+0.24*(lump.x-0.5));
    tissue+=vec3(0.55,0.8,1.0)*dots*(0.076+0.54*key);
    // Side branches diverge at different depths along each canal.
    float split=along-0.54-0.43*seed;
    float fork=abs(d)-0.075*split;
    float line=bell(d/0.006)+0.28*bell(d/0.027)+0.48*bell(fork/0.0045)*smoothstep(0.0,0.09,split);
    float gate=smoothstep(0.18,0.55,r);
    vec3 blood=mix(ice,amber,pulse);
    tissue+=blood*line*(0.19+seed*0.27+2.25*pulse)*gate*(0.32+grain);
    tissue+=amber*pulse*gate*bell(d/0.044)*0.33;
    // Folded stomach pouches under the dome
    vec2 pouch=domPolar(rot2(0.27)*v,4.0);
    float sac=length((pouch-vec2(0.25,0.0))*vec2(0.91,1.1))-0.151+0.026*(lump.x-0.5);
    tissue+=amber*(bell(sac/0.043)*(0.44+grain)+0.21*bell(sac/0.12))*smoothstep(0.055,0.18,r);
    // Layered chromatophores on the canals, with a dark collar
    // and a hot edge lit by the travelling pulse.
    float row=along-0.86-0.082*sin(4.0*a)-0.04*seed;
    float spot=length(vec2(d*33.0,row*18.0))+0.33*(lump.x-0.5);
    float pigment=(1.0-smoothstep(0.55,1.0,spot));
    tissue*=1.0-0.7*pigment;
    tissue+=vec3(1.0,0.39,0.064)*(0.2+pulse+grain)*(0.78*bell((spot-0.77)/0.21)+0.43*pigment);
    float fringe=bell((along-1.43-0.037*cos(a*COUNT))/0.11);
    tissue+=ice*fringe*(0.12+0.36*grain*grain+0.21*bell(2.3*sin(a*COUNT*2.0)));
    tissue+=vec3(0.55,0.86,1.0)*bell((length(q)-0.984)/0.009)*(0.18+0.56*key);
    float transmission=(0.18+0.37*smoothstep(0.66,1.53,along))*(1.0-0.87*edge);
    return mix(c,c*transmission+tissue,mask);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0.0);
    for(int j=0;j<2;j++)for(int i=0;i<2;i++){
        vec2 sub=(vec2(float(i),float(j))-0.5)*0.5;
        vec2 uv=(2.0*(fragCoord+sub)-iResolution.xy)/iResolution.y;
        c+=0.25*tonemapAgX(jelly(uv,TAU*fract(iTime/3.0)));
    }
    fragColor=vec4(linearToSrgb(c),1.0);
}
