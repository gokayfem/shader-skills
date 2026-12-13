// VIGIL | Papaver at daybreak. Orthographic macro, coordinates in half-frame heights.
// @render time=0.5
#define DEBUG_MODE 0 // 5 rim only
const float POWER=1.85;
const float BACK=3.8;
const vec3 sun=vec3(1.,.63,.235);
float px;
float cover(float d){return 1.-smoothstep(-px,px,d);}
float sqrP(float x){return x*x;}
float cloud(vec2 p){return .5+.5*simplexNoise(p);}

// Defocused grass, with aperture discs where the sky breaks through.
vec3 meadow(vec2 p,float t){
    p.x+=.016*sin(t+p.y);
    float sky=smoothstep(-.6,1.8,p.x*.52+p.y+.25*simplexNoise(p*2.5));
    vec3 c=mix(vec3(.003,.013,.018),vec3(.055,.16,.135),sky);
    c*=.35+cloud(p*3.)+.26*cloud(p*8.);
    for(int i=0;i<9;i++){
        vec2 r=hash22(vec2(i,32));
        float d=p.x-(r.x-.5)*4.+(.3-r.y)*p.y+.03*sin(t+r.x*5.);
        c*=1.-.63*exp(-sqrP(d/(.04+.14*r.y)))*smoothstep(-.9,.6,-p.y);
    }
    for(int i=0;i<44;i++){
        vec2 r=hash22(vec2(i,17));
        float size=.024+.19*hash12(r*91.);
        float d=length(p-(r-.5)*vec2(4.,2.5))/size;
        c+=mix(vec3(.32,.72,.65),sun,sky)*(.011+sky*sky*.48)
          *(.6+.55*smoothstep(.55,1.1,d))*(1.-smoothstep(.75,1.25,d));
    }
    return c+sun*1.4*exp(-2.2*dot(p-vec2(1.53,1.04),p-vec2(1.53,1.04)));
}

// Each sheet fans out from the calyx. Wrinkles shorten toward its free edge.
float tissue(vec2 p,float id){
    vec2 s=vec2(p.x/(.46+p.y)+id*1.7,p.y);
    s.x+=.024*simplexNoise(s*vec2(5.,6.)+id);
    return .022*simplexNoise(s*vec2(14.,3.))
          +.009*simplexNoise(s*vec2(33.,9.))
          +.004*simplexNoise(s*vec2(56.,21.))
          +.0017*simplexNoise(s*vec2(115.,47.));
}
vec3 silk(vec3 c,vec2 q,float t,float gap){
    for(int i=0;i<4;i++){
        float k=float(i);
        vec2 p=q-vec2((k-1.5)*.139,.89+.087*sin(2.8*k));
        p.x-=.16*sin(4.5*k)*p.y+.023*sin(t-.65*k)*smoothstep(.0,.6,p.y);
        vec2 extent=vec2(.31-.028*k,.485+.055*cos(k*3.));
        vec2 r=p/extent;
        float d=(length(r)-1.)*.34;
        if(d>.09)continue;
        vec2 uv=p+vec2(0.,.49);
        float h=tissue(uv,k);
        vec2 edge=p/max(.1,length(r))+vec2(0.,.49);
        d+=tissue(edge,k)*.43+.014*simplexNoise(edge*10.)+.003*simplexNoise(edge*46.);
        vec2 e=vec2(.003,0.);
        vec2 grad=vec2(tissue(uv+e,k)-tissue(uv-e,k),tissue(uv+e.yx,k)-tissue(uv-e.yx,k))/.006;
        vec3 n=normalize(vec3(r* .73+grad*.31,sqrt(max(.025,1.-dot(r,r)))));
        float rim=rimLight(n,vec3(0,0,1),POWER);
        float light=max(0.,dot(n,normalize(vec3(.85,-.25,.24))));
        float thin=exp(-abs(d)*64.);
        vec3 red=vec3(.49,.014,.008)*(.24+light*1.6+1.35*thin)*exp(18.*h);
        red+=vec3(1.,.107,.011)*(rim*.87+thin*.4)*(.48+light);
        red+=vec3(.65,.065,.009)*smoothstep(.02,.52,q.x)*(.31+light+thin);
        red*=smoothstep(-.04,.27,gap)*.95+.045;
        if(DEBUG_MODE!=5)c*=1.-.78*exp(-max(d,0.)*39.);
        if(DEBUG_MODE==5)red=vec3(rim);
        c=mix(c,red,cover(d));
    }
    return c;
}
float shell(float y){
    float h=(y-.697)/.697;
    float w=.065+.408*sqrt(max(0.,1.-h*h))*(1.+.18*h);
    return mix(.053+.009*cos(y*3.),w,1.-exp(-18.*sqrP(max(y,0.))));
}
float opening(vec2 q){
    float seam=q.x+.055-.075*sin(q.y*5.);
    return q.y-.542-1.23*abs(seam)+.014*sin(q.y*24.+q.x*6.)+.008*simplexNoise(q*25.);
}
// Tapered trichomes in arc coordinates. Search adjacent root intervals.
vec3 whiskers(vec3 c,float x,float y,float facing,float t){
    float side=sign(x);
    float stepY=.011;
    for(int j=-6;j<=6;j++){
        float cell=floor(y/stepY)+float(j);
        vec2 r=hash22(vec2(cell,side+stepY));
        float root=(cell+r.x)*stepY;
        if(root>1.29)continue;
        float w=shell(root);
        if(root>.85 && opening(vec2(side*w,root))>0.)continue;
        float len=(.038+.075*r.y*r.y)*(.8+.2*cos(root*7.));
        float f=(abs(x)-w+.006)/len;
        if(f<0.||f>1.)continue;
        float bend=(.18+.51*(r.x-.5)+.12*sin(t+root*4.))*f+.13*f*f;
        float dist=abs(y-root-bend*len);
        float a=cover(dist+.00016)*smoothstep(-.03,.13,f)*(1.-smoothstep(.36,1.,f));
        c+=sun*a*(.18+facing*3.9)*(.4+r.y);
    }
    return c;
}


// Small pinned dew lenses, with a dark meniscus, lower caustic and sky reflection.
vec3 dew(vec3 c,vec2 p,float radius,float angle){
    vec2 r=rot2(angle)*p/radius;
    float l=length(r);
    if(l>1.9)return c;
    vec3 n=vec3(r,sqrt(max(0.,1.-l*l)));
    float reflection=rimLight(normalize(n),vec3(0,0,1),2.3);
    float focus=exp(-10.*dot(r+vec2(.54,-.17),r+vec2(.54,-.17)));
    vec3 glass=c*(.28+.23*r.x)+vec3(.34,.55,.095)*focus;
    glass+=vec3(.17,.33,.36)*reflection+sun*7.*exp(-77.*sqrP(length(r-vec2(.52,-.38))));
    glass+=vec3(.51,.68,.77)*exp(-38.*sqrP(length(r-vec2(.18,-.65))));
    c*=1.-.83*exp(-1.8*sqrP(length(r+vec2(.49,-.08))));
    return mix(c,glass,cover((l-1.)*radius));
}

// Foreshortened bristles, rooted on the face of the sepal.
vec3 downy(vec3 col,vec2 q,float u,float rim,float key){
    vec2 grid=vec2(.043,.049);
    vec2 cell=floor(q/grid);
    for(int i=-1;i<=1;i++)
    for(int j=-1;j<=1;j++){
        vec2 id=cell+vec2(i,j);
        vec2 r=hash22(id);
        vec2 root=(id+r)*grid;
        float k=hash12(id+7.);
        if(k<.25||abs(root.x)>shell(root.y)-.004)continue;
        vec2 b=vec2(u*.044+.018*(r.y-.5),.013+.021*r.x)*(.53+.56*k);
        vec2 delta=q-root;
        float h=clamp(dot(delta,b)/dot(b,b),0.,1.);
        float a=cover(length(delta-b*h)+.00019)*(1.-h*h);
        col*=1.-.52*exp(-sqrP(length(delta)*204.));
        col+=sun*a*(.18+key+rim)*k;
    }
    return col;
}
vec3 photograph(vec2 p,float t){
    vec3 c=meadow(p,t);
    if(DEBUG_MODE==5)c=vec3(0);
    p.x-=.063*sin(t)*(p.y+1.);
    vec2 b=p-vec2(-.71,.115);
    float a=.73+.069*sin(t-.65);
    vec2 axis=vec2(cos(a),sin(a));
    vec2 q=vec2(dot(b,axis)-.622,dot(b,vec2(axis.y,-axis.x)));
    float x=q.x,y=q.y;
    if(y<0.||b.x<-.16){
        vec2 B=vec2(b.x,max(b.y,.0001));
        x=length(B)-.622;
        y=-.622*(atan(B.y,B.x)-a)+min(0.,b.y);
        axis=normalize(B);
    }
    float w=shell(y);
    float face=max(0.,dot(axis,vec2(.68,.77))*sign(x));
    float seam=x+.055-.075*sin(y*5.);
    float gap=opening(vec2(x,y));
    // A moving penumbra from grass between the bud and the sun.
    float beam=.19+.81*smoothstep(-.23,.21,p.x-.55*p.y+.57*sin(t+.15)+.12);
    if(y>.23&&abs(x)<.68&&y<1.62)c=silk(c,q,t,gap);
    if(abs(x)>w+.14||y>1.29)return c;
    float u=clamp(x/w,-1.,1.);
    float az=asin(u);
    vec2 s=vec2(az*mix(.06,.44,smoothstep(.02,.32,y)),y);
    float grain=simplexNoise(s*vec2(88.,51.));
    float d=max(abs(x)-w+.002*grain,gap);
    if(d<.014){
        float slope=(shell(y+.004)-shell(y-.004))/.008;
        float ridge=az*14.+.6*sin(6.*y)+.38*simplexNoise(s*5.);
        float vein=cos(ridge);
        float lip=exp(-abs(gap)*84.);
        float z=sqrt(max(0.,1.-u*u));
        vec3 n=normalize(vec3(u-sign(seam)*lip*.58+.08*sin(ridge)+grain*.069,
                               -slope+.5*lip+.055*simplexNoise(s*91.),z+.001));
        vec3 L=normalize(vec3(dot(axis,vec2(.78,.95)),dot(axis,vec2(-.95,.78)),-.48));
        float rim=rimLight(n,vec3(0,0,1),POWER);
        float key=max(0.,dot(n,L))*sqrt(beam);
        float fiber=simplexNoise(s*vec2(163.,23.));
        vec3 skin=mix(vec3(.026,.052,.01),vec3(.259,.33,.048),.43+.23*vein+.26*simplexNoise(s*vec2(21.,6.))+.13*grain+.1*fiber);
        vec3 col=skin*(vec3(.28,.44,.47)+3.*key+lip*.9);
        col+=rim*BACK*(sun*(.017+key*key)+vec3(.019,.039,.055)*max(0.,-n.x));
        col+=sun*.32*lip;
        if(y>.12){
            float tilt=a-.73+.063*sin(t);
            col=downy(col,q,u,rim,key);
            col=dew(col,q-vec2(.116,.415),.053,tilt);
            col=dew(col,q-vec2(.209,.468),.023,tilt);
            col=dew(col,q-vec2(.165,.335),.012,tilt);
            col=dew(col,q-vec2(-.238,.59),.026,tilt);
        }
        if(DEBUG_MODE==5)col=vec3(rim);
        c=mix(c,col,cover(d));
    }
    if(DEBUG_MODE!=5&&abs(abs(x)-w)<.135)c=whiskers(c,x,y,face*beam,t);
    return c;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    px=1.05/iResolution.y;
    vec2 p=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 c=vec3(0);
    for(int i=0;i<4;i++){
        vec2 offset=vec2(float(i%2)-.5,float(i/2)-.5)/iResolution.y;
        vec3 sampleColor=photograph(p+offset,6.2831853*fract(iTime/3.));
        if(DEBUG_MODE==5)c+=.25*sampleColor;
        else c+=.25*tonemapAgXPunchy(sampleColor*1.23/(1.+.18*dot(p,p)));
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.);
}
