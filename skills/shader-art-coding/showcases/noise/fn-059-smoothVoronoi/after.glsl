// Sepia • the passing shadow
// @render time=0.4
#define DEBUG_MODE 0 // 1 pigment field, 2 skin normal, 5 signal
const float softK=8.0, sharpK=31.0;
const float period=3.0;
float bell(float x) { return exp(-x*x); }
float lobe(vec3 a,vec3 b,float power) { return pow(max(dot(a,b),0.0),power); }

// Local coordinates of the sloping socket. A heavy brow overhangs the globe.
vec2 socket(vec2 p) {
    return vec2(p.x/.90,(p.y+.068*p.x*p.x+.032*sin(4.0*p.x))/.54);
}
struct Skin { float h; float rim; float cell; float signal; float grain; float band; };
Skin mantle(vec2 p,float t) {
    vec2 q=socket(p);
    float r=length(q);
    float s=fbm(p*3.3,5);
    float rim=r-1.0+.09*s+.04*q.x*q.y;
    float wave=.5+.5*cos(3.1*p.x-.9*p.y+2.2*s-t);
    float signal=smoothstep(.04,.96,wave);
    vec2 st=p*vec2(3.9,5.6)+vec2(.75*s,.35*fbm(p*4.0+11.,4)+.25*sin(4.*p.x));
    float cell=smoothVoronoi(st,mix(sharpK,softK,signal));
    float grain=smoothVoronoi(p*25.0+1.7*st,14.0);
    float band=fbm(p*vec2(1.7,4.0),4);
    float fold=rim+.1*s+.047*sin(q.x*6.+q.y*3.);
    float h=.145*bell((rim-.155)/.195)+.032*bell((rim-.035)/.045)
           +(.066+.08*band)*bell((fold-.49)/.144)
           +.034*bell((fold-.81)/.19)+.105*band+.035*s;
    h+=smoothstep(.04,.38,rim)*(.027*bell(cell*2.3)+.0038*bell(grain*2.5));
    h+=.0019*fbm(p*42.,3);
    return Skin(h,rim,cell,signal,grain,band);
}

vec3 hide(vec2 p,Skin m,vec3 n,vec3 light,float blur) {
    float edge=m.cell-.22*m.signal+.11*m.band;
    float copper=smoothstep(.14,.46,edge);
    float fleck=smoothstep(.09,.3,m.grain+.14*m.signal);
    vec3 base=mix(vec3(.083,.014,.006),vec3(.69,.255,.065),copper);
    float blue=smoothstep(.32,.54,edge+.42*m.band);
    base=mix(base,vec3(.018,.196,.19),blue);
    base=mix(base,vec3(.74,.56,.28),.69*bell((edge-.46)*13.));
    base*=mix(.18,1.,fleck);
    base+=vec3(.44,.68,.59)*smoothstep(.52,.75,m.grain)*blue;
    base=mix(vec3(.25,.085,.034)*(1.+m.band),base,smoothstep(.03,.27,m.rim));
    float ao=smoothstep(-.04,.13,m.rim)*(.64+.36*smoothstep(-.05,.09,m.h));
    float spec=lobe(n,normalize(light+vec3(0,0,1)),mix(96.,21.,blur));
    vec3 diff=vec3(.092,.116,.145)+vec3(1.4,1.08,.79)*max(dot(n,light),0.);
    vec3 lit=base*diff+vec3(.72,.88,1.)*spec*.54;
    lit+=vec3(.037,.19,.25)*lobe(n,normalize(vec3(.9,.25,.25)),6.);
    // Broad compression shadow beneath the orbital fold.
    float under=smoothstep(.0,.6,-socket(p).y)*bell((m.rim-.32)*8.);
    float sheen=bell((m.rim-.035)*47.)*max(0.,-socket(p).y);
    return lit*ao*(1.-.58*under)+vec3(.12,.26,.29)*sheen*(.5+m.band);
}

// Reflected water surface seen in the convex cornea
vec3 sea(vec3 ray,float t) {
    vec2 v=ray.xy;
    vec2 swell=vec2(.045*sin(t),.042*cos(t));
    float ripple=fbm(v*vec2(5.,16.)+swell*4.,5);
    float sky=smoothstep(.25,.95,v.y+.25*ripple);
    float strip=bell((v.y-.71-.09*ripple)*17.)*bell((v.x+.32)*2.9);
    vec3 col=vec3(.095,.29,.42)*sky*(.75+ripple);
    col+=vec3(.72,.92,1.)*strip*(.42+.76*ripple);
    col+=vec3(7.,6.4,5.)*bell(length((v-vec2(-.49,.68)-swell*.38)*vec2(25.,46.)));
    float glitter=bell((v.y-.59-.14*ripple)*38.)*smoothstep(.06,.31,ripple);
    col+=vec3(2.,3.,3.)*glitter*bell((v.x+.41)*3.);
    return col;
}

vec3 globe(vec2 q,float rim,float t,float px) {
    vec3 n=normalize(vec3(q*vec2(.67,.52),sqrt(max(.08,1.-dot(q,q)*.41))));
    vec3 ray=reflect(vec3(0,0,-1),n);
    vec2 a=q-vec2(.056*tanh(3.*sin(t-.5)),.023*cos(t));
    a*=1.-.075*dot(a,a);
    float x=a.x;
    float y=a.y-.115*cos(7.7*x)+.15*cos(3.9*x)+.063;
    float slit=.172+.038*cos(t-.25);
    float pupil=length(vec2(x/.755,y/slit))+.017*fbm(a*47.,3);
    // Project the pixel footprint onto the curved slit, including its tips.
    float slope=.8855*sin(7.7*x)-.585*sin(3.9*x);
    float dy=y/(slit*slit);
    float aa=px*clamp(length(vec2((x/.570025+dy*slope)/.90,dy/.54))*.52,.84,6.);
    float mask=smoothstep(1.-aa,1.+aa,pupil);
    // Relax the pupil bend toward the limbus; fibres fork around crypts.
    vec2 v=vec2(x,mix(y,a.y,.26+.71*smoothstep(.26,.91,length(a))));
    v+=.011*vec2(fbm(a*16.,4),fbm(a*22.+31.,4));
    float r=length(v);
    vec2 d=v/max(.055,r);
    float folds=fbm(d*9.+r*2.,4);
    float ridges=fbm(d*vec2(36.,29.)+r*3.2+folds*.66,3);
    float threads=gradientNoise(d*86.+r*6.+ridges);
    float f=folds*.84+ridges+.49*threads;
    float crypt=smoothVoronoi(a*vec2(19.,12.)+2.*folds,13.);
    float collar=bell((r-.54-.09*folds)*8.);
    f+=.16*fbm(a*88.,3)+collar*.5*(crypt-.49);
    float rings=sin(38.*r+folds*7.+ridges*3.);
    vec3 iris=mix(vec3(.085,.024,.012),vec3(.97,.56,.17),smoothstep(-.45,.48,f+.12*rings));
    iris=mix(iris,vec3(.067,.235,.216),smoothstep(.56,.97,length(q))*clamp(.7+folds,0.,1.));
    iris*=.64+.36*smoothstep(.03,.24,crypt)+.18*folds;
    iris+=vec3(.35,.23,.09)*collar*bell((crypt-.46)*12.);
    iris*=.25+.75*smoothstep(1.,1.43,pupil);
    iris+=vec3(.89,.45,.09)*bell((pupil-1.12)*17.);
    float shadow=smoothstep(.0,.21+.41*max(q.y,0.),-rim);
    iris*=shadow*(.56-.42*q.y)*(.92+.39*q.x)*(.34+.66*bell(length(q)*1.26));
    vec3 eye=mix(vec3(.0007,.0014,.0022),iris,mask);
    eye+=vec3(.007,.019,.032)*bell((ray.y-.18)*2.8)*bell((ray.x+.32)*2.);
    eye+=sea(ray,t)*smoothstep(.0,.12,-rim);
    eye+=vec3(.056,.145,.19)*bell((rim+.05)*32.)*max(-q.y,0.);
    return eye;
}

vec3 sampleScene(vec2 uv,float t,float px,vec2 jitter) {
    vec2 p=mat2(.974,-.226,.226,.974)*uv+vec2(.235,.025);
    float defocus=smoothstep(.91,2.08,length(p*vec2(.88,1.3)));
    p+=jitter*(px+.034*defocus);
    Skin m=mantle(p,t);
    float e=.0035+.008*defocus;
    vec2 grad=vec2(mantle(p+vec2(e,0),t).h, mantle(p+vec2(0,e),t).h)-m.h;
    vec3 n=normalize(vec3(-grad/e+p*.34,1));
    vec3 light=normalize(vec3(-.52,.87,.38));
    vec3 col=hide(p,m,n,light,defocus);
    if(m.rim<.015) col=mix(globe(socket(p),m.rim,t,px),col,smoothstep(-.013,.013,m.rim));
    col*=exp(-.62*dot(uv,uv)+.32*uv.y);
    if(DEBUG_MODE==1) col=vec3(m.cell);
    if(DEBUG_MODE==2) col=.5+.5*n;
    if(DEBUG_MODE==5) col=vec3(m.signal);
    return tonemapAgX(max(col,vec3(0))*2.2);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord) {
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float t=6.28318530718*fract(iTime/period);
    vec3 sum=vec3(0);
    for(int i=0;i<8;i++) {
        float phi=float(i)*2.39996+hash12(fragCoord)*6.28318;
        vec2 offset=sqrt((float(i)+.5)/8.)*vec2(cos(phi),sin(phi))*.59;
        sum+=sampleScene(uv,t,2./iResolution.y,offset);
    }
    fragColor=vec4(linearToSrgb(sum/8.)+ditherTPDF(fragCoord,0),1.);
}
