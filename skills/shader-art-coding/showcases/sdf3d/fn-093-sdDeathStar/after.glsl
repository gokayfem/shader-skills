// IN TRANSIT  |  a pulse seen through a narrow sheet of light
// @render time=1.65
const float SHOULDER=.205;
const float AXIAL=.54;
const float DIMPLE=.80;
const float PULSE=.19;
mat2 turn(float a){float c=cos(a),s=sin(a);return mat2(c,s,-s,c);}

// Fold across the median plane before carving. The circular crease is the
// backbone of a rounded lip: a boolean bound here would inflate its corners.
float membrane(vec3 p,float flex){
    p.z+=.12*(p.x*p.x-p.y*p.y)*flex+.042*sin(5.*p.x+flex)*p.y;
    p.xy*=vec2(.97,1.035)+.023*sin(6.*p.yx+vec2(2.,.3));
    return .45*(sdDeathStar(vec3(abs(p.z)/AXIAL,p.xy),.65,.73,DIMPLE)-SHOULDER);
}
vec3 normalAt(vec3 p,float f){
    vec2 e=vec2(.001,0);
    return normalize(vec3(membrane(p+e.xyy,f)-membrane(p-e.xyy,f),
                          membrane(p+e.yxy,f)-membrane(p-e.yxy,f),
                          membrane(p+e.yyx,f)-membrane(p-e.yyx,f)));
}
// Bound to material coordinates. Larger puckers modulate the fine grain.
float relief(vec3 p){
    return valueNoise(8.*p)+.46*valueNoise(21.*p)+.215*valueNoise(53.*p)+.1*valueNoise(117.*p);
}
vec3 corpuscle(vec3 bg,vec2 uv,vec2 center,float size,float roll,float tilt,float phase,float fog){
    vec2 xy=turn(-roll)*(uv-center)/size;
    if(length(xy)>1.)return bg;
    vec3 o=vec3(xy,1.);
    vec3 v=vec3(0,0,-1);
    mat2 m=turn(tilt);
    o.yz=m*o.yz;
    v.yz=m*v.yz;
    float t=0.,f=sin(phase);
    for(int i=0;i<128;i++){
        float h=membrane(o+t*v,f);
        if(h<.00028)break;
        t+=h;
        if(t>2.)return bg;
    }
    vec3 p=o+t*v;
    if(membrane(p,f)>.001)return bg;
    vec3 n=normalAt(p,f);
    vec2 b=vec2(.004,0.);
    float g=relief(p);
    vec3 slope=vec3(relief(p+b.xyy),relief(p+b.yxy),relief(p+b.yyx))-g;
    n=normalize(n-.95*slope);
    n.yz=transpose(m)*n.yz;
    n.xy=turn(roll)*n.xy;
    vec3 key=normalize(vec3(-.64,.76,-.52));
    vec3 light=key;
    light.xy=turn(-roll)*light.xy;
    light.yz=m*light.yz;
    // Integrate absorption along the chord to the key, including self-shadow.
    float depth=0.;
    for(int j=0;j<26;j++){
        float r=(float(j)+.5)*.06;
        depth+=.06*(1.-smoothstep(-.016,.016,membrane(p+r*light,f)));
    }
    float thickness=depth*(.76+.3*g);
    float ndl=dot(key,n);
    float fres=pow(1.-clamp(n.z,0.,1.),4.);
    float luminance=exp(-.48*uv.x+.54*uv.y);
    vec3 blood=vec3(.12,.002,.007)*(.42+.68*max(0.,n.y))*(.45+.67*g);
    blood+=vec3(1.04,.022,.009)*exp(-thickness*vec3(4.6,9.,12.))*(.85+.2*g);
    blood+=vec3(1.,.115,.015)*max(0.,ndl)*exp(-13.*depth);
    blood*=luminance;
    vec3 refl=reflect(vec3(0,0,-1),n);
    float spot=max(0.,dot(refl,key));
    vec3 sheen=vec3(1.,.68,.38)*(4.*pow(spot,95.)+.62*pow(spot,13.));
    float strip=dot(refl,normalize(vec3(.77,-.46,-.43)));
    sheen+=vec3(.32,.42,.61)*(.44*pow(max(strip,0.),24.)+.04*max(0.,refl.x));
    sheen+=vec3(.7,.12,.025)*fres*(.45+.4*n.y);
    vec3 c=blood+sheen*(.45+fres*3.);
    return mix(c,vec3(.38,.028,.009)*luminance,fog);
}
// Defocused cells in receding planes. Projected lip and central pallor.
vec3 distant(vec3 bg,vec2 uv,vec2 center,float scale,float roll,float foreshorten,float blur){
    vec2 q=turn(-roll)*(uv-center)/scale;
    q.y/=foreshorten;
    q.y+=.08*sin(q.x*3.+roll);
    float r=length(q);
    float orient=dot(turn(roll)*q,vec2(-.67,.74));
    float w=blur/scale;
    float key=exp(-.74*uv.x+.87*uv.y);
    float edge=exp(-pow(abs(r-.91)/(.13+w),2.));
    vec3 col=vec3(.043,.001,.006)+vec3(.17,.006,.002)*exp(-7.*r*r);
    float scatter=smoothstep(-.85,.94,orient);
    col+=vec3(.39,.016,.002)*scatter*(.3+.7*smoothstep(.18,.7,r));
    col+=vec3(1.,.12,.025)*edge*scatter*scatter;
    col+=vec3(.33,.064,.018)*foreshorten*exp(-12.*dot(q+turn(-roll)*vec2(-.21,.24),q+turn(-roll)*vec2(-.21,.24)));
    col+=vec3(.10,.13,.18)*edge*pow(max(0.,-orient),3.)*.33;
    col=col*key+vec3(.35,.038,.006)*blur*key;
    return mix(bg,col,1.-smoothstep(1.-w,1.+w,r));
}
vec3 motes(vec2 uv,float a,float layer){
    vec2 s=uv*layer+vec2(.85*sin(a),.42*cos(a))+.32*sin(uv.yx*3.+a);
    vec3 h=hash32(floor(s));
    float r=length(fract(s)-.24-.52*h.xy);
    float rad=.018+.16*h.z*h.z;
    return vec3(1.,.57,.24)*(1.-smoothstep(.3*rad,rad,r))*(.018+.28*h.x*h.x)*exp(-.62*uv.x+.65*uv.y);
}
vec3 shot(vec2 uv,float a){
    vec2 drift=vec2(sin(a),.45*sin(a-.8));
    float glow=exp(-2.0*length(uv-vec2(-1.15,.92)));
    vec3 col=vec3(.025,.003,.012)+vec3(4.,.79,.14)*glow*(.55+valueNoise(uv*3.+.2*drift));
    col=distant(col,uv,vec2(-.97,.35)+.35*drift,.16,.17,.67,.068);
    col=distant(col,uv,vec2(.92,-.68)+.26*drift,.27,-.68,.46,.105);
    col=distant(col,uv,vec2(1.81,.02)+.29*drift,.28,-.79,.53,.085);
    col=distant(col,uv,vec2(.45,.83)+.31*drift,.24,-.4,.76,.071);
    col=distant(col,uv,vec2(-.55,.63)+.21*drift,.43,-.75,.46,.12);
    col=distant(col,uv,vec2(.49,.19)+.26*drift,.31,-.9,.59,.066);
    col=distant(col,uv,vec2(-1.23,-.22)+.15*drift,.33,.83,.54,.073);
    col=distant(col,uv,vec2(.08,-.89)+.24*drift,.61,.28,.45,.106);
    col+=motes(uv,a,6.)+.45*motes(uv,a+.3,11.);
    col=distant(col,uv,vec2(1.39,.76)+.24*drift,.71,.47,.65,.057);
    col=distant(col,uv,vec2(-1.59,.67)+.13*drift,.53,-.97,.44,.039);
    col=distant(col,uv,vec2(-1.69,-1.08)+.16*drift,.90,.82,.53,.093);
    col=corpuscle(col,uv,vec2(1.18,-.175)+.14*drift,.638,-.96+.13*cos(a),1.17+.18*sin(a-.7),a+.8,.074);
    col=corpuscle(col,uv,vec2(-.32,.01)+.123*drift,1.07,.47+.12*sin(a-.7),.81+PULSE*sin(a+.63),a,0.);
    return col*(1.-.23*dot(uv,uv)/4.);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 sum=vec3(0);
    for(int i=0;i<4;i++){
        vec2 sub=(vec2(i%2,i/2)-.5)*.5;
        vec2 uv=(2.*(fragCoord+sub)-iResolution.xy)/iResolution.y;
        sum+=tonemapAgX(shot(uv,6.2831853*fract(iTime/3.))*1.09);
    }
    fragColor=vec4(linearToSrgb(sum*.25)+ditherTPDF(fragCoord,0),1.);
}
