// Love letter | @render time=0.72
const float turn=6.28318530718;
const float R=0.47; // finished inradius, also height of each resting axis
const float bevel=0.043;
const float leadRadius=0.174;
const float tipRadius=0.048;
const float slope=0.29;
const float intercept=tipRadius*sqrt(1.0+slope*slope);
const float cycle=3.0;
float phase;
vec3 tip;
mat3 basis;
vec2 path(float a){
    float s=sin(a);
    return vec2(-1.22,-0.27)+vec2(1.66*s*s*s,
        0.104*(13.0*cos(a)-5.0*cos(2.0*a)-2.0*cos(3.0*a)-cos(4.0*a)));
}
mat3 frame(vec3 axis){
    vec3 x=normalize(vec3(-axis.y,axis.x,0));
    return mat3(x,cross(axis,x),axis);
}
vec3 localPoint(vec3 p,int id){
    if(id==1)return (p-tip)*basis;
    if(id==2)return (p-vec3(-3.01,1.82,R))*frame(vec3(-0.8,0.6,0));
    return (p-vec3(1.97,-1.82,R))*frame(vec3(0.96,-0.28,0));
}
float pencil(vec3 q){
    float body=sdHexPrism(q-vec3(0,0,6),vec2(R-bevel,6.3))-bevel;
    // Project onto the sharpening line. Behind its tangent point use the worn cap.
    float rho=length(q.xy);
    float cone=q.z+slope*rho<0.0 ? length(q)-tipRadius :
        (rho-slope*q.z-intercept)*inversesqrt(1.0+slope*slope);
    return max(body,cone);
}
vec2 map(vec3 p){
    vec2 d=vec2(p.z,0);
    for(int i=1;i<=3;i++){
        float h=pencil(localPoint(p,i));
        if(h<d.x)d=vec2(h,i);
    }
    return d;
}
vec3 normalAt(vec3 p){
    vec2 e=vec2(0.004,0);
    return normalize(vec3(map(p+e.xyy).x-map(p-e.xyy).x,
        map(p+e.yxy).x-map(p-e.yxy).x,map(p+e.yyx).x-map(p-e.yyx).x));
}
float shadow(vec3 p,vec3 l){
    float t=0.008,v=1.0;
    for(int i=0;i<36;i++){
        float h=map(p+l*t).x;
        v=min(v,2.55*h/t);
        if(h<0.001||t>6.0)break;
        t+=h;
    }
    return smoothstep(0.0,1.0,v);
}
// Nearest trace carries transverse offset and deposition time.
vec2 traceInk(vec2 p){
    float best=100.0;
    vec2 trace=vec2(0);
    vec2 a=path(0.0);
    for(int i=1;i<=112;i++){
        vec2 b=path(turn*float(i)/112.0);
        vec2 v=b-a,w=p-a;
        float t=clamp(dot(w,v)/dot(v,v),0.0,1.0);
        vec2 d=w-v*t;
        if(dot(d,d)<best){
            best=dot(d,d);
            trace=vec2(sign(v.x*w.y-v.y*w.x)*sqrt(best),(float(i-1)+t)/112.0);
        }
        a=b;
    }
    return trace;
}
float line(float d,float width){
    return 1.0-smoothstep(width,width+0.009,abs(d));
}
vec3 paper(vec2 p){
    float tooth=valueNoise(p*97.0);
    float fiber=valueNoise(p*vec2(20,127));
    float grain=tooth*0.7+fiber*0.3;
    vec3 sheet=vec3(0.82,0.70,0.52)*(0.71+0.36*grain+0.08*valueNoise(p*5.0)+0.12*valueNoise(p*1.7));
    vec2 grid=abs(fract(mat2(0.985,0.173,-0.173,0.985)*p*1.68)-0.5);
    sheet*=mix(vec3(1),vec3(0.65,0.81,0.9),line(min(grid.x,grid.y),0.003));
    vec2 tr=traceInk(p);
    float a=tr.y*turn;
    float age=fract(phase/turn-tr.y);
    float fresh=(1.0-smoothstep(0.0,0.64,age))*smoothstep(0.0,0.004,age);
    float x=tr.x+0.008*sin(17.0*a)+0.006*sin(39.0*a)+0.03*(grain-0.5);
    float w=0.034+0.023*fresh+0.011*sin(5.0*a);
    float ink=(1.0-smoothstep(w*0.4,w+0.019,abs(x)))*clamp(grain+0.29+0.53*fresh,0.0,1.0);
    for(int i=0;i<4;i++){
        float k=float(i);
        float s=tr.x+0.056*sin(3.0*a+k*4.0)+0.027*sin(8.0*a+3.0*k)+0.009*sin(29.0*a+k);
        ink=max(ink,line(s,0.001+0.002*k)*grain*0.97);
    }
    vec3 red=vec3(0.68,0.012,0.02);
    // Light diagonal test strokes, feathered just inside the contour.
    float u=17.0*(p.y-0.78*p.x+0.048*sin(3.0*p.x)+0.015*valueNoise(p*7.0));
    float hatching=line((fract(u)-0.5)/17.0,0.002);
    float extent=0.08+0.46*valueNoise(vec2(floor(u),3.0));
    sheet=mix(sheet,red,hatching*grain*0.72*smoothstep(0.0,0.04,-tr.x)*
        (1.0-smoothstep(0.05,extent,-tr.x)));
    sheet=mix(sheet,red,0.32*exp(-14.0*abs(x))*tooth);
    sheet=mix(sheet,red*(0.5+0.34*grain),ink);
    // Broken grains of wax with a sunward lip and a tiny contact shadow.
    vec2 cell=p*11.0;
    vec2 id=floor(cell);
    vec2 v=fract(cell)-0.5+0.55*(hash22(id)-0.5);
    float size=pow(hash12(id+9.0),11.0)*0.155;
    size*=1.0-smoothstep(0.06,0.48,abs(tr.x));
    float r=length(v*vec2(1,1.45));
    sheet*=1.0-0.56*(1.0-smoothstep(size,size+0.09,length(v-vec2(0.07,-0.04))))*smoothstep(0.03,0.1,size);
    return mix(sheet,red*(0.55-2.0*v.x),smoothstep(0.03,0.09,size)*(1.0-smoothstep(size,size+0.05,r)));
}
vec3 photo(vec2 uv){
    vec3 eye=vec3(0,-0.6,0.8);
    vec3 p=vec3(uv.x,0.8*uv.y,0.6*uv.y)*2.68+eye*9.0;
    vec2 hit;
    for(int i=0;i<170;i++){
        hit=map(p);
        if(hit.x<0.00015)break;
        p-=eye*hit.x;
    }
    int id=int(hit.y);
    vec3 n=normalAt(p);
    vec3 l=normalize(vec3(-0.86,0.62,1));
    float sh=shadow(p+n*0.003,l);
    float ao=0.0;
    for(int j=1;j<=4;j++){
        float h=0.053*float(j*j);
        ao+=0.25*clamp(map(p+n*h).x/h,0.0,1.0);
    }
    vec3 albedo,spec=vec3(0);
    if(id==0){
        albedo=paper(p.xy);
    }else{
        vec3 q=localPoint(p,id);
        float r=length(q.xy);
        vec3 paint=id==1?vec3(0.54,0.008,0.016):id==2?vec3(0.99,0.45,0.018):vec3(0.006,0.165,0.19);
        float pores=valueNoise(q*vec3(86,86,5));
        vec2 wood=q.xy+0.005*valueNoise(q*5.0);
        float vein=valueNoise(wood*vec2(24,93));
        float ring=sin(102.0*(wood.y+0.46*wood.x*wood.x)+4.0*valueNoise(q*4.0));
        float shave=sin(155.0*q.z+3.0*valueNoise(q*9.0));
        albedo=mix(vec3(0.39,0.165,0.06),vec3(1.0,0.75,0.43),
            clamp(0.40*pores+0.40*vein+0.055+0.13*ring+0.032*shave,0.0,1.0));
        float chip=0.016*(pores-0.5);
        float edge=intercept+slope*q.z-r+min(chip,0.0);
        if(r<leadRadius+chip){
            albedo=paint*(0.43+0.42*pores+0.037*shave);
            spec=vec3(0.16*pow(max(0.0,dot(n,normalize(l+eye))),22.0)*sh);
        }else if(edge>0.004){
            float z=q.z;
            float streak=valueNoise(q*vec3(149,149,1.6));
            paint*=0.87+0.22*streak;
            float foil=max(line(z-1.94,0.009),line(z-2.02,0.025));
            float diamond=abs(z-2.36)+1.55*abs(q.x);
            foil=max(foil,line(diamond-0.185,0.007)*step(0.0,q.y));
            float emblem=abs(z-2.36)*0.49+1.5*abs(q.x);
            foil=max(foil,line(emblem,0.024)*step(0.0,q.y));
            foil*=smoothstep(0.06,0.28,pores);
            albedo=mix(paint*(0.88+0.2*pores),vec3(0.84,0.41,0.074)*(0.42+pores+1.8*pow(max(0.0,cos(5.0*z+3.0*q.x+q.y)),8.0)),foil);
            vec3 refl=reflect(-eye,n);
            float sky=smoothstep(0.15,0.9,refl.z);
            float panel=exp(-18.0*abs(refl.z-0.58+0.14*sin(1.3*z)+0.026*(pores-0.5)));
            float strip=exp(-38.0*abs(refl.x+0.43+0.075*q.z));
            spec=(0.045*sky+0.59*panel+0.34*strip)*mix(vec3(1,0.92,0.78),vec3(3.3,2.1,0.53),foil);
            spec+=vec3(1,0.84,0.61)*exp(-70.0*abs(refl.y-0.24+0.15*sin(z)+0.038*pores))*0.27;
            // A long white card in the lacquer. The bevel sees a narrow ribbon of it.
            float card=abs(refl.z+0.48+0.12*sin(1.6*z)+0.018*(streak-0.5));
            spec+=vec3(0.045,0.054,0.065)*exp(-16.0*card);
            spec+=vec3(0.118,0.043,0.026)*exp(-19.0*abs(refl.z+0.08+0.095*sin(1.75*z)+0.012*pores));
            spec+=foil*vec3(0.18,0.08,0.014);
        }
    }
    // Window falloff, soft-edged shadow of a mullion.
    float window=p.x*0.57-p.y;
    float sun=1.0-0.72*smoothstep(0.45,3.95,window);
    sun*=0.48+0.52*smoothstep(-4.5,-2.45,window);
    sun*=0.62+0.38*smoothstep(0.04,0.76,abs(window+3.62));
    vec3 light=vec3(1.0,0.89,0.74)*2.32*sun*sh*max(0.0,dot(l,n));
    vec3 fill=vec3(0.18,0.24,0.335)*(0.75+0.25*n.z)+vec3(0.32,0.19,0.09)*max(0.0,-n.z);
    vec3 c=albedo*(fill*ao+light)+spec*ao;
    return tonemapAgXPunchy(c*1.15/(1.0+0.16*dot(uv,uv)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float a=turn*fract(iTime/cycle);
    phase=a+0.27*sin(2.0*a);
    tip=vec3(path(phase),tipRadius);
    basis=frame(normalize(vec3(0.85,0.15+0.12*cos(phase),0.55+0.055*sin(phase))));
    vec3 col=vec3(0);
    for(int i=0;i<4;i++){
        vec2 offset=vec2(mod(float(i)*0.25+0.125,1.0),mod(float(i)*0.75+0.375,1.0))-0.5;
        col+=0.25*photo((2.0*(fragCoord+offset)-iResolution.xy)/iResolution.y);
    }
    fragColor=vec4(linearToSrgb(col)+ditherTPDF(fragCoord,0),1);
}
