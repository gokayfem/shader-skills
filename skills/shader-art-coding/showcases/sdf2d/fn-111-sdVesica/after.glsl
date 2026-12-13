// Under the mangroves | light passing through windblown branches
// @render time=1.5
#define DEBUG_MODE 0 // 1 pupil, 2 skin normals
#define AA 3
const float TIP=0.545;
const float OPEN=0.302;
const float CLOSED=0.085;
const float PERIOD=3.0;
const float TURN=6.283185307;
float bell(float x){return exp(-x*x);}
float sat1(float x){return clamp(x,0.0,1.0);}

// Log-polar growth around the spectacle. A soft minimum rounds the
// scales. Local site offsets give each plate an asymmetric keel.
float plates(vec2 p,float dist,out float pigment){
    float a=atan(p.y,abs(p.x)+abs(p.y)<0.000001 ? 0.000001 : p.x);
    float v=log(max(0.7,dist)/0.78);
    vec2 uv=vec2(a*40.0/TURN+v*0.8, v*5.6+0.34*smoothstep(0.0,0.22,v));
    uv+=vec2(0.16,0.24)*fbm(6.0*p,3);
    vec2 f=fract(uv), g=floor(uv);
    float sum=0.0, squared=0.0, height=0.0;
    pigment=0.0;
    for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){
        vec2 o=vec2(i,j), id=g+o;
        id.x=mod(id.x,40.0);
        vec2 seed=hash22(id);
        vec2 q=f-o-0.5-0.57*(seed-0.5);
        float h=dot(q,q);
        float k=exp(-13.0*h);
        sum+=k;
        squared+=k*k;
        float crest=bell((q.x+0.15*q.y)*6.0)*bell(q.y*2.2);
        height+=k*(0.74-0.63*h+0.18*q.y+0.12*crest);
        pigment+=k*hash12(id+14.0);
    }
    pigment/=sum;
    float seam=1.0-smoothstep(0.46,0.93,squared/(sum*sum));
    return height/sum-0.21*seam;
}
float skinHeight(vec2 p,out float dye,out float gap,out float ridge){
    float dist=length(p);
    float rim=dist-0.765+0.023*fbm(p*5.0,3);
    float h=plates(p,dist,dye);
    gap=smoothstep(0.32,0.61,h);
    ridge=bell((rim-0.031)*35.0);
    float grain=fbm(39.0*p,3);
    vec2 keratin=vec2(0.91*p.x+0.41*p.y,0.91*p.y-0.41*p.x);
    float lines=valueNoise(keratin*vec2(36.0,165.0)+grain);
    float relief=0.106*h+0.0026*grain+0.00085*lines;
    return mix(0.077+0.038*ridge+0.0012*grain,relief,smoothstep(0.015,0.068,rim))
        +0.046*bell((rim-0.13)*7.0)+0.016*fbm(p*3.0,3);
}
vec3 skin(vec2 p,float rim,vec3 L,float sun){
    float id,gap,ridge,x,y,z;
    float h=skinHeight(p,id,gap,ridge);
    const float e=0.003;
    vec3 n=normalize(vec3(h-skinHeight(p+vec2(e,0),x,y,z),
                          h-skinHeight(p+vec2(0,e),x,y,z),e));
#if DEBUG_MODE == 2
    return n*0.5+0.5;
#endif
    float pat=fbm(p*3.6,4)+0.28*sin(9.0*p.y+3.0*p.x)+0.66*(id-0.5);
    float stain=fbm(p*24.0,4);
    vec3 dye=mix(vec3(0.007,0.027,0.023),vec3(0.072,0.235,0.164),smoothstep(-0.33,0.33,pat+0.3*stain));
    dye=mix(dye,vec3(0.48,0.31,0.095),smoothstep(0.42,0.81,pat+0.32*stain));
    float fleck=fbm(p*87.0,3);
    dye*=max(0.12,1.0+0.73*stain+0.3*fleck);
    dye+=vec3(0.32,0.207,0.052)*smoothstep(0.48,0.71,fleck+0.41*stain+0.13*pat);
    dye=mix(vec3(0.058,0.031,0.014)*(1.0+0.6*stain),dye,smoothstep(0.026,0.087,rim));
    float ao=mix(0.16+0.84*gap,1.0,ridge)*smoothstep(-0.02,0.026,rim);
    float diffuse=max(dot(n,L),0.0);
    float spec=max(dot(n,normalize(L+vec3(0,0,1))),0.0);
    // Sample along the key direction for short plate-to-plate shadows.
    float shadow=smoothstep(-0.02,0.14,rim+0.19*dot(p,L.xy));
    for(int i=1;i<=3;i++){
        float d=0.023*float(i*i);
        float blocker=skinHeight(p+L.xy*d,x,y,z)-h-d*L.z;
        shadow*=1.0-0.68*smoothstep(-0.21*d,0.21*d,blocker);
    }
    vec3 key=vec3(1.0,0.84,0.59)*sun*(0.34+0.66*shadow);
    vec3 fill=vec3(0.22,0.38,0.52)*(0.25+0.75*max(n.y,0.0));
    return ao*(dye*(fill+diffuse*key)+key*(0.057*pow(spec,15.0)+(0.19+ridge)*pow(spec,86.0))
        +vec3(0.065,0.102,0.12)*gap*pow(max(dot(n,normalize(vec3(0.6,0.45,0.4))),0.0),12.0));
}

// Anchor tissue to both the moving sphincter and the outer limbus.
vec3 stroma(vec2 q,float slit,float rim,float sun){
    float radial=length(q);
    vec2 dir=q/max(0.002,radial);
    float u=max(slit,0.0)/max(0.015,max(slit,0.0)+max(-rim,0.0));
    vec2 tissue=dir*(mix(0.38+0.56*u,0.22+radial,0.61));
    float fold=fbm(tissue*8.0,4);
    float lace=fbm(tissue*28.0,4);
    float twist=0.078*fold+0.015*lace+0.04*sin(6.0*u);
    vec2 strand=dir+vec2(-dir.y,dir.x)*twist;
    float coarse=valueNoise(vec3(strand*23.0,u*6.0));
    float fiber=valueNoise(vec3(strand*84.0,u*11.0));
    float hair=valueNoise(vec3(strand*166.0,u*16.0));
    float band=u+0.15*fold+0.047*lace;
    float web=0.40*coarse+0.32*fiber+0.22*hair+0.32*lace+0.22*fold;
    web+=0.2*bell((band-0.36)*21.0)-0.26*bell((band-0.46)*14.0);
    vec3 c=mix(vec3(0.042,0.007,0.002),vec3(1.0,0.34,0.025),smoothstep(0.17,0.64,web));
    c=mix(c,vec3(2.1,1.47,0.49),smoothstep(0.56,0.89,web));
    c*=mix(vec3(1),vec3(0.23,0.6,0.58),smoothstep(0.52,0.94,band));
    c*=0.25+0.75*smoothstep(0.0,0.1,slit);
    c+=vec3(0.41,0.23,0.06)*bell((slit-0.024-0.009*lace)*95.0);
    c*=smoothstep(0.002,0.012,slit)*smoothstep(0.02,0.135,-rim+0.031*lace);
    float shade=smoothstep(0.0,0.47,-rim-0.21*q.y+0.09*q.x);
    return c*(0.148+sun*shade*(0.41-0.45*q.y+0.19*q.x));
}

// The reflected grove is sampled in direction space on the convex cap.
vec3 canopy(vec2 p,float t,float sun){
    vec3 n=vec3(p,sqrt(max(0.0,1.0-dot(p,p))));
    vec3 R=reflect(vec3(0,0,-1),n);
    vec2 uv=R.xy/(1.2+R.z);
    uv.x+=0.039*sin(t+2.7*uv.y);
    float foliage=fbm(uv*8.0,5)+0.34*fbm(uv*27.0,3);
    float gap=smoothstep(-0.11,0.12,foliage+0.62*uv.y-0.26);
    float branch=uv.x+0.38*uv.y+0.022*fbm(uv*14.0,4);
    gap*=smoothstep(0.009,0.025,abs(branch-0.085));
    gap*=smoothstep(0.005,0.019,abs(branch+0.43*uv.y-0.22));
    float fresnel=0.018+0.982*pow(max(0.0,1.0-n.z),5.0);
    vec3 sky=vec3(0.42,0.75,1.0)*smoothstep(-0.18,0.3,R.y)*(0.52+4.4*gap);
    vec2 light=uv-vec2(-0.26,0.36);
    float d=length(light);
    sky+=vec3(1.0,0.91,0.69)*sun*(330.0*bell(d*34.0)+21.0*bell(d*9.0))*(0.16+gap);
    return sky*fresnel;
}
vec3 scene(vec2 p,float t){
    p+=vec2(0.19,0.015);
    p=mat2(0.98,0.199,-0.199,0.98)*p;
    p.x*=0.89;
    float rim=length(p)-0.765+0.023*fbm(p*5.0,3);
    vec2 q=p-vec2(0.044*sin(t),0.018*cos(t));
    float w=mix(CLOSED,OPEN,0.5+0.5*cos(t-0.48));
    // r-d = w and r^2-d^2 = TIP^2
    float r=0.5*(TIP*TIP/w+w);
    float slit=sdVesica(q,r,r-w);
#if DEBUG_MODE == 1
    return vec3(smoothstep(-0.003,0.003,slit));
#endif
    vec3 L=normalize(vec3(-0.66,0.78,0.52));
    float sun=1.45-0.78*cos(t);
    float leaf=smoothstep(-0.22,0.14,0.3+p.x*0.37+p.y*0.19+0.21*fbm(2.0*p+sin(t)*0.15,3)-0.22*cos(t));
    vec3 c=vec3(0);
    if(rim<0.006){
        c=vec3(0.001,0.002,0.003)+stroma(q,slit,rim,sun);
        c+=canopy(p-0.3*(p-q),t,sun)*smoothstep(0.0,0.072,-rim);
        c+=vec3(0.35,0.62,0.75)*bell((rim+0.014)*156.0)*max(0.0,-p.y+0.15)*valueNoise(p*29.0);
    }
    if(rim> -0.006){
        vec3 surface=skin(p,rim,L,sun*(0.21+0.79*leaf));
        c=mix(c,surface,smoothstep(-0.005,0.005,rim));
    }
    return c*exp(-0.38*dot(p,p));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 col=vec3(0);
    for(int i=0;i<AA;i++)for(int j=0;j<AA;j++){
        vec2 offset=(vec2(i,j)+0.5)/float(AA)-0.5;
        vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
        float blur=smoothstep(0.88,1.84,length(p+vec2(0.19,0.015)));
        p+=2.0*offset*(1.0+2.8*blur)/iResolution.y;
        col+=tonemapAgXPunchy(scene(p,TURN*fract(iTime/PERIOD)));
    }
    fragColor=vec4(linearToSrgb(col/float(AA*AA))+ditherTPDF(fragCoord,0),1);
}
