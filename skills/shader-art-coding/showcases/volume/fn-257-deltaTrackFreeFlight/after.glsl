// Sanguinello | transmitted light study
const float TAU_F = 6.283185307;
const int FLIGHTS = 32;

// Nearest two juice vesicles and the identity of the first.
vec3 vesicles(vec2 p){
    vec3 v=vec3(8.0);
    for(int j=-1;j<=1;j++) for(int i=-1;i<=1;i++){
        vec2 k=floor(p)+vec2(i,j);
        vec2 q=k+0.1+0.8*hash22(k)-p;
        float d=dot(q,q);
        if(d<v.x) v=vec3(d,v.x,hash12(k));
        else v.y=min(v.y,d);
    }
    v.xy=sqrt(v.xy);
    return v;
}

const float CUT=0.575;
const float DEPTH=0.19;
const float TILT=0.79;
const vec2 OFFSET=vec2(0.74,-0.06);
const vec2 CENTRE=vec2(-0.365,0.095);
float beam(vec2 p,float t){
    float x=p.x+0.62*p.y-0.89*sin(t)+0.14*cos(t)*p.y;
    return 0.27+1.9*exp(-3.8*x*x)+0.5*exp(-35.0*(x+0.87)*(x+0.87));
}
// Integrate first interactions in a locally homogeneous column.
// Flight in units of slice thickness. A miss sees the source directly.
vec3 pulpLight(vec2 p,float t,float density,vec3 dye){
    vec3 l=vec3(0.0);
    for(int i=0;i<FLIGHTS;i++){
        float z=deltaTrackFreeFlight(density,(float(i)+0.5)/float(FLIGHTS));
        float depth=min(z,1.0);
        vec3 incident=exp(-dye*(1.0-0.58*depth));
        l+=z<1.0 ? 0.29*incident*beam(p+vec2(-0.24,0.13)*z,t) : exp(-dye)*beam(p,t);
    }
    return l/float(FLIGHTS);
}
float rim(vec2 p){
    return length(p)-1.0+0.023*fbm(3.2*p,4)+0.003*fbm(p*48.0,2);
}
float notch(vec2 p){
    return dot(vec2(p.x,abs(p.y)),vec2(sin(CUT),-cos(CUT)));
}
float shape(vec2 p,float signCut){
    return max(rim(p),signCut*notch(p));
}
float sq(float x){return x*x;}

// Backlit slate-textured glass. Water beads focus the window on their far edges.
vec3 slate(vec2 p,float t){
    vec2 st=mat2(0.91,0.41,-0.41,0.91)*p;
    float f=fbm(st*vec2(5.0,14.0),5);
    float grit=fbm(st*vec2(76.0,154.0),3);
    vec3 c=vec3(0.028,0.047,0.061)*exp(1.1*f+0.62*grit);
    float sky=exp(-1.9*sq(p.x+0.6*p.y+0.5-0.3*sin(t)));
    c*=0.5+sky*(1.15+p.y);
    for(int j=0;j<2;j++){
        vec2 u=p*(j==0?4.8:12.0)+float(j)*19.0;
        vec2 id=floor(u);
        vec2 q=fract(u)-0.5+0.51*(hash22(id)-0.5);
        float rnd=hash12(id);
        q/=0.03+0.178*pow(rnd,4.0);
        float d=length(q);
        float w=0.06+0.15*float(j);
        float lens=1.0-smoothstep(1.0-w,1.0+w,d);
        vec2 key=vec2(-0.52+0.09*cos(t),0.61);
        c*=1.0-0.68*exp(-1.7*sq(length(q+key*0.6)));
        vec3 glass=c*(0.22+1.6*exp(-5.0*sq(length(q+key))));
        glass+=vec3(0.7,0.88,1.0)*(0.095*pow(min(1.0,d),5.0)+2.3*exp(-42.0*sq(length(q-key*0.76)))+0.1*exp(-9.0*sq(length(q+key))));
        c=mix(c,glass,lens);
    }
    return c;
}
// Tapered seed coat, rolled lip, recessed hilum and small wet highlight.
vec3 pip(vec3 pulp,vec2 pos,float a,float light){
    vec2 z=mat2(cos(a),-sin(a),sin(a),cos(a))*pos/vec2(0.080,0.033);
    z.y/=clamp(1.0+0.38*z.x,0.5,1.5);
    float r=length(z);
    float glint=exp(-13.0*dot(z-vec2(0.18,0.45),z-vec2(0.18,0.45)));
    float lip=exp(-190.0*sq(r-0.84));
    float seam=exp(-83.0*sq(z.y-0.09*sin(3.0*z.x)));
    float hilum=exp(-28.0*sq(length(z+vec2(0.69,0.0))));
    vec3 shell=vec3(1.0,0.72,0.31)*(0.59+0.26*z.y+0.25*lip-0.12*seam-0.31*hilum);
    shell*=0.69+0.32*light;
    shell+=vec3(0.9,0.99,0.85)*glint;
    pulp*=1.0-0.76*exp(-6.0*abs(r-1.0));
    return mix(pulp,shell,1.0-smoothstep(0.87,1.0,r));
}
vec3 photo(vec2 uv,float t){
    vec2 p=(uv-CENTRE)/vec2(1.0,TILT);
    vec2 floorP=p+vec2(0.0,DEPTH/TILT);
    float contact=min(shape(floorP,1.0),shape(floorP-OFFSET,-1.0));
    vec2 s=floorP+vec2(-0.105,0.115);
    float shade=min(shape(s,1.0),shape(s-OFFSET,-1.0));
    vec3 ground=slate(floorP,t)*(0.16+0.84*smoothstep(-0.12,0.19,shade))
        *(1.0-0.84*exp(-21.0*max(contact,0.0)));
    ground*=0.77+0.33*beam(p,t);
    // Both cut faces are planes. Solve y directly before testing their
    // radial extent, including the narrow tip where the planes meet.
    vec2 w=p-OFFSET;
    float mainTop=shape(p,1.0), wedgeTop=shape(w,-1.0);
    float tip=-w.x*tan(CUT);
    bool wedgeFace=w.x>=0.0 && w.y<tip && (tip-w.y)*TILT<=DEPTH
                   && rim(vec2(w.x,tip))<=0.0;
    float piece=(wedgeTop<=0.0 || wedgeFace ||
        (mainTop>0.0 && w.x>0.72 && w.y<0.0))?-1.0:1.0;
    vec2 q=piece<0.0?w:p;
    float top=piece<0.0?wedgeTop:mainTop;
    float h=0.0;
    if(top>0.0){
        float plane=q.x*tan(CUT)*piece;
        if(q.x>=0.0 && q.y<plane && (piece<0.0 || notch(q)>0.0)
           && rim(vec2(q.x,plane))<=0.0){
            h=(plane-q.y)*TILT;
            q.y=plane;
        }else{
            float y=-sqrt(max(1.0-q.x*q.x,0.0));
            for(int i=0;i<6;i++){
                y+=rim(vec2(q.x,y))/max(0.32,-y);
                y=clamp(y,-1.1,0.0);
            }
            h=(y-q.y)*TILT;
            q.y=y;
        }
    }
    float edge=rim(q);

    float side=smoothstep(-0.006,0.006,top);
    float rad=length(q);
    vec2 b=q-vec2(-0.028,0.019)*(1.0-rad);
    float a=atan(b.y,b.x+0.000001);
    float angle=a*11.0/TAU_F+0.085*sin(3.0*a)+0.06*sin(5.0*a)+0.06*fbm(b*6.0,4);
    float mid=(floor(angle)+0.5)*TAU_F/11.0;
    vec2 local=mat2(cos(mid),-sin(mid),sin(mid),cos(mid))*b;
    float seam=length(b)*(0.5-abs(fract(angle)-0.5))*TAU_F/11.0;
    vec2 grain=q+vec2(0.22,1.0)*h;
    float fibre=fbm(grain*47.0,3);
    float core=length(b)-0.067+0.035*fbm(q*19.0,3);
    float inner=-edge-0.104+0.036*fbm(7.0*q,4);
    float dist=min(inner,min(core,seam-0.005))-0.011*fibre;
    dist-=0.022*exp(-50.0*abs(inner-seam));
    dist=mix(dist,min(inner,core)-0.012*fibre,side);
    float flesh=smoothstep(-0.004,0.009,dist);
    float threads=fbm(local*vec2(19.0,205.0)+fibre+28.0*h,3);
    flesh*=1.0-0.48*smoothstep(0.05,0.49,threads)*exp(-25.0*abs(dist));
    vec2 coord=local*vec2(10.0,36.0)+vec2(4.0,32.0)*h;
    coord.y+=2.4*sin(local.x*3.0+mid*4.0)+1.1*fbm(9.0*q,4);
    vec3 v=vesicles(coord+0.18*fibre);
    float bulge=smoothstep(0.0,0.51,v.y-v.x);
    float pigment=fbm(4.2*grain,5)+0.16*(v.z-0.5)+0.09*fibre;
    float red=smoothstep(-0.16,0.22,pigment+0.14*rad);
    vec3 dye=mix(vec3(0.04,1.67,5.5),vec3(1.3,6.7,7.2),red);
    float sigma=0.32+1.48*v.z+0.51*bulge;
    vec3 juice=3.7*pulpLight(p,t,sigma,dye);
    juice*=0.72+0.52*bulge+0.23*fibre+0.24*threads;
    float lamp=beam(p,t);
    vec3 pith=vec3(0.89,0.59,0.28)*(0.39+0.54*lamp)*exp(0.57*fibre+0.33*fbm(grain*132.0,3));
    pith*=1.0-0.8*smoothstep(0.02,0.067,-core);
    vec3 c=mix(pith,juice,flesh);
    float peel=smoothstep(-0.043,-0.028,edge+0.018*fibre+0.008*threads);
    vec2 rindUV=mix(q,vec2(a+0.04*h,h),side);
    vec3 glands=vesicles(rindUV*58.0);
    float pore=exp(-17.0*glands.x*glands.x);
    vec3 rind=vec3(1.0,0.18,0.006)*(0.8+0.38*glands.z-0.48*pore+0.4*fibre);
    c=mix(c,rind,peel);
    // Relief and a broad strip reflected in the juice film.
    float height=mix(0.001*fibre,0.005*bulge+0.00065*fibre+0.001*v.z,flesh);
    height=mix(height,-0.002*pore+0.0005*fibre,peel);
    height-=0.013*exp(-78.0*abs(top));
    vec2 slope=vec2(dFdx(height),dFdy(height))*iResolution.y*0.5;
    vec3 n=normalize(vec3(-slope,1.0));
    vec3 halfV=normalize(vec3(-0.27+0.17*cos(t),0.28,1.0));
    float spec=max(dot(n,halfV),0.0);
    c*=mix(1.0,0.23+0.18*max(-q.x,0.0),side)*(1.0-0.77*smoothstep(0.11,DEPTH,h));
    c+=vec3(1.0,0.94,0.84)*(0.89*pow(spec,82.0)+0.068*pow(spec,23.0))
        *(0.07+0.8*flesh+0.23*peel)*(1.0-0.85*side);
    // Pitted oil glands catch the long, cool window near the left rim.
    float sheen=exp(-14.0*sq(q.x+0.81+0.09*cos(t)));
    c+=side*peel*vec3(0.41,0.36,0.31)*sheen*(0.5+fibre)*(1.0-pore)*exp(-7.0*h);
    if(side==0.0 && rad<0.55){
        c=pip(c,q-vec2(-0.306,0.084),2.94,lamp);
        c=pip(c,(q-vec2(-0.145,-0.288))*1.26,-2.04,lamp);
    }
    float outside=max(max(h-DEPTH,-h),shape(q,piece));
    return mix(c,ground,smoothstep(0.0,0.004,outside));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0.0);
    for(int k=0;k<4;k++){
        vec2 offset=vec2(k%2,k/2)*0.5-0.25;
        vec2 uv=(2.0*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        vec3 light=photo(uv,TAU_F*fract(iTime/3.0));
        light*=1.0-0.1*dot(uv,uv);
        c+=0.25*tonemapACES(max(light,vec3(0.0)));
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.0);
}
