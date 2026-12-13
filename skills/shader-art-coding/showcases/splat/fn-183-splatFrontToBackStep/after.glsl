// The last breath | a match in a draught
// @render time=0.65
const float CYCLE = 6.283185307;
const float SOOT = 0.016; // peak opacity per smoke sample
const int SHEETS = 100;   // front to rear
float bell(float x){return exp(-x*x);}
float disc(vec2 p,float r,float blur){
    return 1.-smoothstep(r-blur,r+blur,length(p));
}

// Distant window and votive lights, thrown out of focus.
vec3 room(vec2 p,float t){
    vec3 c=vec3(.0017,.003,.005);
    float wash=bell(length((p-vec2(.96,.77))*vec2(.91,.69)));
    c+=vec3(.013,.052,.079)*wash*(.65+.34*sin(p.x*7.+p.y*1.3)+.3*fbm(p*2.,3));
    for(int i=0;i<22;i++){
        vec3 r=hash32(vec2(float(i),73));
        float side=i<11 ? -1.:1.;
        vec2 q=p-vec2(side*(.8+.98*r.x),-.52+.83*r.y+.34*r.x);
        float rad=.07+.21*r.z;
        vec3 hue=mix(vec3(.06,.17,.22),vec3(.97,.39,.095),step(.44,r.y));
        float flick=.87+.13*cos(t*2.+31.*r.z);
        c+=hue*flick*(.018+.19*pow(r.x,4.))*(disc(q,rad,.034)+.29*bell(length(q)/(.19+rad)));
    }
    return c*(1.-.44*smoothstep(1.,2.1,length(p)));
}

// Use screen-space relief for the bubbles of ash and the checks in the timber.
vec3 relief(float h,float pixel){
    return normalize(vec3(-dFdx(h),-dFdy(h),pixel));
}
vec3 matchstick(vec2 p,float t,float px,vec3 bg){
    vec2 q=mat2(.914,-.406,.406,.914)*p;
    float x=q.x;
    q.y-=.072*bell((x+.32)*3.);
    float y=q.y;
    float grain=fbm(q*vec2(7.,145.),4);
    float scar=fbm(q*vec2(12.,30.),4);
    float coal=smoothstep(-.92,-.73,x+.09*scar+.06*grain);
    float width=.105-.018*coal+.005*grain+.008*coal*scar;
    float sy=y/width;
    float edge=width-abs(y);
    float seam=.34+.035*grain;
    float face=smoothstep(seam-.05,seam+.06,sy);
    float cut=voronoiBorder(q*vec2(4.,23.)+.13*scar,1.).x;
    float crack=1.-smoothstep(.012,.085,cut);
    float woodHeight=.105*(.84-.41*abs(y/.105-.34)-.53*max(y/.105-.34,0.))
                    +.0006*grain+.0016*scar-.002*crack*coal;
    vec3 wn=relief(woodHeight,px);
    float wl=max(dot(wn,normalize(vec3(-.38,.88,.24))),0.);
    vec3 wood=mix(vec3(.52,.255,.091),vec3(.009,.009,.012),coal);
    wood*=max(.08,1.+grain*.95+scar*.4-crack*coal*.83);
    wood*=vec3(.26,.22,.18)+vec3(.67,.86,1.2)*(wl+.3*face);
    wood+=vec3(.036,.057,.08)*coal*wl*wl*(1.-crack)*max(.1,.71+scar+.64*grain);
    wood+=vec3(.085,.011,.001)*bell((x+.24)*5.)*(.8+.4*grain);
    // Slivers of heat still visible between split fibres near the bead.
    float check=bell((x+.32)*9.)*smoothstep(.1,.42,grain+.29*scar);
    wood+=vec3(.94,.073,.005)*check*(.7+.27*cos(t*2.+8.*x));
    wood*=.22+.78*smoothstep(.22,.43,-x+.05*y);
    vec3 c=mix(bg,wood,(1.-smoothstep(-.7*px,.7*px,-edge))*step(x,0.));

    // Pear-shaped bead with a broken silicate crust.
    vec2 b=vec2(x,y);
    float lumps=fbm(12.*b,4);
    float grit=fbm(89.*b,3);
    vec2 shell=vec2((x+.012)/.291,y/(.186+.086*clamp(x,-.3,.3)));
    float radius=length(shell)+.088*lumps+.032*scar+.021*grit;
    float z=sqrt(max(0.,1.-radius*radius));
    vec2 st=b*vec2(10.,14.)+vec2(.37*scar,.48*lumps)+.133*grit+.47*b*sin(20.*y);
    vec3 cell=voronoiBorder(st,1.);
    float minor=voronoiBorder(st*2.6+scar*.28,.98).x;
    float split=min(cell.x+.066*grit,minor*.81+.063+.115*lumps);
    float plate=smoothstep(.018,.13,split);
    float h=.19*z+.008*plate+.011*lumps+.002*grit;
    vec3 n=relief(h,px);
    vec3 key=normalize(vec3(-.14,.88,-.12));
    float light=max(dot(n,key),0.);
    float rim=pow(1.-z,2.);
    float ash=smoothstep(-.26,.45,lumps+.4*grit+.76*x);
    vec3 head=mix(vec3(.014,.012,.011),vec3(.32,.29,.255),ash);
    head*=vec3(.21,.23,.27)+vec3(.74,1.,1.32)*light;
    head*=max(.05,.84+.66*grit)*(.24+.76*plate);
    head+=vec3(.23,.39,.52)*(light*rim+.5*pow(max(dot(n,normalize(key+vec3(0,0,1))),0.),14.));
    float pulse=.5+.27*sin(t)+.23*sin(3.*t+.6);
    float fire=bell((x+.08)*5.)*(.69+.51*pulse+.17*sin(t*2.+19.*x+14.*y));
    float temp=fire*(.41-.69*lumps+.22*grit+.78*bell(max(0.,split)*14.)+.16*(1.-plate));
    head+=vec3(3.7*temp*temp,.34*pow(max(temp,0.),4.),.021*pow(max(temp,0.),6.));
    float aa=px*4.;
    c=mix(c,head,1.-smoothstep(1.-aa,1.+aa,radius));
    float dist=length(b+vec2(.09,0.));
    return c+vec3(1.,.084,.005)*(.078*bell(dist*3.74)+.015*bell(dist*1.72))*(.6+.56*pulse);
}

// Sample a rising folded curtain at fixed camera depths. Only rows within
// three vertical sigmas can contribute. The shear follows the local tangent.
vec3 plume(vec2 p,float t,vec3 bg){
    if(p.y<-.11)return bg;
    float y=max(p.y,0.);
    // Blend two upward-moving fields at zero weight on each reset.
    float phase=t/CYCLE;
    float other=fract(phase+.5);
    float blend=.5+.5*cos(t);
    vec2 flow=p*vec2(3.4,2.6)-vec2(.74,2.6)*phase;
    vec2 flow2=p*vec2(3.4,2.6)-vec2(.74,2.6)*other+5.;
    vec2 warp=vec2(fbm(flow,4),fbm(flow+8.3,4));
    warp=mix(warp,vec2(fbm(flow2,4),fbm(flow2+8.3,4)),blend);
    vec2 fine=mix(vec2(fbm(flow*3.+warp,4),fbm(flow*4.-warp,3)),
                  vec2(fbm(flow2*3.+warp,4),fbm(flow2*4.-warp,3)),blend);
    p+=y*(.123*warp+.036*fine);
    vec3 c=vec3(0);
    float T=1.;
    const float dy=.018;
    for(int j=0;j<SHEETS;j++){
        float z=(float(j)+.5)/float(SHEETS);
        float s=z*6.2831853;
        float seed=.096*sin(s)+.016*sin(3.*s)-.045*cos(2.*s);
        float row=floor(p.y/dy-z+.5);
        for(int i=-3;i<=3;i++){
            float h=(row+float(i)+z)*dy;
            if(h<-.05)continue;
            float a=4.7*h-t;
            float b=7.5*h-2.*t+2.4*s;
            float u=.43+.26*sin(a+.84*cos(s))+.184*sin(s+a)+.083*cos(b);
            float dx=u+h*(1.222*cos(a+.84*cos(s))+.865*cos(s+a)-.6225*sin(b));
            vec2 q=p-vec2(seed+h*u,h);
            q.x-=dx*q.y;
            float w=.009+.012*abs(h);
            float g=splatEval2D(q,vec3(1./(w*w),0.,1./(dy*dy)));
            float density=(.63+.29*cos(3.*s+a)+.08*sin(13.*s))*smoothstep(-.05,.025,h);
            float alpha=SOOT*g*density/(1.+.46*h);
            vec3 light=mix(vec3(.1,.22,.34),vec3(.8,1.45,1.93),z)
                      +vec3(2.6,.34,.024)*bell(6.*h);
            splatFrontToBackStep(c,T,light,alpha);
        }
    }
    return c+T*bg;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float t=CYCLE*(mod(iTime,3.)/3.);
    vec2 p=uv+vec2(.24,.313);
    vec3 bg=room(uv,t);
    vec3 c=vec3(0);
    float px=2./iResolution.y;
    // Rotated grid subpixel coverage for the hot fissures.
    for(int i=0;i<4;i++){
        vec2 offset=vec2(.125,.375);
        if(i==1||i==3)offset=vec2(-.375,.125);
        if(i>=2)offset=-offset;
        c+=.25*matchstick(p+px*offset,t,px,bg);
    }
    c=plume(p-vec2(-.116,.16),t,c);
    fragColor=vec4(linearToSrgb(tonemapAgX(max(c,vec3(0))))+ditherTPDF(fragCoord,0),1.);
}
