// Last train, first snow — a dendrite on the outside of a carriage window.
// @render time=1.2
#define DEBUG_MODE 0 // 1 distance | 2 surface normals
#define SAMPLES 10
const vec3 blue=vec3(0.28,0.68,1.12);
const vec3 gold=vec3(1.0,0.35,0.078);
const float SIXTH=1.04719755;
mat2 spin(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}
float sq(float x){return x*x;}
float bell(float x){return exp(-x*x);}

// Extend a point-ended prism between two nuclei.
float needle(vec2 p,float span,float width){
    p.x -= clamp(p.x,0.0,span);
    return width*hexEdgeDistance(p.yx/width);
}
// Distance inside the union, top relief and internal cavity mask.
vec3 crystal(vec2 p){
    float sector=floor(atan(p.y,p.x+1e-8)/SIXTH+0.5);
    vec2 q=spin(-sector*SIXTH)*p;
    float side=sign(q.y);
    q.y=abs(q.y);
    vec2 seed=floor(10.0*vec2(cos(sector*SIXTH),sin(sector*SIXTH))+0.5);
    float end=0.83+0.052*hash12(seed+3.0);
    float core=0.475*hexEdgeDistance(p/0.475);
    float stem=needle(q,end,0.105);
    float tip=needle(q-vec2(end-0.105,0),0.105,0.132);
    float edge=max(tip,stem);
    float vein=needle(q,end+0.03,0.026);
    float air=needle(q-vec2(0.226,0.029),end-0.29,0.012);
    for(int j=0;j<7;j++){
        float f=float(j);
        vec2 k=hash22(seed+vec2(f*7.0,side*5.0));
        vec2 b=spin(-SIXTH)*(q-vec2(0.226+0.087*f+0.016*k.x,0.0));
        float l=(0.197-0.014*f+0.068*sin(f*1.04-1.2))*(0.76+0.39*k.y);
        l=min(l,0.146+f*0.088);
        float w=0.038+0.027*k.x;
        float d=needle(b,l,w);
        d=max(d,needle(b-vec2(l*0.67,0),0.33*l,w*(1.0+0.44*k.y)));
        edge=max(edge,d);
        vein=max(vein,needle(b,l,0.013));
        air=max(air,needle(b-vec2(0.061,0),max(l-0.074,0.0),0.006));
        if(l>0.135 && j>0){
            for(int i=0;i<3;i++){
                vec2 twig=spin(SIXTH)*(b-vec2(l*(0.43+float(i)*0.18),0.0));
                edge=max(edge,needle(twig,0.032+0.036*k.x,0.016+0.008*k.y));
            }
        }
    }
    float e=max(core,edge);
    float h=0.013*smoothstep(0.0,0.009,e)+0.22*min(e,0.035);
    h+=0.005*smoothstep(0.011,0.015,e)+0.006*smoothstep(-0.002,0.009,vein);
    h+=0.008*smoothstep(0.02,0.045,stem);
    float plate=0.265*hexEdgeDistance(p.yx/0.265);
    // Tapered air channels terminate short of the two growth fronts.
    float pore=needle(q-vec2(0.091,0),0.074+0.011*hash12(seed+9.0),0.014+0.18*q.x);
    float rings=sin(core*465.0+1.3*valueNoise(p*16.0));
    float etch=0.00034*rings*(0.3+valueNoise(32.0*p));
    h=mix(h,0.031+etch+0.005*bell((core-0.025)/0.007)+0.004*bell((core-0.046)/0.004)
       +0.012*smoothstep(0.0,0.009,plate)-0.007*smoothstep(0.003,0.011,pore)
       -0.009*smoothstep(0.058,0.068,plate)+0.006*bell((plate-0.094)/0.006),smoothstep(0.0,0.01,core));
    h+=0.00068*valueNoise(p*45.0)+0.00025*valueNoise(p*119.0);
    // Small inclusions along growth steps, kept fixed in crystal space.
    vec2 g=p*42.0;
    vec2 k=hash22(floor(g));
    float bubble=(0.16-length(fract(g)-0.2-0.6*k))/42.0;
    bubble=min(bubble,(0.18-k.x)*0.2);
    return vec3(e,h,max(max(air,pore),bubble));
}
// Condensate on the pane. Each cap gathers the same moving strip light.
vec3 pane(vec2 p,vec3 bg,float lamp,float edge){
    float mist=valueNoise(p*3.5+6.0)*0.65+valueNoise(p*13.0)*0.35;
    float frost=smoothstep(0.59,0.96,mist)+0.63*exp(-abs(edge)*17.0);
    vec3 light=blue*(0.23+0.38*mist)+gold*bell((p.x+0.42*p.y-lamp)*2.4)*(1.0-smoothstep(1.6,2.54,abs(lamp)));
    vec3 c=bg+light*0.052*frost*valueNoise(p*77.0);
    for(int j=0;j<3;j++){
        float z=float(j);
        vec2 g=p*(9.0+18.0*z)+28.4*z;
        vec2 id=floor(g);
        vec2 k=hash22(id);
        float rad=0.048+0.164*sq(k.x);
        vec2 a=(fract(g)-0.24-0.52*hash22(id+8.0))/rad;
        float d=length(a);
        float cap=(1.0-smoothstep(0.81,1.13,d))*smoothstep(0.93,1.03,k.y+0.57*frost+z*0.037);
        float glint=bell(length(a-vec2(-0.38,0.45))*3.9);
        float arc=bell((d-0.8)*5.0)*max(0.0,0.5*a.x-a.y);
        c=mix(c,c*0.43+light*(0.03+0.69*arc+2.7*glint),cap);
    }
    return c;
}
vec3 city(vec2 p,float t){
    float glow=bell((p.x+1.1)*1.6)*bell((p.y-0.49)*1.9);
    vec3 c=blue*(0.004+0.23*glow+0.02*valueNoise(p*2.0));
    for(int j=0;j<4;j++){
        float z=float(j);
        vec2 a=p*(1.4+z)+z*7.2+vec2(0.085*sin(t+0.35*z),0.0);
        vec2 id=floor(a);
        vec2 r=hash22(id);
        float d=length(fract(a)-0.35-0.30*r);
        float s=0.112+0.12*r.x;
        c+=mix(gold,blue,step(0.62,r.y))*pow(r.x,9.0)*(1.0-smoothstep(s-0.115,s+0.115,d))
          *(0.009+glow+0.57*bell((p.x-1.36)*2.2)*bell((p.y+0.39)*3.0));
    }
    // Receding row of station lights, continuous across the film loop.
    vec2 rail=vec2(1.72*p.x-t/6.2831853, p.y+0.24*p.x+0.16);
    float d=length(vec2((fract(rail.x)-0.5)*0.58,rail.y));
    c+=gold*(0.25*bell(rail.y*3.4)+1.6*(1.0-smoothstep(0.048,0.149,d)))*smoothstep(0.4,1.7,p.x);
    return c;
}
vec3 photo(vec2 uv,float t){
    mat2 rot=spin(-0.31);
    vec2 p=rot*(uv+vec2(0.094,0.0));
    p+=0.004*vec2(valueNoise(p*15.0),valueNoise(p*16.0+8.0))+0.0016*valueNoise(p*78.0);
    vec3 m=crystal(p);
    float lamp=2.55*(t/3.14159265-1.0);
    vec3 back=city(uv,t);
    if(DEBUG_MODE==1)return vec3(max(m.x,0.0)*12.0);
    if(m.x<0.0)return pane(uv,back*(1.0-0.45*exp(m.x*165.0)),lamp,m.x);
    vec2 a=vec2(0.0016,0);
    vec2 slope=vec2(crystal(p+a).y-crystal(p-a).y,crystal(p+a.yx).y-crystal(p-a.yx).y)/0.0032;
    vec3 n=normalize(vec3(-slope,1.0));
    if(DEBUG_MODE==2)return n*0.5+0.5;
    vec3 r=reflect(vec3(0,0,-1),n);

    float light=bell((uv.x+uv.y*0.42-lamp)*3.1);
    // Offset the transmitted field and sample strip reflections on the outer face.
    vec3 c=city(uv+n.xy*1.38,t)*0.66;
    c+=blue*(0.025+0.096*bell((uv.y+uv.x*0.35-0.11)*6.0))*smoothstep(0.012,0.086,m.x);
    vec3 scatter=blue*(0.4+0.36*uv.y)+gold*light;
    c+=scatter*(0.023+0.19*exp(-m.x*260.0)+0.22*smoothstep(-0.001,0.003,m.z));
    c+=vec3(0.63,0.89,1.0)*pow(1.0-n.z,2.0)*3.2;
    c+=vec3(0.69,0.88,1.0)*3.7*bell((r.y+0.38*r.x-0.61+uv.y*0.18)*8.0);
    c+=blue*1.7*bell((r.x-0.5*r.y+0.45+uv.x*0.4)*12.0);
    c+=gold*14.0*bell((r.x+0.31*r.y+uv.x*0.92-lamp)*8.0)*smoothstep(0.03,0.38,length(r.xy));
    c+=scatter*1.45*bell((m.z-0.001)*670.0);
    return c;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0);
    for(int i=0;i<SAMPLES;i++){
        vec2 offset=spin(float(i)*2.39996)*vec2(sqrt((float(i)+0.5)/float(SAMPLES)),0);
        vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
        float defocus=1.0+2.2*smoothstep(0.32,1.05,abs(uv.y-0.32*uv.x));
        uv+=offset*defocus/iResolution.y;
        c+=tonemapAgX(photo(uv,6.2831853*fract(iTime/3.0))*0.94);
    }
    fragColor=vec4(linearToSrgb(c/float(SAMPLES))+ditherTPDF(fragCoord,0),1.0);
}
