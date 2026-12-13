// A plan view of open meadow, oak groves and alder along a stream.
// @render time=1.0
// @variant DEBUG_MODE=3
// @variant DEBUG_MODE=5
#define DEBUG_MODE 0
const float CLEARING = 0.7;
const float BANK_WIDTH = 1.5;

// Along-channel coordinates keep both banks and the current on the same bends.
float channel(vec2 p) {
    return p.x - (1.1*sin(.52*p.y) + .32*sin(1.47*p.y+.5)
        + .16*(valueNoise(p.yy*vec2(1.7,.6))-.5));
}
float bankDistance(vec2 p) { return abs(channel(p)); }
float widthAt(vec2 p) { return .41 + .32*valueNoise(p*1.4) + .09*(valueNoise(p*8.)-.5); }
float dampGround(vec2 p) {
    return 1.0-smoothstep(.46,.46+max(.001,BANK_WIDTH),bankDistance(p));
}
float gust(vec2 p) {
    return sin(3.*p.x+1.7*p.y-2.1*iTime)+.36*sin(6.1*p.y-4.*iTime);
}
const vec2 sun = vec2(-.772,.636);

// A whorl of leaders with unequal spread and vigour. Keep the slope of
// the winning branch to shade its outer sprays independently.
vec3 whorl(vec2 q, vec3 r, float alder) {
    vec3 cap=vec3(.97-dot(q,q)*2.,4.*q);
    vec2 dir=vec2(cos(TAU*r.y),sin(TAU*r.y));
    for(int k=0;k<10;k++) {
        dir=mat2(-.737,.676,-.676,-.737)*dir;
        vec3 b=hash33(vec3(r.xy*41.,float(k)+.3));
        vec2 v=q-dir*(.25+.49*b.y);
        float curve=mix(2.3,5.9,b.x)+alder;
        float h=.83+.32*b.z-.48*b.y-dot(v,v)*curve;
        if(h>cap.x) cap=vec3(h,2.*curve*v);
    }
    return cap;
}

// Scale the derivative contribution with the footprint to keep the
// smallest twigs from sparkling as the wind moves them across a pixel.
vec3 twig(vec2 u,float freq,float amplitude,float footprint) {
    vec3 n=valueNoiseD(u*freq);
    n.x-=.5;
    return n*amplitude*vec3(1.,vec2(freq))*(1.-smoothstep(.45,1.6,freq*footprint));
}

void stand(vec2 p, vec2 root, float px, out float cover, out float shade,
           out vec3 crown, out float alpha) {
    cover=0.; shade=0.; alpha=0.; crown=vec3(0.);
    float top=-5.;
    vec2 wind=vec2(.019,.008)*gust(p);
    for(int y=-2;y<=2;y++) for(int x=-2;x<=2;x++) {
        vec2 id=floor(p*.5)+vec2(x,y);
        vec3 seed=hash32(id);
        vec2 founder=2.*(id+.2+.6*seed.xy);
        if(distance(p,founder)>3.97) continue;
        float wet=dampGround(founder);
        float alder=step(seed.z,wet);
        float site=valueNoise(founder*.26);
        if(hash12(id+91.)>max(wet,smoothstep(.10,.66,site))) continue;
        for(int j=0;j<3;j++){
            vec3 r=hash33(vec3(id,float(j)));
            vec2 centre=founder;
            float radius=mix(.64,1.09,r.z);
            if(j>0){
                float angle=TAU*r.x;
                centre+=mix(.58,1.22,r.y)*vec2(cos(angle),sin(angle));
                radius*=.68;
            }
            if(bankDistance(centre)<widthAt(centre)+.055 || distance(centre,vec2(-2.5,0))<CLEARING) continue;
            vec2 q=(p-centre-wind*(.5+r.x))/radius;
            cover=max(cover,1.-smoothstep(.70,1.42,distance(root,centre)/radius));
            vec2 s=q+sun*1.59;
            if(dot(s,s)<1.9) {
                float sc=length(s)+.32*(valueNoise(s*4.+r.xy*23.)-.5)+.15*(valueNoise(s*19.)-.5);
                shade=max(shade,1.-smoothstep(.64,1.16,sc));
            }
            float d=length(q);
            shade=max(shade,.76*(1.-smoothstep(.43,1.29,d)));
            shade=max(shade,.65*(1.-smoothstep(.42,.85,length(q+sun*.72))));
            if(d>1.42) continue;
            vec2 u=q+r.xy*23.;
            float footprint=px/radius;
            vec3 n=twig(u,5.,.35,footprint)+twig(u,11.,.21,footprint)
                  +twig(u,24.,.123,footprint)+twig(u,53.,.067,footprint);
            vec3 cap=whorl(q,r,alder);
            float h=cap.x+n.x*1.52;
            float a=smoothstep(-footprint*3.,footprint*3.,h);
            alpha=max(alpha,a);
            float height=radius*(h+1.)+a;
            if(a<=0. || height<=top) continue;
            top=height;
            vec3 N=normalize(vec3(cap.yz-n.yz*.56,1.75));
            float lit=max(0.,dot(N,vec3(sun,.43)));
            float side=smoothstep(-.39,.61,dot(q,sun)+n.x+.12+.22*cap.x);
            float sky=.38+.62*smoothstep(-.12,.95,h);
            vec3 leaf=mix(vec3(.135,.19,.037),vec3(.042,.134,.076),alder);
            float russet=smoothstep(.61,.99,r.y)*(1.-.72*alder);
            leaf=mix(leaf,vec3(.44,.137,.027),russet);
            leaf*=mix(vec3(.69,.83,.91),vec3(1.26,1.12,.81),r.x);
            float clump=.86+1.43*n.x+.29*(valueNoise(u*35.)-.5);
            crown=leaf*clump*(vec3(.083,.171,.29)*sky+
                side*(.18+lit*1.61)*vec3(1.73,1.12,.57));
        }
    }
}

// Rounded cobbles on exposed bars and through shallow water.
vec3 gravel(vec2 p) {
    vec2 u=p*13.+.46*valueNoiseD(p*4.).yz;
    float best=10.;
    vec3 rock=vec3(0.);
    for(int i=-1;i<=1;i++) for(int j=-1;j<=1;j++) {
        vec2 id=floor(u)+vec2(i,j);
        vec3 r=hash32(id);
        vec2 v=(u-id-.14-.72*r.xy)*vec2(.94,1.17);
        float d=length(v)/(.19+.55*r.z);
        if(d>best) continue;
        best=d;
        rock=mix(vec3(.14,.124,.093),vec3(.41,.37,.28),r.x)
            *(.25+max(0.,dot(v,sun)*1.6+.52-.5*d*d));
    }
    return mix(rock,vec3(.094,.076,.054)*(.52+valueNoise(p*48.)),smoothstep(.68,1.05,best));
}

vec3 creek(vec2 p,float bank,float shade) {
    float x=channel(p);
    // Locate an isolated erratic on a riffle. Its downstream wake
    // widens with distance and remains anchored while froth advects.
    float row=floor((p.y+.3)/1.55);
    vec3 seed=hash32(vec2(row,7.3));
    vec2 centre=vec2((seed.x-.5)*.71,(row+.18+.27*seed.z)*1.55-.3);
    vec2 v=vec2(x,p.y)-centre;
    float size=.037+.15*seed.y;
    float exposed=smoothstep(.18,.45,seed.z);
    float plume=exposed*exposed*exposed*smoothstep(-.01,.11,v.y)*(1.-smoothstep(.21,.83,v.y));
    float lane=abs(v.x)-size*.8-.14*v.y;
    float wake=plume*exp(-abs(lane)*22.);
    vec2 flow=vec2(x-.039*plume*sin(v.y*22.-iTime*6.),p.y-.64*iTime);
    vec3 waves=valueNoiseD(flow*vec2(19,5))+.45*valueNoiseD(flow*vec2(39,13)+4.);
    vec3 stones=gravel(p+.007*waves.yz*smoothstep(0.,.16,bank));
    float depth=smoothstep(-.08,.48,bank+.23*(valueNoise(p*3.)-.5));
    vec3 water=mix(stones*vec3(.51,.61,.65),vec3(.006,.066,.069),depth);
    water+=vec3(.086,.182,.242)*(.11+.28*waves.x);
    float glint=smoothstep(1.06,1.97,waves.z+.44*wake);
    water+=vec3(1.,.92,.71)*glint*(.23+wake);
    float foam=valueNoise(flow*vec2(48,18)+waves.xy*.27);
    water+=vec3(.68,.78,.73)*wake*smoothstep(.27,.88,foam);
    vec2 rock=p-vec2(centre.x-channel(vec2(0.,centre.y)),centre.y);
    vec3 cut=valueNoiseD(p*16.);
    vec2 facet=rot2(4.*seed.y)*rock/size;
    float dist=max(length(facet*vec2(.91,1.24)),1.28*abs(facet.y+.39*facet.x))
               +.43*(cut.x-.5);
    float face=max(0.,dot(rock/size-.34*cut.yz,sun)+.47);
    face*=.65+.7*valueNoise(p*51.);
    water+=vec3(.42,.49,.43)*exp(-abs(dist-1.09)*8.)*exposed*foam;
    water*=mix(1.,.34+.66*smoothstep(.8,1.48,length((rock+.052*sun)/size)),exposed);
    water=mix(water,vec3(.37,.317,.231)*(.16+face)*smoothstep(1.,1.45,2.-dist),
              exposed*(1.-smoothstep(.83,1.03,dist)));
    return mix(stones,water,smoothstep(-.015,.015,bank))*
        mix(vec3(1.1,.96,.82),vec3(.12,.23,.27),shade);
}

vec3 woodland(vec2 fragCoord) {
    float px=7.4/iResolution.y;
    vec2 p=rot2(.58)*(fragCoord-.5*iResolution.xy)*px;
    vec2 id=floor(p*4.);
    vec3 seed=hash32(id);
    vec2 root=(id+.26+.48*seed.xy)/4.;
    float cover,shade,alpha;
    vec3 crown;
    stand(p,root,px*.72,cover,shade,crown,alpha);
    float wet=dampGround(root);
    float fern=cover*wet;
    float shrub=4.*cover*(1.-cover)*(1.-.5*wet);
    float flowers=(1.-cover)*(1.-wet);
    float bank=widthAt(p)-bankDistance(p)+.09*(valueNoise(p*26.)-.5);
    float water=smoothstep(-px,px,bank);
    vec2 g=p-vec2(.012,.005)*gust(p);
    float hay=valueNoise(p*1.1)*.6+.27*valueNoise(p*4.)+.13*valueNoise(p*12.);
    float grass=valueNoise(g*vec2(36,82))+.52*valueNoise(g*22.);
    vec3 col=mix(vec3(.102,.146,.043),vec3(.59,.38,.109),smoothstep(.19,.79,hay));
    col=mix(col,vec3(.077,.159,.048),dampGround(p)*.88);
    col*=.36+.81*grass;
    // Grass leans in travelling bands. Lighter seed heads follow the gust.
    float streak=valueNoise(rot2(.71)*g*vec2(14,65));
    col*=.78+.32*streak+.11*gust(p);
    vec2 blade=rot2(seed.y*TAU)*(p-root-.007*gust(root));
    if(bankDistance(root)>widthAt(root)+.045) {
        float f=min(length(blade*vec2(.61,2.)),length(blade*vec2(2.,.61)));
        if(seed.z<fern) col=mix(col,vec3(.174,.35,.052),1.-smoothstep(.034,.055,f));
        else if(seed.z<fern+shrub) {
            vec2 bush=(p-root)/(.029+.031*seed.y);
            float rim=length(bush)+.57*(grass-.7);
            col*=.44+.56*smoothstep(.74,1.43,length(bush+sun*.45));
            col=mix(col,vec3(.102,.142,.019)*grass*(.76+.65*dot(bush,sun)),
                    1.-smoothstep(.67,1.08,rim));
        }
        else if(seed.z>1.-.36*flowers) col+=vec3(.93,.69,.27)*(1.-smoothstep(.003,.023,length(blade)));
    }
    col*=mix(vec3(1.29,1.,.72),vec3(.074,.13,.23),shade);
    if(bank>-.46) {
        float bar=.076+.245*smoothstep(.23,.86,valueNoise(1.46*p+5.));
        col=mix(col,creek(p,bank,shade),smoothstep(-bar-.049,-bar+.113,bank+.106*(grass-.68)));
    }
    col=mix(col,crown,alpha);
    col*=max(.42,1.22-.49*dot(p,p)/54.);
    col=col/(1.+.45*col);
#if DEBUG_MODE == 3
    col=vec3(fern,shrub,flowers)*(1.-water);
#elif DEBUG_MODE == 5
    col=vec3(cover,wet,alpha);
#endif
    return max(col,vec3(0.));
}

void mainImage(out vec4 fragColor,in vec2 fragCoord) {
    // Rotated four-sample pattern integrates the bright edges of sprays and foam.
    vec3 result=vec3(0.);
    vec2 offset=vec2(.125,.375);
    for(int i=0;i<4;i++) {
        result+=.25*woodland(fragCoord+offset);
        offset=vec2(-offset.y,offset.x);
    }
    fragColor=vec4(linearToSrgb(result),1.);
}
