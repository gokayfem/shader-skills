// Lantern, at the creek's edge
// @render time=1.2
#define DEBUG_MODE 0 // 5 isolates the three bounded light weights
const vec3 LIME = vec3(0.62,1.0,0.032);
float phase;
float flash(float delay){
    // The signal overdrives both rails, giving a dark dwell and a bright hold.
    float drive = 0.25 + 1.05*cos(phase-2.4-delay);
    return saturate(drive);
}
float contact, occlusion;
vec3 eyeRay, origin, normalHit, localHit;
float closest, matID;
// Nearest analytic hit in the ellipsoid unit frame.
void shell(vec3 c, vec3 size, float tilt, float id){
    mat2 m=rot2(-tilt);
    vec3 o=origin-c, d=eyeRay;
    o.xy=m*o.xy; d.xy=m*d.xy;
    o/=size; d/=size;
    float a=dot(d,d), b=dot(d,o), det=b*b-a*(dot(o,o)-1.0);
    if(det>0.0){
        float t=(-b-sqrt(det))/a;
        if(t<closest){
            closest=t; matID=id; localHit=o+d*t;
            normalHit=normalize(localHit/size);
            normalHit.xy=transpose(m)*normalHit.xy;
        }
    }
}
// Finite shaft with a rounded distal joint.
void limb(vec3 a,vec3 b,float r){
    vec3 v=b-a, o=origin-a;
    float l=dot(v,v);
    vec3 h=eyeRay-v*dot(v,eyeRay)/l, k=o-v*dot(v,o)/l;
    float A=dot(h,h),B=dot(h,k),D=B*B-A*(dot(k,k)-r*r);
    if(D>0.0 && A>0.00001){
        float t=(-B-sqrt(D))/A;
        float f=dot(o+t*eyeRay,v)/l;
        if(f>0.0 && f<1.0 && t<closest){
            closest=t; matID=6.0; normalHit=normalize(k+h*t); localHit=vec3(f,0,0);
        }
    }
    shell(b,vec3(r*1.12),0.0,6.0);
}
vec3 contactPoint;
void beetle(){
    shell(vec3(-0.27,0.0,0),vec3(.48,.18,.23),0.,2.);
    for(int i=0;i<8;i++){
        float j=float(i);
        shell(vec3(.02+j*.127,-.039+.007*j,0),vec3(.128,.164-.0017*j*j,.226-.002*j*j),.09,10.+j);
    }
    shell(vec3(.27,.127,0),vec3(.787,.194,.261),-.064,3.);
    shell(vec3(-.565,.115,0),vec3(.293,.19,.262),.26,4.);
    shell(vec3(-.814,.03,0),vec3(.169,.144,.196),0.,2.);
    for(int s=-1;s<=1;s+=2){
        float z=float(s);
        shell(vec3(-.884,.039,z*.158),vec3(.099,.105,.086),0.,5.);
        vec3 a=vec3(-.95,.068,.073*z);
        for(int j=0;j<12;j++){
            float f=float(j);
            float ang=.86-.111*f+.16*sin(phase+f*.25+z);
            vec3 b=a+vec3(-.047*cos(ang),.047*sin(ang),z*.022);
            limb(a,b,.011-.00042*f);
            a=b;
        }
        for(int i=0;i<3;i++){
            float j=float(i), dir=j-1.;
            vec3 hip=vec3(-.54+.18*j,-.11,.11*z);
            vec3 knee=hip+vec3(dir*.153+.02,.166-.024*j,.193*z);
            vec3 foot=vec3(-.52+.62*j+.102*z*dir,-.471,.24*z);
            vec3 toe=foot+vec3(.149*dir-.095,-.018,.017*z);
            vec3 delta=toe-foot;
            float t=saturate(dot(contactPoint-foot,delta)/dot(delta,delta));
            vec3 dif=contactPoint-foot-t*delta;
            contact*=1.-.92*exp(-length(dif)*36.);
            // Project leg onto the local receiver along the key.
            vec3 toKey=normalize(vec3(-.64,.87,-.49));
            vec3 axis=knee-foot;
            vec3 rel=contactPoint-foot;
            vec3 projected=axis-toKey*dot(axis,toKey);
            float part=saturate(dot(rel,projected)/dot(projected,projected));
            vec3 gap=axis*part-rel;
            float depth=max(.0,dot(gap,toKey));
            float width=.016+.21*depth;
            occlusion*=1.-.88*exp(-dot2(gap-depth*toKey)/(width*width))*.016/width;
            limb(hip,knee,.027);
            limb(mix(hip,knee,.25),mix(hip,knee,.8),.034);
            limb(knee,foot,.017);
            limb(foot,toe,.009);
            limb(toe,toe+vec3(.049*dir-.025,-.013,.008*z),.005);
            for(int h=1;h<=5;h++){
                float f=float(h);
                vec3 root=mix(knee,foot,.105*f+.18);
                limb(root,root+vec3(.013*dir,-.032,.019*z),.0028);
            }
        }
    }
}
// Beads are seated across the cylindrical surface.
void dew(){
    for(int i=0;i<22;i++){
        vec2 seed=hash22(vec2(41.,float(i)));
        float x=(seed.x-.5)*3.56;
        float theta=1.18*seed.y-.12;
        float r=.008+.042*seed.x*seed.y;
        if(i==0){x=1.235; theta=.24; r=.106;}
        if(i==1){x=-1.18; theta=.39; r=.068;}
        if(i==2){x=.806; theta=1.04; r=.05;}
        if(i>2 && (x>1.42 || abs(x)<.87 || abs(x-1.235)<.16 || abs(x+1.18)<.12))continue;
        vec3 up=vec3(0,cos(theta),sin(theta));
        vec3 center=vec3(x,-.74,0)+up*(.36+.42*r);
        float dist=length(contactPoint-center);
        contact*=.23+.77*smoothstep(r*.78,1.33*r,dist);
        shell(center,vec3(r),0.,7.);
    }
}
// A narrow strip of stem can contribute hairs to an orthographic ray.
// Choose cells at the stem axis, allowing for parallax and the bent tips.
void fuzz(){
    float axisX=origin.x-origin.z*eyeRay.x/eyeRay.z;
    for(int i=-6;i<=6;i++){
        float cell=floor(axisX*42.)+float(i);
        vec2 h=hash22(vec2(cell,21.));
        float a=h.y*3.24-1.21;
        vec3 outDir=vec3(0,cos(a),sin(a));
        vec3 root=vec3((cell+h.x)/42.,-.74,0)+.358*outDir;
        float len=.012+.044*h.x*h.x;
        limb(root,root+outDir*len+vec3(-.54*len,0,0),.00155);
    }
}
vec3 creek(vec2 uv){
    vec2 b=uv+vec2(.012*sin(phase),.006*cos(phase));
    float mist=valueNoise(b*1.9)*.68+.32*valueNoise(b*4.);
    float shaft=valueNoise(vec2(5.*b.x-2.5*b.y,b.y));
    vec3 col=mix(vec3(.001,.002,.005),vec3(.035,.141,.182),mist*mist*shaft);
    for(int i=0;i<34;i++){
        vec2 p=hash22(vec2(float(i),17.));
        float seed=hash12(p*90.);
        vec2 v=b-(p-.5)*vec2(4.,2.5);
        float r=length(v);
        float rad=.019+.19*seed;
        float disk=1.-smoothstep(rad*.7,rad*1.26+.016,r);
        col+=mix(vec3(.025,.105,.14),vec3(.46,.66,.115),step(.91,p.x))*
            (.012+.3*pow(p.y,3.))*disk*(.4+.6*smoothstep(.0,rad,r));
    }
    return col;
}
vec3 skyBox(vec3 r,float rough){
    float strip=1.-smoothstep(.035,.042+rough,abs(r.y-.58+.22*r.x));
    float leaves=valueNoise(r.xy*vec2(6.,2.));
    return vec3(.36,.65,.98)*(strip*leaves*2.+smoothstep(.25,1.,r.y)*.45)+
        vec3(1.,.81,.57)*5.*pow(max(0.,dot(r,normalize(vec3(-.63,.54,-.62)))),15.)+
        vec3(.28,.65,.76)*smoothstep(.52,.99,-r.z);
}
vec3 picture(vec2 uv){
    vec2 q=rot2(-.225)*uv;
    eyeRay=normalize(vec3(-.075,-.46,-1));
    vec3 right=normalize(cross(eyeRay,vec3(0,1,0)));
    origin=q.x*right+q.y*cross(right,eyeRay)-eyeRay*4.-vec3(.17,.115,0);
    closest=10.;
    matID=0.;
    shell(vec3(0,-.74,0),vec3(100,.36,.36),0.,1.);
    contact=1.; occlusion=1.; contactPoint=origin+closest*eyeRay;
    dew();
    float was=closest;
    if(abs(q.y+.56)<.51)fuzz();
    if(closest<was)matID=8.;
    beetle();
    vec3 p=origin+closest*eyeRay,n=normalHit,u=localHit;
    float id=matID;
    float power=(flash(-.27)+flash(0.)+flash(.27))/3.;
    vec3 lamp=vec3(.658,-.105,.108);
    vec3 result;
    if(id==0.)result=creek(uv);
    else{
        vec3 base=vec3(.018,.012,.009);
        float ao=1., gloss=1.;
        float rough=.18;
        if(id==1.){
            vec2 bark=vec2(p.x,atan(p.z,p.y+.74));
            bark.y+=.022*gradientNoise(bark*3.)+.018*sin(p.x*3.);
            vec3 ribs=valueNoiseD(bark*vec2(4.,27.));
            vec3 veins=valueNoiseD(bark*vec2(16.,78.));
            vec3 cells=valueNoiseD(bark*vec2(113.,105.));
            vec3 tangent=vec3(0,-n.z,n.y);
            n=normalize(n+tangent*(.123*ribs.z+.088*veins.z+.046*cells.z)+vec3(.055*cells.y,0,0));
            base=mix(vec3(.012,.034,.006),vec3(.19,.267,.036),ribs.x*.43+.27*veins.x+.30*cells.x);
            base*=.45+.64*valueNoise(bark*vec2(2.,6.));
            ao=occlusion*contact*(1.-.93*exp(-1.7*dot2(vec2(p.x+.15,p.z*3.1))));
            gloss=.20;rough=.47;
            base*=mix(vec3(.55,.73,.83),vec3(1.05,.85,.46),smoothstep(-.6,1.4,p.x));
            base*=.66+.47*gradientNoise(bark*vec2(2.,4.))+.32*ribs.x;
        }else{
            vec3 pits=valueNoiseD(vec2(p.x+p.z*.44,p.y-p.z)*145.);
            vec3 grain=valueNoiseD(vec2(p.x,p.y-p.z)*58.);
            n=normalize(n+vec3(pits.yz,grain.z)*.031);
            base*=.45+pits.x;
            if(id==3.){
                float angle=atan(u.z,u.y+1.e-7);
                vec2 coord=vec2(u.x,angle+.026*grain.x+.018*sin(u.x*6.));
                float flute=coord.y*39.;
                float seam=exp(-abs(angle)*74.);
                vec3 scratches=valueNoiseD(coord*vec2(19.,92.));
                vec3 tanV=vec3(0,-u.z,u.y);
                n=normalize(n+tanV*(.079*sin(flute)+.064*scratches.z-.96*sign(angle)*seam));
                base=mix(vec3(.003,.007,.013),vec3(.038,.058,.057),.4*scratches.x+.3*pits.x+.17*cos(flute));
                ao=(1.-.96*seam)*smoothstep(-.82,-.48,p.x);
                gloss=.4+.19*scratches.x;rough=.28;
                // Punctures in shallow longitudinal rows on the wing case.
                vec2 pores=coord*vec2(28.,5.1);
                vec2 cell=floor(pores);
                vec2 d=fract(pores)-.5+.33*(hash22(cell)-.5);
                float pit=exp(-dot(d,d)*34.)*smoothstep(.06,.38,1.-abs(u.x));
                n=normalize(n-.94*pit*(tanV*d.y+vec3(d.x,0,0)));
                ao*=1.-.58*pit;
                float ridge=exp(-abs(angle-1.65)*23.);
                base+=vec3(.39,.208,.072)*ridge;
                n=normalize(n+tanV*(.12*sin(16.*angle)+.042*sin(69.*angle)));
            }
            if(id==4.){
                float ink=smoothstep(.51,.61,u.y+.19*u.x+.064*grain.x+.035*pits.x);
                base=mix(vec3(.63,.041,.006)*(.58+.52*grain.x+.21*pits.x),vec3(.006,.007,.009),ink);
                gloss=.54;rough=.24;
            }
            if(id==5.){
                vec2 h=vec2(u.x+u.z*.38,u.y)*12.;
                h.x+=.5*mod(floor(h.y),2.);
                n=normalize(normalHit+vec3(fract(h)-.5,0.)*.11);
                base=vec3(.002,.004,.005)*(.4+hash12(floor(h)));
                rough=.035;
            }
            if(id==6.){
                base=vec3(.038,.015,.005)*(.52+pits.x);
                gloss=.52;
            }
            if(id==8.){base=vec3(.042,.068,.015);gloss=.08;}
            if(id>=10.){
                ao=.28+.72*smoothstep(.0,.7,-u.y);
                if(id>=14. && id<=16.) base=vec3(.47,.39,.092);
            }
        }
        vec3 l=normalize(vec3(-.64,.87,-.49)),ref=reflect(eyeRay,n);
        float key=max(0.,dot(n,l));
        float fres=pow(1.-saturate(dot(-eyeRay,n)),4.);
        result=base*(vec3(.16,.24,.36)+key*vec3(3.,2.28,1.46));
        result+=gloss*skyBox(ref,rough)*(.091+.61*fres);
        result+=gloss*vec3(.55,.82,1.)*pow(max(0.,dot(ref,normalize(vec3(.4,.8,.44)))),82.);
        result+=(base+.025)*LIME*power*.57*max(0.,dot(n,normalize(lamp-p)))/(.034+dot2(lamp-p));
        if(id==8.)result+=vec3(.078,.106,.034)*smoothstep(-.35,.81,n.y+.32);
        if(id>1. && id!=7. && id!=8.){
            // Cool near-bank fill separates the overlapping legs and plates.
            vec3 fill=normalize(vec3(-.4,-.3,.86));
            result+=base*vec3(.16,.26,.4)*max(0.,dot(n,fill));
            result+=gloss*vec3(.06,.114,.16)*pow(max(0.,dot(ref,fill)),16.);
        }
        result*=ao;
        if(id==7.){
            n=normalHit; ref=reflect(eyeRay,n);
            vec3 bent=refract(eyeRay,n,.751);
            float edge=pow(1.-saturate(dot(n,-eyeRay)),3.);
            vec3 bed=vec3(.108,.183,.018)*(.3+valueNoise((p.xy+.13*bent.xy)*vec2(21,134)));
            float lens=smoothstep(.05,.59,dot(n,normalize(vec3(.59,-.78,.24))));
            result=bed*(.17+2.2*lens)+(.075+.89*edge)*skyBox(ref,.042);
            result+=vec3(3.8,4.2,4.)*pow(max(0.,dot(ref,l)),96.);
            result+=vec3(.55,.94,1.)*pow(max(0.,ref.y),48.);
            result+=LIME*power*(.055+.72*pow(max(0.,dot(ref,normalize(lamp-p))),22.));
        }
        if(id>=14. && id<=16.)result+=LIME*flash((id-15.)*.27)*(1.2+3.*ao)*(.93-.61*abs(u.x));
    }
    vec3 off=origin-lamp;
    float r=length(off-eyeRay*dot(off,eyeRay));
    result+=LIME*power*(.71*exp(-8.*r)+.039*exp(-2.7*r));
    if(DEBUG_MODE==5)return vec3(id>=14. && id<=16. ? flash((id-15.)*.27) : 0.);
    result*=1.-.34*smoothstep(.85,2.,length(uv));
    return tonemapAgXPunchy(result*1.6);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=TAU*fract(iTime/3.);
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 sum=vec3(0);
    for(int i=0;i<4;i++){
        vec2 offset=rot2(.46365)*(vec2(i%2,i/2)-.5);
        sum+=.25*picture(uv+offset/iResolution.y);
    }
    fragColor=vec4(linearToSrgb(sum)+ditherTPDF(fragCoord,0),1.);
}
