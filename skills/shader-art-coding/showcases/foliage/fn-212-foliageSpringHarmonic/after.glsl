// The last drop • wild barley at sunrise
// @render time=1.2
const float lean = .342;
const float gustScale = .059;
const float exposure = 1.24;

float wind(float a){
    return gustScale*(foliageSpringHarmonic(a,1.)+.29*foliageSpringHarmonic(a,3.)+.15*foliageSpringHarmonic(a,4.));
}

// Defocused stalks at different depths, wet highlights spread over aperture discs.
vec3 meadow(vec2 p,float a){
    vec2 light=p-vec2(-1.25,.86);
    float sun=exp(-1.15*dot(light,light));
    float f=valueNoise(p*2.1)+.34*valueNoise(p*4.);
    vec3 c=vec3(.001,.006,.009)+vec3(.013,.046,.045)*f*f;
    c+=sun*vec3(1.4,.56,.115)*(.18+f);
    for(int i=0;i<19;i++){
        vec2 h=hash22(vec2(i,71));
        float width=.04+.18*h.y;
        float x=p.x-4.6*(h.x-.5)+(.9*h.y-.56)*p.y+.055*sin(a-4.*h.x)*(1.+p.y);
        float v=exp(-x*x/(width*width))*(1.-smoothstep(-.9,1.3,p.y));
        c=mix(c,vec3(.006,.023,.014)+sun*vec3(.61,.35,.045),v*.83);
    }
    // Soft silhouettes of two nearby seed heads beyond the focal plane.
    for(int k=0;k<2;k++){
        float signX=k==0?1.:-1.;
        vec2 r=rot2(signX*.34+.035*sin(a+signX))*(p-vec2(-1.44*signX,-.28));
        float veil=0.;
        for(int j=0;j<11;j++){
            float t=float(j);
            float side=j%2==0?1.:-1.;
            vec2 l=rot2(side*.42)*(r-vec2(.054*side,.083*t-.36));
            l*=vec2(8.,4.5);
            veil+=exp(-dot(l,l));
        }
        veil+=exp(-r.x*r.x*115.)*(1.-smoothstep(-.5,.0,r.y));
        c=mix(c,vec3(.034,.064,.025)+sun*vec3(.46,.19,.04),.72*(1.-exp(-.65*veil)));
    }
    for(int i=0;i<75;i++){
        vec2 h=hash22(vec2(i,12));
        vec2 q=p-(h-.5)*vec2(4.1,2.5);
        q.x+=.047*sin(a-4.*h.x);
        float k=hash12(vec2(i,81));
        float r=.023+.15*k;
        float d=length(q);
        float blur=.01+.06*hash12(vec2(i,91));
        c+=(.014+sun*1.5)*vec3(1.,.71,.33)*(1.-smoothstep(r-blur,r+blur,d))*(.24+.76*k);
    }
    return c;
}

// Pinned rain bead. Upper reflection, inverted transmitted landscape and
// a narrow concentration of the key on the far side.
vec3 bead(vec3 c,vec2 v,float aa){
    float d=length(v);
    if(d>1.+aa)return c;
    float nz=sqrt(max(0.,1.-d*d));
    float fres=.022+.978*pow(1.-nz,5.);
    vec2 ray=-v*(1.3+1.4*(1.-nz));
    float sky=smoothstep(-.08,.11,ray.y-.19*sin(5.*ray.x)-.15*valueNoise(9.*ray));
    sky*=.45+.75*valueNoise(5.*ray);
    vec3 glass=mix(vec3(.006,.019,.012),vec3(.22,.36,.28),sky);
    glass+=vec3(4.,2.,.52)*exp(-6.*dot(ray-vec2(-.83,.77),ray-vec2(-.83,.77)));
    glass*=.09+smoothstep(.03,.71,nz);
    glass=mix(glass,vec3(.32,.54,.48),fres);
    vec2 gl=v-vec2(-.46,.56);
    glass+=vec3(14.,11.,7.)*(exp(-140.*dot(gl,gl))+.05*exp(-22.*dot(gl,gl)));
    glass+=vec3(2.5,1.75,.62)*exp(-70.*abs(d-.84))*smoothstep(.4,.85,v.x*.63-v.y*.77);
    return mix(c,glass,1.-smoothstep(1.-aa,1.+aa,d));
}

void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float a=TAU*mod(iTime,3.)/3.;
    float scale=.94;
    float px=2./(scale*iResolution.y);
    vec3 c=meadow(uv,a);
    vec2 p=rot2(-lean)*(uv+vec2(.035,.097))/scale;
    float b=wind(a);
    p.y-=(p.x+2.)*(p.x+2.)*.24*b-.052*p.x*p.x;
    float rad=.037-.015*p.x;
    float y=p.y/max(.01,rad);
    float grain=valueNoise(vec2(p.x*7.,y*10.));
    vec3 stem=vec3(.12,.18,.022)*(.053+.9*exp(-4.*abs(y-.59))+.18*grain);
    stem+=vec3(1.,.62,.105)*smoothstep(.76,1.,y);
    stem*=.25+.75*(1.-smoothstep(-1.13,-.93,p.x));
    c=mix(c,stem,(1.-smoothstep(-px,px,abs(p.y)-rad))*(1.-smoothstep(.47,.54,p.x)));
    for(int row=0;row<3;row++){
        for(int j=17;j>=0;j--){
            float id=float(j);
            vec2 h=hash22(vec2(id+3.,float(row)+7.));
            float side=(j%2==0)?1.:-1.;
            float root=-.91+.08*id+.043*h.x-.045*float(row);
            float size=1.04-.24*smoothstep(.16,.55,root);
            float angle=side*(.39+.31*h.x-.213*float(row)+.28*b);
            vec2 base=vec2(root,.018*side);
            vec2 q=rot2(-angle)*(p-base)/size;
            float len=.37+.13*h.y;
            float t=q.x/len;
            float s=max(0.,q.x-len);
            float flutter=wind(a-.32-h.y*.18);
            q.y+=side*(.038*t*(t-1.)+s*s*(.15+flutter)+.004*sin(8.*t)*h.x);
            float w=.074*pow(max(0.,sin(PI*clamp(t,0.,1.))),.73)*(1.28-.65*t)*(.8+.35*h.x);
            float reach=.44+.29*h.x;
            float awn=.0042*smoothstep(.65,.96,t)*(1.-smoothstep(.08,reach,s));
            float dist=max(abs(q.y)-max(w,awn),max(-q.x,s-reach))*size;
            if(row==1 && j==1){
                vec2 anchor=base+size*rot2(angle)*vec2(.44*len,-.074*(.8+.35*h.x)+.009);
                vec2 v=rot2(lean)*(p-anchor);
                v+=vec2(.085*flutter,.074);
                v.x*=1.+.23*smoothstep(.0,.085,v.y);
                c=bead(c,v/vec2(.075,.085),px/.08);
            }
            if(dist>.105) continue;
            // Directional penumbra, bounded to each overlying hull.
            float shade=exp(-max(0.,dist+.012-.009*q.y/max(.1,abs(q.y)))*39.)*(1.-smoothstep(.54,1.04,t));
            c*=1.-.88*shade;
            float aa=px*.78+.0012*float(2-row);
            if(dist>aa) continue;
            float z=clamp(q.y/max(.001,w),-1.,1.);
            float shell=sqrt(max(0.,1.-z*z));
            float seed=39.*h.x;
            float fiber=valueNoise(vec2(t*3.+seed,q.y*244.+seed+1.1*t));
            float cells=valueNoise(vec2(t*43.,q.y*133.)+seed);
            float rib=z+.07*sin(5.*t+seed)+.039*fiber;
            float seam=exp(-17.*abs(rib-.23*side));
            float nl=clamp(.24+.7*z+.21*shell+.23*fiber-.46*seam,.0,1.);
            float tip=smoothstep(.45,.97,t+.11*fiber);
            vec3 pigment=mix(vec3(.115,.21,.018),vec3(.52,.42,.025),h.y);
            pigment=mix(pigment,vec3(.79,.23,.024),tip);
            float wax=exp(-25.*abs(rib-.52))*(.13+.67*fiber);
            float through=pow(abs(z),4.)*(.27+.73*smoothstep(-.4,.5,z));
            vec3 husk=pigment*(.055+nl*nl*1.32)*(.47+.78*fiber+.35*cells);
            husk+=vec3(.46,.59,.35)*wax+vec3(2.2,1.14,.13)*through;
            husk*=(.075+smoothstep(.01,.8,t))*(.74+.48*h.x);
            vec3 bristle=mix(vec3(.16,.055,.008),vec3(2.1,1.34,.29),clamp(.16+.48*h.y+.34*q.y/.005,.03,1.));
            bristle*=.28+.86*smoothstep(.0,.32,s)+.26*fiber;
            husk=mix(husk,bristle,smoothstep(.89,1.,t));

            float coverage=1.-smoothstep(-aa,aa,dist);
            // Subtract the opposite edge for subpixel fibers.
            coverage-=1.-smoothstep(-aa,aa,(abs(q.y)+max(w,awn))*size);
            coverage=max(0.,coverage);
            // Serrated margins catch the sun on the upper edge.
            float teeth=valueNoise(vec2(seed,t*64.));
            husk+=vec3(.91,.58,.22)*teeth*smoothstep(.78,1.,z)*(1.-tip);
            c=mix(c,husk,coverage);
            if(row==2 && (j==5 || j==12 || j==13)){
                vec2 v=rot2(angle+lean)*(q-vec2(.55*len,.028));
                float r=.009+.012*h.y;
                c*=1.-.53*exp(-2.4*dot(v/r-vec2(.32,-.61),v/r-vec2(.32,-.61)));
                c=bead(c,v/r,px/r);
            }
        }
    }
    c*=1.-.14*dot(uv,uv);
    fragColor=vec4(linearToSrgb(tonemapAgX(c*exposure)),1.);
}
