// Daybreak | @render time=0.35
const float TURN = 6.283185307;
const float LIGHT = 1.35;
const float FUR_LENGTH = 0.041; // 3 sigma must fit inside one .125 cell
const float RESPONSE_DELAY = .65; // radians after the sun brightens
const float MINOR_SWING = .115;

// Inverse covariance in the rotated image plane. Axis points down the shaft.
// Offsets and sigmas use the same scene-to-pixel conversion.

float hair(vec2 delta, vec2 axis, vec2 sigma, float px){
    vec2 k = (px*px)/(sigma*sigma);
    vec3 conic = vec3(k.y,0.,k.y)+(k.x-k.y)*axis.xxy*axis.xyy;
    vec2 pixelOffsetPx = delta/px;
    return splatEval2D(pixelOffsetPx,conic);
}

float lid(vec2 p){
    float x=p.x;
    float y=p.y-.09*x*x+.045*x;
    return length(vec2(.742*x,y*(1.+.28*x*x)+.18*x*x*y/sqrt(.009+y*y)))-.693;
}

// Coat whorl: hairs follow the socket, fanning out over the cheek.
vec3 coat(vec2 p,float px,float t){
    vec2 cell=floor(p/.125);
    float shade=0., shine=0.,silver=0.;
    float blur=smoothstep(.91,1.79,length(p));
    for(int y=-1;y<=1;y++) for(int x=-1;x<=1;x++){
        vec2 id=cell+vec2(x,y);
        for(int j=0;j<55;j++){
            vec3 h=hash32(id+float(j)*31.42);
            vec2 c=(id+h.xy)*.125;
            vec2 r=hash22(id+float(j)*18.2+7.);
            float d=lid(c);
            vec2 dir=normalize(vec2(.67*c.x,c.y-.09*c.x*c.x)+vec2(.00001));
            float ang=atan(dir.y,dir.x)+1.26*exp(-2.65*abs(d))+.32*sin(c.x*6.+c.y*4.)+.16*sin(c.y*14.-c.x*8.);
            ang+=.43*(r.x-.5)+.016*sin(t+c.x*3.);
            vec2 u=vec2(cos(ang),sin(ang));
            float width=max(.00195,px*.45)+.004*blur*blur;
            float g=hair(p-c,u,vec2(FUR_LENGTH*(.54+.46*r.y),width),px)*.002/width;
            shade+=g*(h.z-.5);
            shine+=g*pow(h.z,11.);
            silver+=g*smoothstep(.962,1.,r.y);
        }
    }
    float d=lid(p);
    float streak=fbm(vec2(p.x*2.,p.y*4.),3);
    float stripe=smoothstep(-.62,.59,sin(11.*p.y-3.*p.x+streak*2.1+2.*shade));
    vec3 tint=mix(vec3(.034,.021,.018),vec3(.38,.151,.046),stripe);
    float cream=1.-smoothstep(.12,.38,d+.09*streak+.12*p.y+.065*shade);
    tint=mix(tint,vec3(.59,.394,.224),cream);
    float key=exp(-2.*pow(abs(p.x+.86+.32*p.y),2.))*(.85+.56*p.y);
    vec3 col=tint*(.37+.58*shine)*exp(.75*shade)+vec3(1.,.79,.51)*(.26*silver+.21*shine);
    return col*(vec3(1.45,.97,.65)*key+vec3(.15,.21,.28)*(.95+.58*p.x));
}

vec3 eye(vec2 p,float px,float t){
    float r=length(p);
    vec2 u=p/max(.00001,r);
    if(r<.105) return vec3(.001,.002,.003);

    float b=.26-MINOR_SWING*cos(t-RESPONSE_DELAY);
    float edge=inversesqrt(dot(u*u,1./vec2(b*b,.548*.548))+.00001);
    float v=clamp((r-edge)/(.864-edge),0.,1.);
    vec2 q=u*(7.+2.*v);
    // Stretch the pigment with the same radial coordinate as the splat centers.
    vec2 stroma=u*mix(.35,.864,v);
    float rough=fbm(stroma*18.,4);
    float fold=fbm(q+.18*rough,4);
    float rays=fbm(u*(41.+4.*v)+rough*.4,3);
    float fibers=0.;
    vec2 bent=p+vec2(-u.y,u.x)*(.008*rough+.005*fold);
    float a=atan(bent.y,bent.x)/TURN+.5;
    for(int j=-17;j<=17;j++){
        float id=mod(floor(a*860.)+float(j),860.);
        vec3 h=hash32(vec2(id,27.));
        float ang=((id+h.x)/860.-.5)*TURN;
        vec2 dir=vec2(cos(ang),sin(ang));
        float start=inversesqrt(dot(dir*dir,1./vec2(b*b,.548*.548)));
        vec2 center=dir*mix(start,.864,h.y);
        fibers+=hair(bent-center,dir,vec2(.032+.09*h.z,max(px*.47,.0028)),px)*h.z;
    }
    float lace=fbm(26.*stroma+fold+rough*.42,4);
    float ring=v+.135*fold+.05*rough+.045*lace;
    float crypt=abs(ring-.31-.12*rays);
    float ridge=exp(-30.*crypt);
    vec3 c=mix(vec3(.74,.258,.031),vec3(.174,.365,.229),smoothstep(.16,.48,ring));
    c*=exp(.86*fold+.75*rays+.36*rough+.54*lace)*(.31+fibers*.33+ridge*.48);
    float scallop=r-edge+.006*rough;
    c*=.16+.94*smoothstep(.0,.13,ring);
    c+=vec3(.48,.24,.066)*exp(-abs(scallop-.014-.006*fold)*120.)*(.7+.5*lace);
    c*=1.-.48*exp(-abs(scallop-.032-.009*rays)*82.);
    c*=1.-smoothstep(.632,.86,r+.04*rough);
    c=mix(vec3(.001,.002,.003),c,smoothstep(-px,2.*px,scallop));
    return c;
}
// Reflection of a break in the canopy across the curved cornea.
vec3 sky(vec2 q,float t){
    vec3 n=vec3(q*.94,sqrt(max(.01,1.-.8836*dot(q,q))));
    vec3 ray=reflect(vec3(0,0,-1),n);
    vec2 w=ray.xy/(1.+.55*ray.z);
    float wind=.014*sin(t+5.*w.x);
    float leaves=fbm(w*8.+wind,5);
    float canopy=smoothstep(.01,.17,w.y+.08+leaves*.29);
    canopy*=smoothstep(-.19,.15,.49-length(w+vec2(.28,-.21))+.21*leaves);
    float sun=length(w-vec2(-.349,.29));
    float disk=1.-smoothstep(.023,.039,sun);
    vec3 cloud=mix(vec3(.32,.57,.91),vec3(1.,.88,.71),exp(-6.*sun));
    vec3 skyColor=cloud*(.155+.053*leaves)*(.035+canopy);
    skyColor+=vec3(1.,.845,.6)*(6.*disk+1.8*exp(-27.*sun)+.22*exp(-8.*sun))*canopy;
    return skyColor*(.53+smoothstep(.19,.96,length(q)));
}

// Guard hairs arch over the socket and cast narrow shadows.
vec3 guards(vec2 p,vec3 col,float px){
    for(int j=0;j<44;j++){
        vec3 h=hash32(vec2(j,17));
        float x=h.x*1.84-.92;
        float y=sqrt(max(.001,.697*.697-.55*x*x))/(1.+.28*x*x)-.16*x*x;
        y+=.09*x*x-.045*x;
        float s=p.x-x;
        float len=.075+.35*h.y;
        float z=s/len;
        float curve=y+.097+(.96*h.z-.69)*s-.064*z*z;
        float width=max(.0015,px*.54);
        float fade=smoothstep(0.,.17,z)*(1.-smoothstep(.47,1.,z));
        float dist=p.y-curve;
        col*=1.-.41*fade*exp(-abs(dist+.016)*118.);
        col=mix(col,mix(vec3(.001),vec3(.76,.48,.24),pow(h.z,7.)),fade*.71*exp(-.5*dist*dist/(width*width)));
    }
    return col;
}

vec3 photo(vec2 p,float t,float px){
    float grain=fbm(p*36.,3);
    float d=lid(p)+.006*grain;
    float light=.76+.29*cos(t);
    vec2 q=p-vec2(.044*sin(t)-.035,.012*cos(t));
    vec3 c=vec3(0.);
    if(d<.235){
        vec3 iris=eye(q,px,t);
        iris*=smoothstep(-.025,.36,-d-.215*p.y+.035*grain)*(.91-.88*p.y+.48*p.x);
        vec3 gloss=sky(q,t)*smoothstep(-.04,.13,-d-.083*p.y);
        float rim=exp(-abs(d-.012)*209.);
        float wet=pow(.5-.48*sin(6.*p.x+p.y*3.+grain),3.)*(.65-.59*p.y);
        vec3 skin=vec3(.007,.004,.004)*exp(.69*grain+.77*fbm(p*89.,2));
        skin+=vec3(.46,.61,.8)*rim*(.012+wet*wet*3.);
        float bead=exp(-abs(d+.004)*320.)*smoothstep(.22,.57,grain)*smoothstep(.0,.5,-p.y);
        gloss+=vec3(1.3,1.2,.94)*bead;
        skin+=vec3(.036,.023,.019)*exp(-abs(d-.054)*83.)*(.5+.47*grain);
        c=mix(iris+gloss,skin,smoothstep(-px,px,d));
    }
    if(d>.012){
        vec3 fur=coat(p,px,t);
        float border=smoothstep(.019,.096,d+clamp(.018*grain+.016*log(.025+fur.r),-.09,.006));
        c=mix(c,fur,border);
    }
    c=guards(p,c,px);
    return LIGHT*light*c*exp(-.34*dot(p,p));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float px=2./iResolution.y;
    vec2 p=(fragCoord-.5*iResolution.xy)*px;
    p=mat2(.987,-.16,.16,.987)*p*1.04+vec2(-.13,.035);
    vec3 c=photo(p,TURN*fract(iTime/3.),px*1.04);
    fragColor=vec4(linearToSrgb(tonemapAgX(max(c,vec3(0.))))+ditherTPDF(fragCoord,0),1.);
}
