// Silks of the flats | overhead, 1 scene unit = 1 metre
// @render time=0.35
const float PERIOD=3.0;
const float TA=6.283185307;
const float TIDE=0.038;
const int AA=2;
float phase;
mat2 spin(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}
float squareF(float x){return x*x;}
float soft(float d,float w){return 1.0-smoothstep(-w,w,d);}
vec2 survey(vec2 p){
    float axis=p.y-0.38*p.x-0.49*sin(1.24*p.x+0.3)-0.31*fbm(p,5);
    vec2 profile=channelCrossSection(abs(axis),0.17,2.38,-1.64,0.12);
    return vec2(profile.x,sign(axis)*profile.y);
}
// Small, overlapping lenses focus the same moving light on hide and sand.
float focusLight(vec2 p,vec2 drift){
    vec2 v=p*4.7;
    vec2 z=v+0.54*vec2(gradientNoise(v+drift),gradientNoise(v+4.2-drift.yx));
    float a=gradientNoise(z+0.36*drift);
    float b=gradientNoise(spin(0.83)*z-0.49*drift+10.3);
    return exp(-34.0*abs(a)) + exp(-36.0*abs(b)) + 2.0*exp(-28.0*(abs(a)+abs(b)));
}
float oval(vec2 p,vec2 radii){return (length(p/radii)-1.0)*min(radii.x,radii.y);}
float weld(float a,float b,float r){
    float x=max(r-abs(a-b),0.0);
    return min(a,b)-0.25*x*x/r;
}
// Local coordinates point along the swimming direction. Invert projected
// span compression before looking up pigmentation and the scalloped edge.
vec3 skate(vec3 col,vec2 p,float beat,float size,float pen,float immersion,float caustic){
    float x=p.x;
    float v=abs(p.y);
    float motion=beat+2.1*x-2.7*v;
    float u=v*(1.0+v*(0.132+0.132*sin(motion)));
    float edge=0.419-0.817*u+0.042*sin(u*5.7);
    float trail=-0.366+0.166*sin(u*3.18)-0.064*u;
    float wing=-weld(-max(x-edge,trail-x),1.0-u,0.016);
    float d=weld(wing,oval(vec2(x-0.39,u),vec2(0.167,0.133)),0.052);
    d=weld(d,oval(vec2(x-0.539,u),vec2(0.070,0.095)),0.017);
    d=weld(d,oval(vec2(x+0.33,u-0.061),vec2(0.11,0.052)),0.022);
    float t=max(-x-0.28,0.0);
    float tail=abs(p.y-0.10*t*sin(beat-t*2.5))-0.015+0.005*t;
    d=weld(d,max(max(tail,t-1.56),x+0.24),0.024);
    if(pen>0.0)return col*(1.0-0.79*soft(d,pen));
    float aa=2.1/(size*iResolution.y);
    if(d>aa)return col;
    vec2 st=vec2(x,u);
    float spine=exp(-squareF(u*7.2)-squareF((x-0.075)*2.2));
    float ridge=exp(-squareF((u-0.066)*39.0)-squareF((x-0.10)*3.7));
    float rim=exp(-squareF((x-edge+0.026)*22.0))*smoothstep(0.14,0.3,u);
    float flex=0.5+0.5*cos(motion+0.87*smoothstep(-0.14,0.14,p.y)*2.0-0.87);
    float light=0.19+1.06*flex+0.83*spine+0.37*ridge+0.6*rim;
    // Spots follow the leading edge in oblique rows
    vec2 cells=vec2(x+0.5*u,p.y<0.0?-u:u)*vec2(12.8,15.5);
    cells.x+=0.49*floor(cells.y);
    vec2 rnd=hash22(floor(cells)+floor(10.0*size));
    float dotD=length(fract(cells)-0.5-0.47*(rnd-0.5));
    float pigment=soft(dotD-0.105-0.118*rnd.y,aa*11.0)*smoothstep(0.012,0.057,-d)*(1.0-smoothstep(0.30,0.46,x));
    vec3 skin=mix(vec3(0.012,0.027,0.042),vec3(0.49,0.62,0.56),pigment);
    skin*=light*(0.90+0.23*valueNoise(st*127.0));
    skin+=vec3(0.037,0.073,0.088)*(ridge+rim+0.6*spine+0.73*squareF(flex)*smoothstep(0.0,0.12,-d));
    skin+=vec3(0.17,0.17,0.125)*exp(-squareF(d*95.0))*smoothstep(-0.39,-0.24,x);
    // Fine radial supports run out to the thin trailing membrane.
    float strut=cos(118.0*u/(1.15-x)+2.0*sin(u*18.0));
    skin*=1.0+0.115*strut*smoothstep(0.11,0.3,u)*exp(-squareF(9.0*(x-trail)));
    skin*=1.0-0.53*smoothstep(0.3,0.62,-x);
    vec2 eye=st-vec2(0.426,0.11);
    skin=mix(skin,vec3(0.003,0.008,0.011),soft(length(eye)-0.024,aa));
    skin+=0.66*exp(-squareF(length(eye+0.009)*122.0));
    skin*=1.0-0.94*soft(oval(st-vec2(0.35,0.092),vec2(0.04,0.014)),aa);
    skin*=0.90+0.58*caustic;
    skin=mix(skin,vec3(0.0,0.20,0.23),immersion);
    return mix(col,skin,soft(d,aa));
}
vec3 passRay(vec3 c,vec2 p,vec2 pos,float size,float a,float b,float depth,vec2 drift){
    vec2 q=spin(-a)*(p-pos);
    float gap=max(0.0,depth-0.19+0.05*sin(b));
    c=skate(c,(q-spin(-a)*vec2(0.22,-0.33)*gap)/size,b,size,0.012+0.041*gap,0.0,0.0);
    return skate(c,q/size,b,size,0.0,0.043-0.018*sin(b),focusLight(p,drift));
}
vec3 lagoon(vec2 p){
    vec2 wind=vec2(cos(phase),sin(phase));
    vec2 r=spin(0.42)*p*vec2(6.0,11.0);
    vec2 w=valueNoiseD(r+0.42*wind).yz+0.39*valueNoiseD(spin(0.81)*r*2.43+0.6*wind.yx).yz;
    vec2 s=survey(p);
    float depth=max(0.0,TIDE*sin(phase)-s.x);
    vec2 q=p+0.009*w*depth;
    float stain=fbm(q*2.3,6);
    float ripple=42.0*q.x-13.0*q.y+12.0*stain+6.0*sin(2.3*q.y);
    float relief=cos(ripple)+0.44*cos(2.0*ripple+0.74);
    float grit=valueNoise(q*112.0);
    float shoal=smoothstep(-0.16,0.27,fbm(q*1.4+4.0,4));
    vec3 sand=vec3(1.46,1.04,0.59)*(0.83+0.22*relief*shoal+0.33*stain+0.19*grit+0.22*s.y);
    sand*=1.0-0.76*smoothstep(0.11,0.44,stain+0.22*fbm(q*24.0,3)+0.09*grit);
    sand*=1.0+0.81*focusLight(q,wind)*smoothstep(0.01,0.55,depth);
    // Alternating saturated and dry layers follow the high-water contour.
    float wrack=s.x+0.042*stain+0.009*(grit-0.5);
    sand*=0.71+0.29*smoothstep(0.031,0.105,wrack);
    sand*=1.0-0.29*exp(-squareF(110.0*(wrack-0.064)));
    sand*=1.0+0.41*smoothstep(0.11,0.63,depth);
    vec3 c=mix(vec3(0.001,0.026,0.052),sand,exp(-depth*vec3(4.5,1.84,1.42)));
    c=passRay(c,p+w*0.004,vec2(-0.53,-0.28)+vec2(0.103,0.060)*wind,1.13,0.54,phase,depth,wind);
    c=passRay(c,p+w*0.005,vec2(1.54,0.79)+vec2(0.115,0.047)*wind.yx,0.73,0.12,phase+1.8,depth,wind);
    float lip=s.x-TIDE*sin(phase)+0.005*w.x;
    c+=vec3(0.58,0.61,0.48)*exp(-squareF(lip*136.0))*(0.15+grit);
    float sun=exp(-6.0*dot(w-vec2(0.91,1.01),w-vec2(0.91,1.01)));
    c+=smoothstep(0.0,0.07,depth)*(vec3(0.003,0.009,0.016)*(1.0+w.y*0.45)+0.53*sun*(0.07+1.6*smoothstep(-0.9,2.8,p.x+p.y)));
    return c;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=TA*fract(iTime/PERIOD);
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 total=vec3(0.0);
    float framing=2.0*max(1.0,1.777778*iResolution.y/iResolution.x);
    for(int j=0;j<AA;j++)for(int i=0;i<AA;i++){
        vec2 offset=(vec2(i,j)+0.5)/float(AA)-0.5;
        vec3 c=lagoon((uv+2.0*offset/iResolution.y)*framing);
        c=max(c,vec3(0.0))*max(0.32,1.0-0.121*dot(uv,uv));
        total+=c/(1.0+0.46*c);
    }
    fragColor=vec4(linearToSrgb(total/float(AA*AA))+ditherTPDF(fragCoord,0),1);
}
