// ARGUS   /   a breath through the train
// @render time=0.36
#define AA 5
const float SWAY=.014;
const float POWER=1.65;


float bell(float x){return exp(-x*x);}
float inside(float r,float w){return 1.0-smoothstep(1.0-w,1.0+w,r);}

// Other plumes well behind the focal plane. Integrate the fine strands
// into broad blurred groups with an occasional defocused reflection.
vec3 train(vec2 p,float t){
    p.y+=.019*sin(t-.8+p.x);
    float v=p.y+.42*p.x-.26*p.x*p.x;
    float f=.51+.72*fbm(vec2(p.x*1.6,6.0*v),4);
    float h=.47+.62*fbm(vec2(p.x*1.3,10.0*v),3);
    vec3 bg=mix(vec3(.001,.003,.006),vec3(.033,.155,.125),f*f*h*2.0);
    bg+=vec3(.16,.08,.019)*pow(max(h,0.0),4.0)*smoothstep(.0,1.5,-p.x);
    for(int i=0;i<19;i++){
        vec2 a=hash22(vec2(i,22));
        float d=length(p-(a-.5)*vec2(3.9,2.4));
        bg+=mix(vec3(.31,.18,.05),vec3(.034,.19,.16),a.y)*inside(d/(.052+.12*a.x),.48)*(.17+.27*h);
    }
    // Out-of-focus crossing streamers of the next tier.
    {
        float line=(p.y+.42*p.x+.35*p.x*p.x+.03*sin(t+p.x))*5.0;
        float id=floor(line);
        vec2 ab=hash22(vec2(id,46));
        float dist=fract(line)-.5+.13*sin(4.0*p.x+ab.x*6.0);
        bg+=mix(vec3(.05,.25,.177),vec3(.25,.135,.032),ab.y)*ab.x*.55*bell(dist/.26)*h;
    }
    return bg*(.16+.51*smoothstep(.68,1.28,length(p-vec2(.32,.04))));
}

// Growth rings share disturbances along individual barbs.
vec3 ocellus(vec2 q,float jitter,float shift){
    q.x+=jitter;
    q.y*=1.0+.18*q.x;
    float r=length(vec2((q.x+.025)*.82,q.y))+.32*jitter;
    vec3 albedo=mix(vec3(.019,.063,.037),vec3(.15,.25,.041),inside(r/.75,.13));
    albedo=mix(albedo,vec3(.014,.185,.109),inside(r/.686,.042));
    albedo=mix(albedo,vec3(.026,.041,.021),inside(r/.63,.045));
    albedo=mix(albedo,mix(vec3(.38,.129,.027),vec3(.54,.355,.066),shift),inside(r/.59,.045));
    albedo=mix(albedo,vec3(.187,.062,.019),inside(r/.504,.095));
    albedo=mix(albedo,vec3(.006,.053,.072),inside(r/.463,.043));
    vec2 eye=vec2((q.x+.069)*.96,q.y);
    float iris=length(eye);
    albedo=mix(albedo,mix(vec3(.003,.26,.49),vec3(.002,.54,.36),shift),inside(iris/.415,.046));
    albedo=mix(albedo,vec3(.002,.034,.29),inside(iris/.336,.082));
    eye.x+=.042-.127*bell(eye.y/.069)*smoothstep(.038,.21,-eye.x);
    float pupil=length(eye*vec2(1.06,1.0));
    return mix(albedo,vec3(.0028,.0023,.016),inside(pupil/.267,.037));
}

vec3 plume(vec2 p,float t,vec3 bg){
    vec2 q=mat2(.925,-.38,.38,.925)*(p-vec2(.297,.056));
    q.y+=.045*q.x*q.x+SWAY*sin(t+1.6*q.x)+.008*sin(2.0*t+3.0*q.x);
    q.x+=.028*sin(4.7*q.y+.65*q.x)+.012*sin(9.0*q.y+3.0*q.x);
    float y=abs(q.y);
    float cap=.012+.31*smoothstep(-.52,.45,q.x);
    float root=q.x-.99*y*y-.63*(length(vec2(y,cap))-cap);
    float r=length(vec2((q.x+.025)*.82,q.y*(1.0+.18*q.x)));
    float loose=smoothstep(.64,.99,r);
    float wind=.013*sin(7.0*q.x+5.0*y+t)*y;
    float bend=valueNoise(vec2(root*6.0,q.y*4.0));
    float u=root+wind+.026*loose*sin(12.0*q.y+5.0*root)+(.022+.055*loose)*(bend-.5);
    // Barbs spread out below the eye, remaining in growth order.
    float k=max(-u-.62,0.0);
    float f=56.0*(u+.94*k*k/(k+.32));
    float id=floor(f);
    float s=fract(f)-.5;
    vec2 seed=hash22(vec2(id,2));
    float w=mix(.52,.043+.096*seed.x,loose);
    float fray=valueNoise(vec2(id*6.0,9.0*q.y));
    w*=1.0-.38*smoothstep(.63,.97,fray)*smoothstep(.3,.85,r);
    float tip=.77+.49*seed.y+.17*max(-u,0.0);
    float mask=(1.0-smoothstep(w-.035,w+.035,abs(s)))*inside(y/tip,.025)*inside((u+.02)/(.96+.18*seed.x),.012);
    float ridge=clamp(s/(w+.001),-1.0,1.0);
    // Sparse fans of free barbules along detached vanes.
    float fringe=loose*bell(s/.33)*(.5+.5*cos(363.0*q.y-7.0*abs(s)+seed.x*13.0));
    mask=max(mask,fringe*.52*inside(y/tip,.05)*inside(u/.92,.03));
    float grain=.65*valueNoise(vec2(id*3.0,q.y*19.0))+.35*valueNoise(vec2(id*2.0,q.y*59.0));
    float fold=valueNoise(vec2(root*4.6,q.y*3.2));
    float twist=.41*(seed.x-.5)+.33*(grain-.5)+.56*(fold-.5);
    vec2 across=normalize(vec2(1.0,-2.0*q.y-.63*q.y/length(vec2(q.y,cap))));
    vec3 n=normalize(vec3(vec2(.54*q.x,.72*q.y)+across*(twist+.29*ridge)+vec2(.14*sin(t),.11*cos(t+q.x)),1));
    vec3 l=normalize(vec3(1.06*cos(t),.6+.18*sin(t),.65+.32*sin(t)));
    vec3 halfV=normalize(l+vec3(0,0,1));
    vec4 a,b; float c;
    shProjectLambertL2(n,a,b,c);
    float key=max(shEvalL2(l,a,b,c),0.0);
    float fill=max(shEvalL2(normalize(vec3(-.6,-.73,.39)),a,b,c),0.0);
    float shine=max(dot(n,halfV),0.0);
    float shift=smoothstep(.45,1.0,shine);
    float jitter=.035*(seed.y-.5)+.014*(grain-.5)+.019*(fold-.5);
    vec3 dye=ocellus(q,jitter,shift);
    vec3 bronze=mix(vec3(.041,.235,.104),vec3(.53,.28,.049),seed.x*seed.x);
    dye=mix(dye,bronze*(.3+1.23*fray),loose);
    // Paired ranks of hooked barbules and their raised central rib.
    float teeth=.5+.5*cos(6.2831853*(q.y*(87.0+19.0*seed.y)-.53*abs(ridge)+seed.x+grain));
    float rib=bell(ridge*7.0);
    float relief=(.38+1.06*grain)*(.58+.76*seed.y)*(.53+.84*teeth);
    relief*=1.0-.45*smoothstep(.69,1.0,abs(ridge));
    vec3 light=vec3(1.0,.91,.75)*POWER*key+vec3(.22,.35,.54)*fill+.085;
    vec3 col=dye*light*(.55+1.1*shift+2.7*pow(shine,24.0))*relief;
    float spark=pow(shine,52.0)*pow(teeth,3.0)*grain*smoothstep(.12,.65,grain);
    spark*=.065+.935*smoothstep(.018,.18,max(dye.r,max(dye.g,dye.b)));
    col+=spark*(.04+1.15*rib+3.2*dye)*relief;
    col=mix(col,col*vec3(.77,.68,.39)+vec3(.006,.004,.002),.8*rib);
    col+=bronze*loose*bell((ridge-.12)*5.0)*(.18+grain)*(.45+shift);
    col=mix(bg,col,mask);
    float radius=max(0.0,-q.x-.29)*.022;
    float z=q.y/(radius+.0001);
    col*=1.0-.74*bell((q.y+.77*radius)/(1.32*radius+.002))*smoothstep(.0,.004,radius);
    if(abs(z)<1.0 && radius>0.0){
        float crown=sqrt(1.0-z*z);
        float fiber=valueNoise(vec2(q.x*4.0,z*8.0))+.28*valueNoise(vec2(q.x*41.0,z*14.0));
        float gloss=bell((z-.39-.17*cos(t))/.17);
        col=vec3(.56,.32,.097)*(.24+.45*fiber)*(.26+.75*crown+.34*z)+gloss*vec3(.41,.31,.19);
    }
    return col;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t=6.2831853*fract(iTime/3.0);
    vec3 bg=train(p,t);
    vec3 col=vec3(0);
    for(int i=0;i<AA;i++)for(int j=0;j<AA;j++){
        // Widen a rotated pixel footprint as the train falls out of focus.
        vec2 grid=(2.0*(vec2(i,j)+.5)/float(AA)-1.0);
        float blur=smoothstep(.58,1.68,length((p-vec2(.25,.06))*vec2(.94,1.18)));
        vec2 offset=mat2(.894,.447,-.447,.894)*grid*(1.0+3.8*blur)/iResolution.y;
        col+=tonemapAgXPunchy(plume(p+offset,t,bg)/(1.0+.33*dot(p,p)));
    }
    fragColor=vec4(linearToSrgb(col/float(AA*AA))+ditherTPDF(fragCoord,0),1);
}
