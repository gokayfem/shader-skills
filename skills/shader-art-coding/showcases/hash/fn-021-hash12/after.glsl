// June, after rain
// @render time=1.2
const float DENSITY=4.45;
const int SAMPLES=36;
const float ANGLE=.62;
vec3 garden(vec2 uv,float t){
    vec2 p=uv+.03*vec2(sin(t),cos(t));
    vec3 c=mix(vec3(.002,.008,.009),vec3(.14,.26,.04),smoothstep(-.35,.62,gradientNoise(p*2.)));
    for(int i=0;i<26;i++){
        vec3 a=hash32(vec2(float(i),17.));
        float r=length(p-a.xy*vec2(2.,1.5)+vec2(.1,.4));
        c+=vec3(.58,.74,.24)*a.z*a.z*(1.-smoothstep(.11,.18,r));
    }
    return c*vec3(.12,.18,.21);
}
float glint(vec3 n,vec3 h,float k){
    vec3 d=n-h;
    return exp(-k*dot(d,d));
}
vec3 flesh(vec2 u,vec3 n,vec3 l){
    // Compact bowls overlap across staggered rows. Retain nearest achene coordinates.
    vec2 a=u+.19*vec2(gradientNoise(u*.76),gradientNoise(u*.69+7.));
    vec2 slope=vec2(0.),v=vec2(0.);
    float pit=0.,dist=100.,h=0.,angle=0.;
    for(int j=0;j<2;j++){
        float row=floor(a.y)+float(j);
        float offset=.5*mod(row,2.);
        for(int i=0;i<2;i++){
            vec2 id=vec2(floor(a.x-offset)+float(i),row);
            float rnd=hash12(id);
            vec2 center=id+vec2(offset,0.)+.34*(hash22(id+51.)-.5);
            float tilt=.79*(rnd-.5);
            vec2 q=rot2(tilt)*(a-center);
            vec2 w=q*vec2(1.18,1.)/(.92+.18*rnd);
            float r=dot(w,w);
            float f=max(0.,1.-r*3.);
            pit+=f*f*f*f;
            slope-=rot2(-tilt)*(w*vec2(6.8,5.5))*f*f*f;
            if(r<dist){
                dist=r; v=q*vec2(9.8,5.6)/(.75+.43*hash12(id+13.));
                h=rnd;angle=tilt;
            }
        }
    }
    vec3 tissue=gradientNoiseD(u*4.);
    vec3 pore=gradientNoiseD(u*19.);
    vec3 grain=gradientNoiseD(u*43.);
    float mottling=gradientNoise(u*1.5)+.5*tissue.x;
    slope+=.105*tissue.yz+.062*pore.yz+.036*grain.yz;
    v.x*=1.+.32*v.y;
    v.x+=.055*sin(5.*v.y+h*31.);
    float d=length(v);
    float seed=1.-smoothstep(.955,1.025,d);
    float line=sin(24.*v.x+2.*v.y+grain.x);
    vec2 dome=v*vec2(.84,.54)/sqrt(max(.035,1.-d*d));
    dome.x+=.082*line;
    slope=mix(slope,rot2(-angle)*(dome+.053*grain.yz),seed);
    vec3 b=normalize(vec3(n.z,0.,-n.x));
    vec3 normal=normalize(n+slope.x*b+slope.y*cross(n,b));
    vec3 V=vec3(0.,0.,1.);
    vec3 H=normalize(l+V);
    float nl=max(0.,dot(normal,l));
    float macroLight=max(0.,dot(n,l)*.74+.26);
    float occlusion=(1.-.85*pit)*(1.-.8*exp(-5.*abs(d-1.)));
    // Longitudinal groove and pale seam along the hull
    float scar=exp(-44.*(v.x+.22)*(v.x+.22));
    vec3 gold=mix(vec3(.31,.074,.003),vec3(1.,.67,.15),h)*(.88+.15*line+.45*grain.x-.46*scar);
    gold+=vec3(.34,.21,.08)*exp(-114.*(v.x-.38)*(v.x-.38));
    vec3 skin=vec3(.76,.005,.007)*exp(.65*mottling+.29*pore.x+.29*grain.x);
    skin.g+=.021*pit;
    vec3 col=skin*(vec3(.021,.004,.005)+vec3(.42,.19,.09)*macroLight+.89*nl*macroLight)*occlusion;
    col=mix(col,gold*(.14+.75*nl+.22*macroLight)*(1.-.74*smoothstep(.56,1.,d)),seed);
    float gloss=glint(normal,H,155.)*3.7+glint(normal,H,21.)*.13;
    gloss+=glint(normal,normalize(vec3(.82,.3,.56)),95.)*2.;
    col+=vec3(1.,.93,.8)*gloss*mix(occlusion,.25,seed)*(.07+.93*macroLight);
    col+=vec3(.04,.062,.11)*pow(1.-clamp(normal.z,0.,1.),4.)*occlusion;
    return col;
}
// A pinned footprint with small, area-preserving cap oscillations.
vec3 dew(vec2 u,vec3 n,vec3 l,float t){
    vec2 cell=floor(u);
    float h=hash12(cell+113.);
    vec2 center=cell+.28+.44*hash22(cell+7.);
    float radius=.021+.149*h*h*h*h;
    if(h<.47)radius=0.;
    if(all(equal(cell,vec2(1.,2.)))){
        center=vec2(1.45,2.46);
        radius=.357;
    }
    if(radius==0.)return flesh(u,n,l);
    float wobble=.031*sin(2.*t+6.28*h)+.012*sin(3.*t);
    vec2 q=(u-center)*vec2(1.+wobble,1./(1.+wobble))/radius;
    float r=length(q)*(.99+.025*gradientNoise(u*8.));
    vec3 b=normalize(vec3(n.z,0.,-n.x));
    vec3 up=cross(n,b);
    vec2 lightDir=normalize(vec2(dot(l,b),dot(l,up))+.00001);
    float shade=1.-.76*(1.-smoothstep(.85,1.31,length(q+.32*lightDir)))*(1.-smoothstep(1.,1.20,r));
    if(r>=1.)return flesh(u,n,l)*shade;
    float z=sqrt(max(0.,1.-r*r));
    vec3 N=normalize(vec3(q,z+.16)+.28*n);
    vec3 V=vec3(0.,0.,1.);
    vec3 D=refract(-V,N,.751);
    vec2 hit=u+radius*z*vec2(dot(D,b),dot(D,up))/max(.45,-dot(D,n));
    vec3 c=flesh(hit,n,l)*(.09+.7*z);
    float caustic=exp(-84.*(r-.79)*(r-.79))*smoothstep(.39,.87,-dot(q,lightDir));
    c+=vec3(1.,.074,.006)*caustic*(.35+.82*smoothstep(.1,.32,radius));
    vec3 R=reflect(-V,N);
    float F=.032+.968*pow(1.-clamp(N.z,0.,1.),5.);
    vec3 sky=mix(vec3(.016,.002,.004),vec3(.43,.65,.88),smoothstep(.36,.48,R.y+.18*R.x));
    vec3 H=normalize(l+V);
    c=mix(c,sky,F);
    c+=vec3(1.,.93,.81)*(16.*glint(N,H,630.)+.24*glint(N,H,26.)+4.*glint(N,normalize(H+vec3(.18,.04,.0)),950.));
    c+=vec3(.56,.82,1.)*glint(N,normalize(vec3(-.82,.15,.61)),160.);
    return c;
}
vec3 exposure(vec2 uv,float t,vec2 aperture){
    vec2 p=rot2(ANGLE)*(uv+vec2(.68,.57)-.04*vec2(cos(t),sin(t)));
    p/=vec2(1.82,2.27);
    p.x/=1.+.21*p.y;
    float depth=sqrt(max(0.,1.-dot(p,p)));
    p+=aperture*(.75/iResolution.y+.025*max(0.,abs(depth-.89)-.042));
    if(dot(p,p)>=1.)return garden(uv,t);
    float z=sqrt(max(.000001,1.-dot(p,p)));
    vec2 u=vec2(atan(p.x,z)*sqrt(1.-p.y*p.y),asin(p.y))*vec2(1.,1.14)*DENSITY;
    vec3 l=normalize(vec3(-.17+.47*cos(t),.94,.07+.13*sin(t)));
    return dew(u,vec3(p,z),l,t)*(.23+.88*smoothstep(-.41,.36,p.y-.56*p.x+.12*cos(t)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float t=6.2831853*fract(iTime/3.);
    vec3 c=vec3(0.);
    for(int i=0;i<SAMPLES;i++){
        float a=float(i)*2.39996+6.2831853*hash12(floor(fragCoord));
        vec2 lens=vec2(cos(a),sin(a))*sqrt((float(i)+.5)/float(SAMPLES));
        c+=tonemapAgX(exposure(uv,t,lens)*1.32);
    }
    fragColor=vec4(linearToSrgb(c/float(SAMPLES)),1.);
}
