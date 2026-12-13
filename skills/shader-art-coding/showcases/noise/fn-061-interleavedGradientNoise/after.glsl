// Soundings | A winter night above the tide line
// @render time=0.4
#define DEBUG_MODE 0 // 5 sample offsets, 6 fixed midpoint
const int STEPS = 196;
const float HORIZON = 0.295;
float bell(float x) { return exp(-x*x); }
float soft(float d,float aa) { return 1.-smoothstep(-aa,aa,d); }

// Emission through a folded sheet. The field lines lean toward a common vanishing point.
vec3 curtain(vec2 uv, float phase, float shift) {
    vec3 sum = vec3(0);
    float dz=4.0/float(STEPS);
    for(int i=0;i<STEPS;i++){
        float z = 0.6 + (float(i)+shift)*dz;
        vec2 p = uv*z;
        float x = (p.x + 0.34*p.y)/(1.+.16*p.y);
        float fold = x + 0.32*sin(2.4*x+0.32*sin(phase)) + 0.066*sin(6.0*x+phase);
        float d = z - 2.13 - 0.91*sin(1.67*fold-.34) - 0.21*sin(fold*5.0+0.46*cos(phase));
        float h = p.y - 1.13 - .045*sin(4.*x+phase);
        float u=x+.12*z+.023*sin(8.*x-phase);
        float ray = valueNoise(vec2(u*38.,2.0+sin(phase+x)));
        float pulse = .59+.36*sin(4.*x-1.3*z+phase);
        float density = (bell(d/.098)+.15*bell(d/.32))*(.34+ray*ray)*pulse;
        float a=max(0.,h);
        vec3 lines=vec3(.034,1.68,.81)*exp(-a*4.9)+vec3(.157,.03,.31)*bell((h-.47)/.51);
        sum += density*smoothstep(-.046,.063,h)*lines;
    }
    return sum*dz*9.;
}

vec3 heavens(vec2 p,float t,float shift,float blur){
    float dust=fbm(p*3.2,6);
    float veil=bell((p.x-.8*p.y+.13+dust*.48)*3.);
    vec3 sky=vec3(.0015,.005,.017)+vec3(.112,.127,.193)*exp(-p.y*6.);
    sky+=vec3(.021,.027,.042)*veil*max(.0,.55+dust*2.+fbm(p*45.,4));
    vec2 s=p*64.;
    vec2 id=floor(s);
    float mag=hash12(id);
    float r=length(fract(s)-.2-.6*hash22(id));
    float stars=smoothstep(.947-.09*veil,1.,mag);
    sky+=stars*stars*(.39*bell(r*7.)+.019*bell(r*3.9))*mix(vec3(.64,.78,1.),vec3(1.,.81,.63),hash12(id+77.))*(1.-blur);
    return sky+curtain(p,t,shift);
}

// Cross-fjord relief, with progressively finer faulting on the same rock mass.
float relief(vec2 q){
    float x=q.x,z=q.y;
    float peak=max(.64-.72*abs(x+1.14),.34-.52*abs(x-1.52));
    float ridge=.20+.052*sin(x*5.)+.075*sin(x*9.+1.);
    float h=max(peak-.78*abs(z-.53-.14*sin(4.*x)),ridge-.49*abs(z-1.));
    vec2 v=vec2(x,z)*3.7;
    float amp=.255;
    for(int i=0;i<7;i++){
        h-=amp*(abs(gradientNoise(v))-.136);
        v=mat2(1.78,1.01,-1.01,1.78)*v+7.1;
        amp*=.53;
    }
    return h-1.12*max(.31-z,0.);
}
vec3 mountains(vec2 p,vec3 sky,float water){
    if(p.y>.74) return sky;
    float z=-.12;
    for(int i=0;i<125;i++){
        float gap=p.y-relief(vec2(p.x,z));
        if(gap<.0){
            float back=.013;
            for(int j=0;j<5;j++){
                if(relief(vec2(p.x,z-back))>p.y) z-=back;
                back*=.5;
            }
            vec2 q=vec2(p.x,z), e=vec2(.003+.01*water,0.);
            vec3 n=normalize(vec3(relief(q-e)-relief(q+e),2.*e.x,relief(q-e.yx)-relief(q+e.yx)));
            float snow=smoothstep(.34,.72,n.y+.33*n.x+.8*(p.y-.3)+.18*fbm(q*66.,3));
            float key=max(.0,dot(n,normalize(vec3(.87,.49,-.22))));
            float shadow=1.;
            for(int j=1;j<9;j++){
                float l=float(j)*.038;
                shadow=min(shadow,smoothstep(-.04,.025,p.y+.59*l-relief(q+vec2(l,-.23*l))));
            }
            vec3 rock=mix(vec3(.0016,.003,.006),vec3(.045,.078,.115),snow);
            vec3 light=vec3(.43,.54,.64)*(.45+.55*n.y)+vec3(1.25,1.6,1.7)*key*shadow;
            float mist=smoothstep(.18,1.34,z)*(.34+.65*exp(-p.y*8.));
            return mix(rock*light*(1.-.58*water),vec3(.033,.067,.103),mist);
        }
        z+=.013;
    }
    return sky;
}

float boxMask(vec2 p,vec2 radius,float aa){
    vec2 d=abs(p)-radius;
    return soft(max(d.x,d.y),aa);
}

// The sheltered bank. Tree silhouettes grow in clusters on two depth planes.
float bank(float x){
    return .019+.05*bell((x-.85)*3.4)+.092*smoothstep(1.1,1.85,x)+.019*fbm(vec2(x*8.,7.),4);
}
vec3 coast(vec2 p,float aa,vec3 scene,float t){
    if(p.x<.25 || p.y>.63) return scene;
    float g=bank(p.x);
    float edge=smoothstep(.25,.55,p.x);
    float ground=g*edge;
    float grain=fbm(p*vec2(37.,88.),4);
    float spill=bell((p.x-.85)*5.);
    for(int j=0;j<2;j++){
        float layer=float(j);
        float cell=p.x*(19.+layer*8.)+layer*.36;
        float id=floor(cell);
        vec2 seed=hash22(vec2(id,layer+3.));
        float h=(.045+.207*seed.x*seed.x)*smoothstep(.43,.68,p.x)*(1.-.72*spill);
        float y=(p.y-ground-.015+.042*layer)/max(h,.001);
        float w=abs(fract(cell)-.5+.11*(seed.y-.5)+.04*y);
        float tips=fract(11.*y+seed.y+.16*sin(p.x*614.));
        float width=(1.-y)*(.36+.33*tips+.14*grain);
        float tree=soft((w-width)*.04,aa)*soft(y-1.,aa*7.)*smoothstep(.44,.5,p.x);
        scene=mix(scene,vec3(.002,.005,.009)*(1.42-layer)*(.83+.3*tips+grain*.52),tree);
    }
    float rocks=ground+.017*grain;
    vec3 stone=vec3(.002,.004,.007)*(.94+grain);
    float snow=smoothstep(.0,.023,p.y-rocks+.018+.022*grain);
    stone+=snow*(vec3(.022,.044,.064)+vec3(.12,.039,.009)*spill);
    scene=mix(scene,stone,soft(p.y-rocks,aa)*edge);

    // Timber fish house, gable at the near end. Perspective shear recedes to the right.
    vec2 q=p-vec2(.84,.083);
    if(abs(q.x)>.45 || q.y>.57) return scene;
    float end=q.x+.032;
    float u=max(0.,end);
    q.y=(q.y+.083)/(1.-.62*min(.29,u))-.083;
    float rise=q.y-.26;
    if(rise>0.){
        float drift=q.x-.054+.55*rise+.037*sin(rise*28.-t)*smoothstep(.0,.18,rise);
        float steam=bell(drift/(.013+.33*rise))*bell(rise/.127);
        steam*=.53+.68*fbm(vec2(drift*18.,rise*21.)+vec2(sin(t),cos(t)),4);
        scene=mix(scene,vec3(.124,.146,.183),.43*steam);
    }
    float roof=.221-.82*abs(q.x+.135);
    float wall=max(abs(q.x)-.238,max(-q.y,q.y-max(.137,roof)));
    float glow=0.;
    vec3 amber=vec3(1.,.29,.052);
    for(int j=0;j<7;j++){
        float x=q.x+.222-float(j)*.074;
        scene=mix(scene,vec3(.001,.0015,.003),boxMask(vec2(x,q.y+.024),vec2(.008,.035),aa));
    }
    float slat=q.x*64.;
    float seam=soft(fract(slat)-.18,aa*42.);
    float wear=fbm(q*vec2(101.,11.),3);
    vec3 paint=vec3(.103,.012,.006)*(.72+.38*wear-.29*seam+.2*hash12(vec2(floor(slat),4.)));
    if(end>0.) paint*=.48;
    paint*=.35+.65*smoothstep(.0,.037,max(.137,roof)-q.y);
    scene=mix(scene,paint,soft(wall,aa));
    vec3 trim=vec3(.098,.092,.076);
    scene=mix(scene,trim,boxMask(vec2(end,q.y-.066),vec2(.005,.066),aa));
    scene=mix(scene,trim*.48,boxMask(q,vec2(.244,.005),aa));
    // Chimney, sheet roof, fascia and a snow lip
    scene=mix(scene,vec3(.006,.009,.013),boxMask(q-vec2(.054,.219),vec2(.016,.042),aa));
    scene=mix(scene,vec3(.036,.046,.061),boxMask(q-vec2(.054,.26),vec2(.02,.005),aa));
    float cap=max(max(-.135-q.x,q.x-.258+.92*(q.y-.129)),max(q.y-.228,.129-q.y));
    cap=max(cap,roof-q.y);
    vec3 slate=vec3(.034,.059,.086)*(.96+.36*wear+.12*sin(142.*(q.x+q.y)));
    scene=mix(scene,slate,soft(cap,aa));
    scene=mix(scene,vec3(.004,.006,.01),boxMask(vec2(q.x-.106,q.y-.129),vec2(.154,.008),aa));
    scene=mix(scene,trim,soft(max(abs(q.x+.135)-.121,abs(q.y-roof)-.01),aa));
    scene=mix(scene,vec3(.153,.227,.29),soft(max(abs(q.x+.135)-.12,abs(q.y-roof-.011-.006*wear)-.005),aa));
    scene=mix(scene,vec3(.105,.16,.21),boxMask(vec2(q.x-.018,q.y-.228-.006*wear),vec2(.157,.005),aa));
    // Recessed doorway and lantern
    scene=mix(scene,trim*.62,boxMask(q-vec2(-.088,.05),vec2(.027,.05),aa));
    scene=mix(scene,vec3(.008,.005,.004),boxMask(q-vec2(-.088,.048),vec2(.022,.047),aa));
    float lamp=length(q-vec2(-.088,.112));
    scene+=amber*(6.*bell(lamp*165.)+.44*bell(lamp*32.));
    for(int j=0;j<4;j++){
        vec2 w=q-vec2(-.177,.065);
        if(j>0) w=q-vec2(.014+.083*float(j-1),.068);
        float b=max(abs(w.x)-.021,abs(w.y)-.027);
        scene=mix(scene,trim,soft(b-.006,aa));
        float pane=soft(b,aa)*(1.-.78*soft(min(abs(w.x),abs(w.y-.004))-.0026,aa));
        float lit=j==2?.19:1.;
        scene+=amber*lit*pane*(1.57+8.*w.y+.25*wear);
        glow+=lit*(.21*bell(length(w)*24.)+.036*bell(length(w)*9.));
    }
    // Snow settled on the steps, with a warm pool under the porch light.
    for(int j=0;j<4;j++){
        float k=float(j);
        vec2 stair=q-vec2(-.088-k*.007,-.006-k*.011);
        scene=mix(scene,vec3(.027,.012,.008),boxMask(stair,vec2(.043,.006),aa));
        scene=mix(scene,vec3(.21,.115,.067)*exp(-.49*k),boxMask(stair-vec2(0.,.005),vec2(.044,.002),aa));
    }
    return scene+amber*glow;
}
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    uv.y+=HORIZON;
    float shift=interleavedGradientNoise(floor(fragCoord));
    if(DEBUG_MODE==6) shift=.5;
    float t=6.2831853*fract(iTime/3.);
    vec2 p=vec2(uv.x,abs(uv.y));
    float water=1.-step(0.,uv.y);
    float aa=1.17/iResolution.y;
    if(uv.y<0.){
        vec2 q=vec2(p.x*7.,86.*log(.32+p.y));
        float wave=fbm(q+vec2(.36*cos(t),.52*sin(t)),3)+.25*sin(q.y*2.+t+4.*sin(q.x));
        p.y=abs(p.y+(.009+.157*p.y)*wave);
        p.x+=wave*.014;
        aa+=.005;
    }
    vec3 c=heavens(p,t,shift,water);
    if(p.y<.76){
        vec3 terrain=vec3(0.);
        for(int k=0;k<4;k++){
            vec2 offset=vec2(.25,.75);
            if(k==1) offset=vec2(-.75,.25);
            if(k==2) offset=vec2(-.25,-.75);
            if(k==3) offset=vec2(.75,-.25);
            terrain+=mountains(p+offset*(1.+water*3.)/iResolution.y,c,water);
        }
        c=terrain*.25;
    }
    c=coast(p,aa,c,t);
    if(uv.y<0.) c=c*.41+vec3(.0007,.002,.003);
    c*=1.63*exp(-.18*dot(uv,uv));
    vec3 rgb=linearToSrgb(tonemapAgX(c));
    if(DEBUG_MODE==5) rgb=vec3(shift);
    fragColor=vec4(rgb,1.);
}
