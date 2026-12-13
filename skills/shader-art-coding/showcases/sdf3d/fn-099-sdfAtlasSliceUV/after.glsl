// Sanguinello | a slice suspended in mineral water
// @render time=0.65
const float cycle = 6.283185307;
const float halfCut=0.122; // half thickness relative to the fruit radius
const float lean=0.71;     // viewing angle in radians
const float cutAngle=0.46; // plane relative to the stem axis

mat2 turn(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}

// Decode one atlas texel. R = skin distance, G = pulp compartment distance.
vec2 fruitTexel(vec2 ij){
    vec2 tile=floor(ij/256.0);
    float z=(tile.x+8.0*tile.y-31.5)/32.0;
    vec2 p=(mod(ij,256.0)-127.5)/116.0;
    float r=length(vec3(p,z));
    p-=vec2(0.04*z+0.016,-0.03);
    float a=atan(p.y,p.x)+0.12*z;
    float b=a+0.071*sin(3.0*a)+0.043*cos(5.0*a);
    float skin=r-1.0+0.007*sin(6.0*a)+0.004*cos(11.0*a);
    float wall=length(p)*abs(sin(b*5.0))*0.2;
    return vec2(skin,max(max(skin+0.102+0.012*sin(13.0*a),0.074+0.021*cos(10.0*b)-length(p)),0.006-wall));
}
vec2 layer(vec2 xy,float z){
    vec2 uv=sdfAtlasSliceUV(xy,z,vec2(256),8.0,vec2(2048));
    vec2 p=uv*2048.0-0.5,i=floor(p),f=fract(p);
    return mix(mix(fruitTexel(i),fruitTexel(i+vec2(1,0)),f.x),
               mix(fruitTexel(i+vec2(0,1)),fruitTexel(i+1.0),f.x),f.y);
}
vec2 scan(vec3 p){
    vec2 xy=p.xy*116.0+127.5;
    float z=p.z*32.0+31.5;
    return mix(layer(xy,floor(z)),layer(xy,ceil(z)),fract(z));
}


// Signed gap between closest pair of juice sac sites, plus local dome gradient.
vec4 sacs(vec2 p){
    vec2 g=floor(p), f=fract(p);
    float first=8.0, second=8.0, id=0.0;
    vec2 nearest=vec2(0);
    for(int i=-1;i<=1;i++)for(int j=-1;j<=1;j++){
        vec2 k=vec2(i,j);
        vec2 cell=vec2(k.x+g.x,mod(k.y+g.y,124.0));
        vec2 delta=f-k-0.12-0.76*hash22(cell);
        float d=dot(delta,delta);
        if(d<first){
            second=first;first=d;nearest=delta;id=hash12(cell+523.0);
        }else second=min(second,d);
    }
    return vec4(nearest,sqrt(second)-sqrt(first),id);
}
float sq(float x){return x*x;}
float spot(vec2 p,vec2 center,float width){
    vec2 v=(p-center)/width;
    return exp(-dot(v,v));
}
vec3 water(vec2 p,float t){
    vec2 w=p+vec2(0.32,-0.2)*sin(t+p.y);
    float rays=valueNoise(vec2(w.x+0.55*p.y,w.y*0.09)*4.0);
    vec3 c=vec3(0.001,0.016,0.026)*exp(1.55*p.y-0.8*p.x)*(0.35+1.7*rays);
    c+=vec3(0.048,0.32,0.38)*spot(p,vec2(-1.32,1.18),0.72);
    c+=vec3(0.029,0.014,0.004)*spot(p,vec2(0.2,0.0),0.92);
    return c;
}
// Fresnel band and inverted image of the strip light at the foot of the bubble.
vec3 pearl(vec3 c,vec2 b,float blur,float strength){
    float r=length(b);
    float glint=spot(b,vec2(-0.34,0.59),0.115+blur)+0.6*spot(b,vec2(-0.58,0.43),0.08+blur);
    float arc=exp(-sq((r-0.76)/(0.085+blur)))*smoothstep(0.24,0.68,-b.y+0.22*b.x);
    float ring=exp(-sq((r-0.955)/(0.035+blur)));
    vec3 v=c*(0.25+0.62*exp(-5.0*r*r))+vec3(0.68,0.92,1.0)*(0.32*ring+2.2*arc+6.0*glint)/(1.0+8.0*blur);
    return mix(c,v,strength*(1.0-smoothstep(1.0-blur,1.0+blur,r)));
}
vec3 stream(vec3 c,vec2 p,float t,float scale,float seed,float blur,float speed){
    // The wrap is above and below the gate. Each column has an independent phase.
    float col=floor(p.x*scale+seed);
    float h=hash12(vec2(col,seed));
    float rows=ceil(2.6*scale);
    vec2 cell=vec2(p.x*scale+seed,(p.y-2.6*h)*scale-rows*t/cycle*speed);
    vec2 id=vec2(col,mod(floor(cell.y),rows));
    vec3 u=hash33(vec3(id,seed));
    float size=0.018+0.142*pow(u.z,4.0);
    vec2 b=fract(cell)-0.5-0.285*(u.xy-0.5);
    b.x+=0.054*sin(2.0*t+7.0*u.x+p.y*4.0);
    return pearl(c,b/size,min(0.72,blur+scale/(iResolution.y*size)),(0.38+0.58*h)/(1.0+blur*3.0));
}

vec3 flesh(vec2 p,vec2 d,float light,vec3 halfDir){
    float fine=valueNoise(p*183.0);
    vec3 pores=valueNoiseD(p*68.0);
    float mottled=valueNoise(p*14.0);
    float edge=d.y+0.009*(pores.x-0.5)+0.004*(fine-0.5);
    float r=length(p);
    float a=atan(p.y,abs(p.x)+abs(p.y)<0.000001?0.000001:p.x);
    // Fan out from the heart. A whole number of periods avoids a seam at -pi.
    float bend=0.035*sin(5.0*a+4.0*r)+0.024*sin(8.0*a-2.0*r);
    vec2 v=vec2(r*12.0,(a+bend)*124.0/cycle);
    v+=vec2(0.39,0.67)*(valueNoise(p*17.0)-0.5)+0.11*(pores.x-0.5);
    vec4 s=sacs(v);
    vec2 slope=turn(a)*(s.xy*vec2(0.5,1.26));
    vec3 n=normalize(vec3(slope+0.13*pores.yz,1.0));
    float membrane=exp(-9.0*s.z);
    float ruby=smoothstep(0.32,0.78,0.61*valueNoise(3.7*p)+0.23*mottled+0.16*s.w+0.12*r);
    vec3 juice=mix(vec3(2.9,0.58,0.009),vec3(0.72,0.012,0.006),ruby);
    juice*= (0.36+0.96*s.w)*(0.57+0.74*fine)*(0.66+0.67*pores.x);
    juice*= (0.7+0.52*n.y-0.33*n.x+0.51*membrane);
    juice+=vec3(0.46,0.138,0.036)*(0.43*membrane+0.75*exp(-abs(edge)*92.0));
    float damp=exp(-sq((edge+0.01)*62.0));
    float glint=pow(max(0.0,dot(n,halfDir)),95.0);
    vec3 pith=vec3(1.26,0.85,0.4)*(0.43+0.75*fine+0.41*pores.x);
    pith*=0.75+0.3*mottled+0.19*cos(310.0*d.x+4.0*pores.x)*smoothstep(0.77,0.94,r);
    pith*=0.25+0.75*smoothstep(0.018,0.062,r+0.02*(mottled-0.5));
    vec3 c=mix(juice,pith,smoothstep(-0.009,0.005,edge));
    c=mix(c,vec3(1.45,0.195,0.001)*(0.25+fine+0.52*pores.x),smoothstep(-0.046,-0.031,d.x+0.011*pores.x));
    c*=light;
    float wet=1.0-smoothstep(-0.004,0.006,edge);
    vec3 film=normalize(vec3(0.44*pores.yz+0.55*slope,1.0));
    float sheen=pow(max(0.0,dot(film,halfDir)),49.0);
    c+=vec3(1.0,0.94,0.82)*(glint*(1.45+2.5*damp)*wet+sheen*(0.16+1.8*wet));

    return c;
}

vec3 exposure(vec2 uv,float t){
    vec3 bg=water(uv,t);
    bg=stream(bg,uv,t,1.34,7.0,0.47,1.0);
    bg=stream(bg,uv,t,4.7,14.0,0.07,1.0);
    bg=stream(bg,uv,t,2.42,9.0,0.015,1.0);
    bg=stream(bg,uv,t,8.2,23.0,0.22,1.0);
    float roll=0.54+0.068*sin(t+0.4);
    float tilt=lean+0.155*cos(t);
    vec2 screen=turn(-roll)*(uv-vec2(0.16+0.052*cos(t),0.047*sin(t)))/0.888;
    vec2 q=vec2((screen.x-halfCut*sin(tilt))/cos(tilt),screen.y);
    if(length(q)>1.42)return bg;
    vec3 point=vec3(q,halfCut);
    point.xz=turn(cutAngle)*point.xz;
    vec2 d=scan(point/max(1.0,length(point)))+max(0.0,length(point)-1.0);
    vec3 key=normalize(vec3(-0.46,0.82,0.34));
    key.xy=turn(-roll)*key.xy;
    vec3 view=vec3(-sin(tilt),0,cos(tilt));
    key.xz=turn(tilt)*key.xz;
    float light=0.14+1.8*spot(q,vec2(-0.53,0.62),0.82)+0.53*spot(q,vec2(0.71,-0.3),0.48);
    vec3 c=bg;
    // Project the curved side of the peel between two parallel saw planes.
    if(d.x>-0.025 && q.x<0.0){
        // The nearest point on the projected sweep determines coverage at the poles.
        float endZ=clamp(screen.x/sin(tilt),-halfCut,halfCut);
        vec2 rim=vec2((screen.x-endZ*sin(tilt))/cos(tilt),screen.y);
        vec3 probe=vec3(normalize(rim+vec2(-0.00001,0))*sqrt(1.0-halfCut*halfCut),halfCut);
        probe.xz=turn(cutAngle)*probe.xz;
        float radius=sqrt(1.0-halfCut*halfCut)-scan(probe).x;
        float side=length(rim)-radius;
        float x=-sqrt(max(0.0,radius*radius-screen.y*screen.y));
        float z=clamp((screen.x-x*cos(tilt))/sin(tilt),-halfCut,halfCut);
        vec2 st=vec2(atan(screen.y,-x+0.00001),z);
        vec3 pore=valueNoiseD(st*63.0);
        vec3 normal=normalize(vec3(x,screen.y,z)+vec3(screen.y*pore.y,-x*pore.y,pore.z)*0.18);
        normal=normalize(mix(normal,vec3(0,0,1),0.65*smoothstep(halfCut-0.023,halfCut,z)));
        float diffuse=max(0.0,dot(normal,key));
        vec3 skin=vec3(1.0,0.148,0.002)*(0.055+diffuse*1.6)*(0.21+0.94*pore.x+0.33*valueNoise(st*157.0));
        skin+=vec3(0.9)*pow(max(0.0,dot(normal,normalize(key+view))),32.0);
        c=mix(bg,skin,(1.0-smoothstep(-0.004,0.004,side)));
    }
    if(d.x<0.004){
        vec3 cut=flesh(q,d,light,normalize(key+view));
        cut+=vec3(1.0,0.61,0.14)*exp(-abs(d.x+0.008)*124.0)*max(0.0,q.y);
        // Bubbles nucleate in pores and remain fixed in the cut plane.
        for(int j=0;j<2;j++){
            float k=10.0+float(j)*16.0;
            vec2 tile=q*k+5.7;
            vec3 seed=hash33(vec3(floor(tile),k));
            vec2 off=(fract(tile)-0.5-0.34*(seed.xy-0.5))/k;
            float rad=(0.061+0.112*seed.z)*(0.95+0.05*sin(t+seed.x*cycle))/k;
            float amount=smoothstep(0.74,0.96,seed.z)*smoothstep(0.51,0.91,length(q))*(1.0-smoothstep(-0.046,-0.022,d.x));
            vec2 b=turn(roll)*vec2(off.x*cos(tilt),off.y)/rad;
            cut*=1.0-amount*0.62*spot(b,vec2(0.35,-0.42),1.02);
            cut=pearl(cut,b,0.12,amount);
        }
        c=mix(c,cut,1.0-smoothstep(-0.004,0.004,d.x));
    }
    return c;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float t=cycle*mod(iTime,3.0)/3.0;
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 c=vec3(0);
    for(int i=0;i<4;i++){
        vec2 offset=turn(0.46)*(vec2(i%2,i/2)-0.5);
        c+=0.25*tonemapAgXPunchy(exposure(uv+offset/iResolution.y,t));
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1);
}
