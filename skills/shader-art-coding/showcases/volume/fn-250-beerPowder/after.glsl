// Ashfall | The last light on the caldera
// @render time=0.4
const vec3 LIGHT = normalize(vec3(-.54,.18,-.82));
const float EXTINCTION = 23.0;
const float FLOW = .24;
float phase;

float puff(vec3 p,vec3 c,vec3 r){
    return (1.0-length((p-c)/r))*r.z;
}
// The column flares into a sheared cap. Advect the fine structure with the wind
// over each cycle using a pair of staggered, overlapping windows.
float ash(vec3 p,int count){
    float h=p.y;
    float k=.086+.23*h;
    float f=k-length(p.xz-vec2(.23*h*h,0.0));
    f=min(f,.89-h);
    f=max(f,puff(p,vec3(-.027,.71,.05),vec3(.29,.24,.26)));
    f=max(f,puff(p,vec3(.24,.90,-.06),vec3(.36,.30,.35)));
    f=max(f,puff(p,vec3(.55,.82,.06),vec3(.27,.23,.27)));
    f=max(f,puff(p,vec3(.77,.93,-.06),vec3(.38,.18,.21)));
    f=max(f,puff(p,vec3(1.12,.85,-.08),vec3(.39,.12,.14)));
    if(f<-.37||h<-.05)return 0.0;
    vec3 q=p*7.5+vec3(2.4,4.5,9.1);
    float a=phase-7.0*h-4.0*p.x;
    q+=vec3(.15*cos(a),.17*sin(a),.14*cos(a));
    vec3 dir=mix(vec3(.1,1.,.14),vec3(1.,.16,-.1),smoothstep(.45,1.0,h));
    float u=fract(phase/6.2831853),v=fract(u+.5);
    vec3 r=q-(v-.5)*dir*FLOW*7.5;
    q-=(u-.5)*dir*FLOW*7.5;
    float amp=.23*smoothstep(-.32,.55,h)+.064;
    for(int i=0;i<7;i++){
        if(i>=count)break;
        float n=mix(valueNoise(r),valueNoise(q),.5-.5*cos(phase));
        f+=amp*(n-.5);
        q=2.06*q.yzx+vec3(3.7,1.8,9.2);
        r=2.06*r.yzx+vec3(3.7,1.8,9.2);
        amp*=.54;
    }
    return EXTINCTION*smoothstep(-.044,.068,f);
}
vec3 vista(vec2 p){
    float cirrus=fbm(p*vec2(1.7,15.)+vec2(0.,.046*sin(phase)),6);
    vec3 sky=mix(vec3(1.3,.37,.098),vec3(.009,.04,.11),smoothstep(-.29,1.24,p.y+.12*cirrus));
    sky+=vec3(1.4,.5,.12)*exp(-2.0*length(p-vec2(-1.1,.21)));
    sky*=1.+.49*cirrus;
    vec2 sun=p-vec2(-.98,.32);
    float radius=length(sun);
    sky+=vec3(1.,.48,.15)*(14.*(1.-smoothstep(.079,.085,radius))+3.*exp(-7.*radius));
    sky*=exp(-.66*smoothstep(.06,.38,cirrus)*exp(-3.*radius));
    for(int i=0;i<5;i++){
        float j=float(i);
        float y=.008-.108*j+.31*fbm(vec2(p.x*1.6,6.4*j),8);
        vec3 ridge=mix(vec3(.42,.155,.09),vec3(.009,.021,.05),sqrt(.247*j));
        float cut=fbm(vec2(14.*p.x+3.*p.y+cirrus,7.*p.y+12.*j),6);
        ridge*=.84+.21*cut;
        ridge+=vec3(.15,.061,.026)*exp(-10.*abs(y-p.y)-j*.68)*(.65+.65*cut);
        ridge+=vec3(.09,.061,.063)*smoothstep(.02,.22,y-p.y+.11*cirrus+.05*cut);
        sky=mix(sky,ridge,1.0-smoothstep(y-.003,y+.003,p.y));
    }
    // Valley inversions drift below the line of the vent.
    float veil=fbm(p*vec2(3.,24.)+vec2(.07*cos(phase),5.),7);
    sky+=vec3(.15,.085,.064)*smoothstep(-.36,.46,veil)*exp(-6.*abs(p.y+.32));
    return sky+vec3(.52,.15,.034)*exp(-2.8*radius);
}
// xz height field. The two channels displace the same rock that shades them.
vec2 cone(vec2 p){
    float r=length(p);
    vec2 fan=p/(r+.085);
    float wrinkle=fbm(fan*8.+p*1.3,5,2.13,.52);
    float rough=fbm(p*15.,5,2.14,.55);
    float h=.046-.59*max(0.,r-.134)+.078*wrinkle+.033*rough;
    h-=.105*(1.-smoothstep(.06,.15,r));
    float x=p.x+.038*rough+.043*wrinkle+.033*sin(15.*p.y);
    float river=min(abs(x-.39*p.y),abs(x+.72*p.y+.04)-.008*sin(19.*p.y)+.011);
    river=max(river,-p.y+.069);
    h-=.047*exp(-30.*river);
    return vec2(h,river);
}
vec3 basalt(vec2 p,vec2 rock){
    float e=.005;
    vec3 n=normalize(vec3(cone(p-vec2(e,0)).x-cone(p+vec2(e,0)).x,2.*e,
                          cone(p-vec2(0,e)).x-cone(p+vec2(0,e)).x));
    float shade=1.;
    for(int j=1;j<=9;j++){
        float t=.007*float(j*j);
        shade=min(shade,smoothstep(-.012,.014+.13*t,rock.x+t*LIGHT.y-cone(p+t*LIGHT.xz).x));
    }
    float crust=fbm(p*vec2(117.,86.)+vec2(0.,.35*sin(phase-28.*p.y)),4);
    vec3 color=vec3(.012,.019,.032)*(.25+.86*n.y)+vec3(.42,.145,.057)*shade*max(0.,dot(n,LIGHT));
    // Broad sunset skylight wraps onto west-facing stone.
    color+=vec3(.051,.021,.01)*max(0.,dot(n,normalize(vec3(-1.,.35,.12))))*(.25+.75*shade);
    float flow=rock.y+.009*crust+.005*sin(phase-34.*p.y);
    float hot=(1.-smoothstep(.008,.018,flow))*smoothstep(-.45,.1,crust);
    color+=vec3(1.,.047,.002)*exp(-29.*rock.y)*(.32+.21*n.y);
    color+=vec3(6.,.46,.014)*hot*hot*(1.+crust);
    return color;
}
vec3 spray(vec2 p){
    vec3 c=vec3(0.);
    if(p.y<-.16||p.y>.55||abs(p.x)>.64)return c;
    for(int i=0;i<145;i++){
        vec3 seed=hash33(vec3(i,36,84));
        float t=fract(phase/6.2831853+seed.x);
        float vy=.65+1.45*seed.y;
        float vx=1.45*(seed.z-.5);
        vec2 pos=vec2(vx*t,t*(vy-2.3*t));
        vec2 streak=vec2(vx,vy-4.6*t)*.007;
        vec2 d=p-pos;
        d-=streak*clamp(dot(d,streak)/max(dot(streak,streak),1e-7),-1.,1.);
        float r=length(d);
        c+=vec3(7.,.77,.05)*smoothstep(-.16,-.045,p.y)*smoothstep(0.,.08,t)*(1.-smoothstep(.43,.89,t))
            *(exp(-r*r*135000.)+.076*exp(-r*76.));
    }
    return c;
}
vec3 terrain(vec2 p,vec3 background){
    float z=1.4;
    for(int i=0;i<165;i++){
        vec2 rock=cone(vec2(p.x,z));
        float gap=p.y-rock.x;
        if(gap<.001){
            return basalt(vec2(p.x,z),rock);
        }
        z-=max(.003,gap*.34);
        if(z<-.24)break;
    }
    return background;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.0);
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y+vec2(.38,.44);
    vec3 col=vec3(0.0),tr=vec3(1.0);
    float heat=1.0+.24*sin(phase)+.09*cos(3.*phase);
    const float ds=.012;
    for(int i=0;i<106;i++){
        vec3 q=vec3(p,.636-(float(i)+.5)*ds);
        float s=ash(q,7);
        if(s>0.001){
            // Integrate extinction toward the sun. Only the direct beam uses Beer-Powder.
            float depth=0.0;
            for(int j=0;j<11;j++){
                float stepLength=.018+.012*float(j);
                float start=.012*float(j)+.006*float(j*j);
                depth+=stepLength*ash(q+LIGHT*(start+.5*stepLength),5);
            }
            vec3 light=vec3(5.1,2.05,.71)*beerPowder(depth);
            vec3 glow=heat*vec3(11.,.62,.009)*exp(-7.9*length(q));
            // Diffuse sky visibility and a broad warm multiple-scattering approximation.
            float roof=0.;
            for(int k=1;k<=5;k++){
                float t=float(k);
                roof+=.032*t*ash(q+vec3(.009*t,.016*t*t,.009*t),4);
            }
            vec3 bounce=vec3(.041,.081,.16)*(.16+1.32*exp(-.38*roof));
            bounce+=vec3(.44,.13,.062)*exp(-.31*depth);
            volumeStep(col,tr,vec3(s),s*(light+glow+bounce),ds);
        }
        if(tr.x<.003)break;
    }
    col+=tr*vista(p);
    col+=spray(p)*(.42+.58*tr.x);
    // Four subpixel cone traces integrate the fine sunlit gullies.
    if(p.y<.16){
        vec3 sum=vec3(0.);
        for(int sampleId=0;sampleId<4;sampleId++){
            vec2 offset=vec2(sampleId%2,sampleId/2)-.5;
            vec2 pixel=p+offset/iResolution.y;
            sum+=terrain(pixel,col);
        }
        col=sum*.25;
    }
    col+=heat*vec3(2.3,.134,.002)*exp(-13.0*length(p));
    col*=1.16*exp(-.145*dot(p-vec2(.38,.44),p-vec2(.38,.44)));
    fragColor=vec4(linearToSrgb(tonemapAgX(col))+ditherTPDF(fragCoord,0),1.0);
}
