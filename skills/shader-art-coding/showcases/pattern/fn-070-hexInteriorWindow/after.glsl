// Under the canopy | a pit viper in shifting daylight
// @render time=0.65
#define DEBUG_MODE 0 // 2 normals, 5 interior window
const int SAMPLES=12;
const float MARGIN=0.165;
const float KEEL=0.063;
const float EYE=0.229;
float sqrV(float x){return x*x;}
float bellV(float x){return exp(-x*x);}
float spotV(vec2 x){return exp(-dot(x,x));}

// Continuous chart over the cheek. Compress the rows up against the orbit.
vec2 chart(vec2 u){
    float r=length(u);
    vec2 p=u*(1.0+0.49*exp(-3.8*r));
    p=mat2(0.57,0.82,-0.82,0.57)*p*vec2(9.4,6.5);
    p.x+=0.38*sin(p.y*0.96+0.36*p.x);
    p.y+=0.28*sin(p.x*0.91);
    return p+0.26*vec2(gradientNoise(p*1.2),gradientNoise(p*1.13+13.3));
}
// Six shoulders meet at rounded corners. Individual flutes and keels
// die out before they could disturb the common root profile.
float skin(vec2 p){
    vec4 cell=hexGrid(p);
    vec2 q=cell.xy;
    vec2 a=abs(q);
    float base=smoothstep(0.0,0.095,0.5-a.x)
              *smoothstep(0.0,0.115,0.5-abs(dot(q,vec2(0.5,0.8660254))))
              *smoothstep(0.0,0.115,0.5-abs(dot(q,vec2(-0.5,0.8660254))));
    float seed=hash12(cell.zw);
    float w=hexInteriorWindow(q,MARGIN);
    float x=q.x+0.11*(seed-0.5)+0.11*q.y*q.y;
    float ridge=bellV(x/(0.085+0.06*seed));
    float flute=valueNoise(vec2(x*(35.0-13.0*q.y),q.y*6.0)+cell.zw*7.0);
    return 0.032*base+w*(0.071-0.18*dot(q,q)+0.065*q.y+
        KEEL*ridge*(0.4+seed)+0.005*flute+0.006*valueNoise(p*28.0));
}
float orbit(vec2 u){
    return length(u*vec2(0.97,1.06))+0.006*gradientNoise(u*14.0);
}
float heightV(vec2 u){
    float d=orbit(u)-EYE;
    return 0.093*skin(chart(u))*smoothstep(0.009,0.042,d)
        +0.022*bellV((d-0.046)/0.053)+0.004*bellV((d-0.009)/0.007)
        -0.29*u.y*u.y-0.075*u.x*u.x;
}
vec3 cheek(vec2 u,vec3 l,float t,float px){
    vec2 p=chart(u);
    vec4 h=hexGrid(p);
    float w=hexInteriorWindow(h.xy,MARGIN);
    float d=orbit(u)-EYE;
    vec2 e=vec2(max(0.00095,px*0.43),0);
    vec3 n=normalize(vec3(heightV(u-e)-heightV(u+e),
                          heightV(u-e.yx)-heightV(u+e.yx),2.0*e.x));
#if DEBUG_MODE == 5
    return vec3(w);
#elif DEBUG_MODE == 2
    return 0.5+0.5*n;
#endif
    float seed=hash12(h.zw);
    float m=fbm(p*2.7,4);
    float pigment=0.43+0.48*fbm(p*0.43,3)+0.36*(seed-0.5)+0.33*m;
    float band=u.y+0.26*u.x+0.044*fbm(u*8.0,3);
    float stripe=smoothstep(0.065,0.128,abs(band)+0.086*(seed-0.5))*smoothstep(0.1,0.4,u.x);
    vec3 jade=mix(vec3(0.005,0.044,0.037),vec3(0.14,0.52,0.18),smoothstep(0.18,0.65,pigment));
    jade=mix(jade,vec3(0.74,0.69,0.16),smoothstep(0.55,0.86,pigment+0.28*h.y));
    jade=mix(jade,vec3(0.008,0.024,0.019),smoothstep(0.04,0.28,u.x)*(1.0-stripe));
    float edge=hexEdgeDistance(h.xy);
    float ao=0.12+0.88*smoothstep(0.0,0.082,edge);
    // Tiny melanin clusters follow the same material coordinates through motion.
    float pores=smoothstep(0.64,0.89,valueNoise(45.0*p)+0.32*m);
    jade*=1.0-0.63*pores*w;
    jade*=ao*(0.7+0.52*valueNoise(32.0*p)+0.42*m);
    jade=mix(vec3(0.025,0.017,0.006),jade,smoothstep(0.009,0.036,d));
    vec3 v=vec3(0,0,1);
    vec3 r=reflect(-v,n);
    float nl=max(dot(n,l),0.0);
    float beam=0.2+0.8*bellV((u.y-0.44*u.x+0.06*sin(t)-0.06)/0.315);
    // Shallow relief shadows. Increasing sample radius broadens the penumbra.
    float z0=heightV(u);
    float visibility=1.0;
    for(int k=1;k<=5;k++){
        float stepV=0.004*float(k*k);
        float delta=heightV(u+l.xy*stepV)-z0;
        visibility=min(visibility,smoothstep(-0.45,0.36,l.z-delta/stepV));
    }
    beam*=0.22+0.78*visibility;
    float shine=(1.0-0.71*pores*w)*pow(max(0.0,dot(n,normalize(v+l))),55.0);
    vec3 col=jade*(vec3(0.11,0.19,0.24)+vec3(1.75,1.52,0.97)*nl*beam);
    col+=ao*beam*vec3(1.1,1,0.71)*shine*0.59;
    col+=ao*vec3(0.104,0.24,0.36)*spotV((r.xy-vec2(0.54,0.65))*vec2(2.5,6.0));
    float meniscus=bellV((d-0.005)/0.003)*max(0.0,-u.y/EYE);
    return col*smoothstep(-0.005,0.024,d)+vec3(0.12,0.17,0.15)*meniscus;
}
vec3 glassEye(vec2 u,float t){
    vec2 z=u/EYE;
    vec2 gaze=vec2(0.069*sin(t),0.019*cos(t));
    vec2 q=z-gaze;
    q.x-=0.13*q.y;
    float r=length(z);
    float aperture=0.188+0.061*cos(t-0.55);
    float slit=abs(q.x)-aperture*(1.0-sqrV(q.y/0.778));
    float f=slit+0.48*q.y*q.y;
    vec2 fiber=vec2(f*6.0+3.1*q.x,q.y*55.0/(1.0+0.86*f)+17.0*smoothstep(-0.12,0.12,q.x));
    fiber.y+=0.97*fbm(fiber*0.43,3);
    float streak=fbm(fiber,4);
    float fleck=fbm(q*19.0,4);
    float lace=abs(fbm(fiber*vec2(1.3,0.45),3));
    float gold=0.48+0.62*streak+0.65*fleck+0.23*sin(23.0*f+3.0*streak);
    vec3 iris=mix(vec3(0.067,0.017,0.003),vec3(1.06,0.48,0.045),smoothstep(0.02,0.78,gold));
    iris+=vec3(0.37,0.27,0.11)*bellV(lace*14.0);
    iris*=0.22+0.78*smoothstep(0.018,0.12,slit+0.032*fleck);
    iris+=vec3(1.05,0.52,0.09)*bellV((slit-0.025+0.019*streak)/0.012);
    iris*=smoothstep(0.0,0.014,slit);
    // Light enters above left. The brow shades the upper iris, with a
    // concentration of transmitted light at the opposite limbus.
    float rim=orbit(u)/EYE;
    float shade=1.0-smoothstep(0.04,0.87,z.y-0.28*z.x+0.12*sin(t)+0.13*r*r);
    iris*=1.0-smoothstep(0.66,0.974,rim+0.046*fleck);
    iris*=0.062+shade*(0.63+0.84*spotV((z-vec2(0.34,-0.51))*3.0));
    iris*=mix(vec3(0.83,0.33,0.12),vec3(1.0,0.97,0.74),shade);
    iris*=0.49+0.51*smoothstep(0.03,0.27,slit+0.1*fleck);
    vec3 n=normalize(vec3(0.74*z,sqrt(max(0.001,1.0-0.54*r*r))));
    vec3 refl=reflect(vec3(0,0,-1),n);
    vec2 sky=refl.xy+vec2(0.06*sin(t),0.025*cos(t));
    float leaves=fbm(sky*6.0,5);
    float gap=smoothstep(-0.05,0.19,leaves+0.18*sky.y);
    float glint=spotV((sky-vec2(-0.47,0.53))*vec2(3.3,6.4));
    vec3 light=vec3(0.49,0.74,1.0)*(0.002+gap*(0.088+0.81*glint)*smoothstep(-0.1,0.48,sky.y));
    light+=vec3(6.0,5.3,3.8)*spotV((sky-vec2(-0.48,0.49))*vec2(15,26));
    light+=vec3(1.5,1.85,2.0)*spotV((sky-vec2(-0.33,0.54))*vec2(46,38));
    light+=vec3(0.057,0.095,0.16)*spotV((sky-vec2(0.2,0.61))*vec2(1.5,4.2));
    light+=vec3(0.06,0.13,0.15)*bellV((r-0.91)/0.035)*max(0.0,-z.y);
    return iris+(0.0008+light)*(1.0-smoothstep(0.87,1.01,orbit(u)/EYE));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float t=6.2831853*mod(iTime,3.0)/3.0;
    vec3 l=normalize(vec3(-0.67+0.12*sin(t),0.78,0.72));
    vec3 col=vec3(0);
    // Vogel disk over a tilted focus plane through the eye.
    vec2 center=(fragCoord-0.5*iResolution.xy)/iResolution.y+vec2(0.218,-0.032);
    float blur=0.0045*smoothstep(0.35,1.24,length(center*vec2(1.0,1.51)));
    for(int j=0;j<SAMPLES;j++){
        float angle=float(j)*2.399963;
        vec2 offset=sqrt((float(j)+0.5)/float(SAMPLES))*vec2(cos(angle),sin(angle))*(0.66+blur*iResolution.y);
        vec2 uv=(fragCoord+offset-0.5*iResolution.xy)/iResolution.y;
        vec2 u=uv+vec2(0.218,-0.032);
        u.y+=0.011*sin(t-2.5*u.x);
        u.x+=0.005*cos(t+u.y*4.0);
        vec3 c;
        if(orbit(u)<EYE)c=glassEye(u,t);
        else c=cheek(u,l,t,1.0/iResolution.y);
        col+=tonemapAgX(1.36*c*exp(-1.45*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(col/float(SAMPLES))+ditherTPDF(fragCoord,0),1.0);
}
