// Argus | A breeze lifts a single ocellus into the light.
// @render time=1.2
const float sway=.036;
const float exposure=1.25;
const float tauF=6.2831853;
const int samples=2; // per axis
float bell(float x){return exp(-x*x);}

// Soft circles of confusion from sunlit leaves behind the train.
vec3 grove(vec2 p,float a){
    vec3 c=vec3(.001,.005,.008);
    for(int i=0;i<38;i++){
        vec4 r=uintToUnit(pcg4d(uvec4(i,18,123,4)));
        vec2 q=vec2(3.9,2.4)*(r.xy-.5)+.026*sin(a+r.zw*6.);
        float d=length(p-q)/(.055+.35*r.z);
        c+=mix(vec3(.012,.085,.067),vec3(.26,.145,.036),r.w*r.w)
          *(.12+.88*smoothstep(.0,1.8,-q.x+.6*q.y))*r.w
          *(.4*bell(d)+.45*(1.-smoothstep(.55,1.34,d)));
    }
    // Out-of-focus bronze edges on a second, more distant plume.
    float arch=p.x+.43*p.y+.29*p.y*p.y+.018*sin(a+.4);
    for(int j=0;j<16;j++){
        vec4 k=uintToUnit(pcg4d(uvec4(j,12,133,29)));
        float d=arch-(1.34+k.x*.95)-.18*p.y*k.y;
        c+=vec3(.021,.034,.023)*bell(d/(.044+.071*k.z))*k.w*bell((p.y+.48)/.74);
    }
    return c;
}

// Structural colour zones follow the notched eye, independently of the comb.
vec3 eye(float b,float y,float tilt,float fleck){
    float v=y-.055;
    float r=length(vec2(b/(.70-.09*v),v/.855))+.019*fleck;
    float heart=length(vec2(b/.71,(v-.04)/.77))
        +.18*bell(b/.083)*smoothstep(-.04,.16,-v);
    vec3 c=mix(vec3(.003,.002,.016),vec3(.008,.003,.033),tilt);
    c=mix(c,vec3(.022,.035,.32),smoothstep(.305,.328,heart+.024*fleck));
    c=mix(c,mix(vec3(.008,.15,.62),vec3(.004,.39,.93),tilt),smoothstep(.34,.49,heart));
    c=mix(c,vec3(.008,.55,.50),smoothstep(.49,.65,r));
    c=mix(c,vec3(.004,.038,.026),smoothstep(.588,.62,r));
    c=mix(c,mix(vec3(.48,.108,.026),vec3(.78,.38,.075),tilt),smoothstep(.625,.665,r));
    c=mix(c,vec3(.71,.51,.105),smoothstep(.72,.88,r));
    c=mix(c,vec3(.085,.19,.027),smoothstep(.865,.94,r));
    c=mix(c,mix(vec3(.008,.095,.078),vec3(.047,.32,.125),tilt),smoothstep(.935,1.04,r));
    return c;
}

vec3 plume(vec2 p,vec3 col,float a,float px){
    float y=p.y, x=abs(p.x);
    float side=p.x<0.?-1.:1.;
    float gust=sin(a-1.6*y);
    float curl=max(y,0.);
    float soft=px*.65+.005*smoothstep(.6,1.56,length(vec2(x,y*.75)));
    float incidence=1.18*sin(a+.5)+3.42*p.x+.92*y;
    // Back to front. Each seed persists from the quill to the wispy tip.
    for(int i=182;i>=1;i--){
        float t=float(i)/71.;
        vec4 h=uintToUnit(pcg4d(uvec4(i,side<0.?1:2,19,7)));
        float spread=smoothstep(.78,1.34,t);
        float root=.025-1.37*t-.042*sin(12.*t+side);
        float u=y-root;
        float tip=1.01+.24*t+.31*(h.x-.5)-spread*(.71+.63*h.x);
        if(u<0. || y>tip+.02) continue;
        float grow=1.-exp(-1.95*u);
        float wave=sin(t*21.+side+1.7*y+.34*gust);
        float b=t*.73*grow*(1.-.27*curl*curl);
        b+=grow*(.009*wave+.004*sin(t*46.+3.*y)+.004*(h.y-.5));
        b+=spread*grow*(.069*wave+.21*(h.y-.5)+.06*gust*t+.14*y+.032*sin(5.*y+t*38.+gust));
        b+=.009*u*sin(t*9.+side+a)*t;
        float dx=x-b;
        if(abs(dx)>.10) continue;

        float taper=smoothstep(.0,.39,tip-y);
        float split=smoothstep(.64,1.16,t)*grow;
        dx+=split*(.006*sin(23.*y+h.w*45.)+.013*sin(11.*y+h.x*36.+gust));
        taper*=1.-split*.35*valueNoise(vec2(21.*y,36.*h.w));
        float w=(.012+.004*h.z)*mix(1.,.245,spread)*(.52+.48*grow)*taper;
        float blur=soft*(1.+1.5*t*(1.-grow))+.006*spread*h.z;
        float coverage=min(1.,w/blur)*(1.-smoothstep(abs(w-blur),w+blur+.00001,abs(dx)));
        if(coverage<.0001) continue;

        // Paired barbules angle away from the rib. Attenuate subpixel grooves.
        float along=y-abs(dx)*.68+.45*dx*(1.-grow);
        float s=along*(65.+17.*h.z)+h.x*37.;
        float resolve=bell(blur*215.);
        float tooth=cos(tauF*s);
        float flash=valueNoise(vec2(s*1.7,float(i)*4.));
        float local=incidence+.31*wave+.83*(h.w-.5)+.29*sin(9.*y+12.*t);
        float tilt=.5+.5*cos(local);
        float glint=bell(local/.63)+.47*bell((local+2.6)/.39);
        float edge=dx/(w+blur);
        float rib=bell((dx+.002)/(.0016+blur))*.003/(.002+blur);
        vec3 pigment=eye(mix(b,x,.65),y,tilt,h.y-.5+(flash-.5)*.54);
        float light=(.11+.37*tilt+1.94*glint)*(.54+.77*h.z);
        vec3 lit=pigment*light*(1.-.57*edge*edge);
        float seam=bell((abs(dx)-.77*w)/(.0017+blur));
        lit*=1.-.41*seam*resolve;
        lit*=1.+resolve*(.43*tooth+1.12*(flash-.5));
        lit+=rib*(.09+.91*glint)*(.037+pigment)*(.48+.7*flash);
        lit+=vec3(.7,.88,.8)*(.003+.094*glint)*resolve*pow(flash,7.);
        lit+=vec3(.86,.48,.105)*spread*bell((local+3.2)/.6)*(.28+rib);
        col=mix(col,lit,coverage);
    }
    float width=.014*max(.0,.035-y);
    float z=p.x/max(.001,width);
    float base=smoothstep(.0,.16,-y)*min(1.,width/soft);
    col*=1.-base*.72*bell((p.x-.75*width)/(.004+1.45*width));
    float grain=valueNoise(vec2(z*8.,y*15.));
    vec3 quill=mix(vec3(.033,.012,.004),vec3(.69,.38,.092),bell((z+.37)*1.75));
    quill=quill*(.68+.55*grain)+vec3(.5,.42,.24)*bell((z+.52)*7.);
    return mix(col,quill,base*(1.-smoothstep(width-soft,width+soft,x)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float a=tauF*fract(iTime/3.);
    float rot=.99+sway*sin(a);
    vec2 p=mat2(cos(rot),sin(rot),-sin(rot),cos(rot))*(uv-vec2(.24,-.066))*1.12;
    p.x+=.054*p.y*p.y+sway*sin(a-1.8*p.y);
    vec3 bg=grove(uv,a);
    vec3 c=vec3(0.);
    float px=2.24/iResolution.y;
    for(int j=0;j<samples;j++) for(int k=0;k<samples;k++){
        vec2 offset=(vec2(j,k)+.5)/float(samples)-.5;
        c+=plume(p+px*offset,bg,a,px*.77);
    }
    c/=float(samples*samples);
    c*=exposure*exp(-.35*dot(uv,uv));
    fragColor=vec4(linearToSrgb(c/(.79+c)),1.);
}
