// Argus | single-pass structural color study
// @render time=0.4
const float HISTORY = 0.16;
const float GAMMA = 1.1;
float bell(float x) { return exp(-x*x); }
float ramp(float v, float x) {return smoothstep(v-.015,v+.015,x);}

vec3 forest(vec2 p) {
    vec3 c = vec3(.009,.033,.034)*(.65+.42*sin(3.*p.x+2.*p.y));
    float sky=bell(length((p-vec2(-.94,.86))*vec2(.87,1.46)));
    c+=sky*vec3(.118,.32,.31);
    c+=vec3(.016,.083,.071)*bell(p.x-1.4+.62*p.y);
    c*=.76+.14*cos(p.x*8.-3.*p.y)+.09*sin(13.*p.x+6.*p.y);
    for(int i=0;i<47;i++){
        vec2 k = hash22(vec2(i,23));
        float d = length(p-(k-.5)*vec2(4.,2.5));
        float r = .045+.22*hash12(k*100.);
        c+=mix(vec3(.04,.16,.10),vec3(.42,.31,.12),k.y)
            *(1.-smoothstep(.65*r,1.35*r,d))*k.y*k.y;
    }
    return c;
}
// Confocal curves. Each barb leaves the rachis at a different height.
vec3 feather(vec2 uv, float t, vec3 bg) {
    vec2 p=uv-vec2(.203,-.038);
    float a=.365+.036*sin(t);
    p=mat2(sin(a),cos(a),-cos(a),sin(a))*p*1.17;
    p.x+=.055*sin(t-1.5*p.y)+.044*sin(3.3*p.y);
    float x=abs(p.x), y=p.y;
    float z=y+.34;
    float radial=length(vec2(x,z));
    float q=z>0. ? x/sqrt(max(radial+z,.00001)) : sqrt(radial-z);
    float s=sqrt(max(radial+z,0.));
    float freeTip=smoothstep(.69,1.13,q);
    // Irregular bundles part towards the free margins.
    float v=68.*q+smoothstep(.0,.12,q)*(.39*sin(23.*q+6.*s)+.12*sin(79.*q-9.*s)
          +.051*sin(153.*q+13.*s)+.074*sin(34.*s+17.*q))
          +freeTip*(1.18*sin(11.*q+7.*s+t)+.43*cos(21.*q-6.*s-t));
    float id=floor(v);
    vec2 seed=hash22(vec2(id,sign(p.x)));
    float u=id/68.;
    float crown=sqrt(max(.01,.68-u*u+2.*sqrt(max(.0,.87-.68*u*u))));
    float fringe=.47+.18*sin(18.*u)+.39*seed.y;
    float end=mix(crown,fringe,smoothstep(.75,1.18,u))+.119*seed.x+.032*sin(24.*u);
    float tip=s/end;
    float f=fract(v)-.5+.085*(seed.x-.5)+.033*sin(19.*s+29.*seed.y);
    float w=(1.-smoothstep(.83,1.02,tip))*(1.-(.43+.48*seed.y)*freeTip);
    float coverage=(1.-smoothstep(.42*w,.58*w+.001,abs(f)))*smoothstep(.0,.1,w);
    coverage*=1.-.36*smoothstep(.19,.48,abs(f))*sin(451.*s+seed.x*45.-9.*abs(f))*sin(201.*s);
    coverage=min(coverage,1.);
    float split=smoothstep(.35,.69,q)*smoothstep(.25,.95,tip);
    coverage*=1.-split*.85*smoothstep(.77,.98,seed.x);
    float jitter=.036*(seed.x-.5)+.009*sin(33.*s+23.*seed.y);
    float r=length(vec2(x*1.24,y+.05))+jitter;
    float h=length(vec2(x*1.14,y-.04-.13*bell(x/.115)))+jitter*.57;
    float tilt=p.x+.23*sin(t)+.16*y+.12*sin(5.*y+2.*p.x)+.1*(seed.y-.5);
    float flash=bell((tilt+.265)/.209)+.47*bell((tilt-.39)/.135);
    vec3 ink=vec3(.004,.003,.022);
    vec3 azure=mix(vec3(.022,.032,.38),vec3(.003,.49,.85),flash);
    vec3 c=mix(ink,azure,ramp(.253,h));
    c=mix(c,vec3(.005,.48,.368),ramp(.407,r));
    c=mix(c,vec3(.14,.028,.009),ramp(.474,r));
    c=mix(c,mix(vec3(.31,.078,.013),vec3(.91,.54,.065),flash),ramp(.50,r));
    c=mix(c,vec3(.11,.26,.019),ramp(.656,r));
    c=mix(c,mix(vec3(.003,.061,.043),vec3(.035,.36,.21),flash),ramp(.703,r));
    c=mix(c,vec3(.22,.105,.024),ramp(.846,r+.04*sin(id)));
    // Skew rows of tiny plates either side of a rounded central rib.
    float tooth=sin((307.+122.*seed.x)*s+29.*seed.y-8.*abs(f)+2.*sin(s*42.));
    float glint=bell((f+.095+.17*tilt)*14.);
    float light=.13+1.57*flash+.38*bell((p.x+.53)/.41);
    c*=light*(.42+seed.y)*(.49+.42*bell(f*4.)+.16*tooth);
    c+=vec3(.68,.87,1.)*glint*(.024+.44*flash)*(.65+.35*tooth)*(.1+.9*ramp(.26,h));
    // Transmitted sunset on the thin outer vanes.
    float rim=bell((p.x+.81+.13*y)/.30);
    c+=vec3(1.,.57,.14)*rim*(.08+glint)*(.24+seed.x)*(.5+.38*tooth);
    c+=vec3(.07,.21,.19)*bell((p.x-.79)/.28)*(.16+glint);
    c*=1.-.48*smoothstep(.28,.51,abs(f));
    c+=vec3(.01,.024,.04)*bell((p.x+.13)/.18)*bell(y/.35);
    vec3 result=mix(bg,c,coverage);
    float width=.001+.015*max(-z,0.);
    float n=p.x/width;
    float stem=(1.-smoothstep(.76,1.13,abs(n)))*(1.-smoothstep(-.14,.0,z));
    result*=1.-.83*bell((n-1.)*.69)*(1.-smoothstep(-.18,0.,z));
    vec3 quill=vec3(.56,.31,.088)*(.16+.54*bell((n+.4)*1.6)+.74*bell((n+.51)*6.));
    return mix(result,quill,stem);
}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t=6.2831853*fract(iTime/3.);
    vec3 bg=forest(uv*.85+vec2(.018*sin(t),0.))*.29;
    vec3 m=vec3(0.),m2=vec3(0.);
    for(int i=0;i<16;i++){
        vec2 offset=(vec2(i%4,i/4)-1.5)*.5;
        vec3 tap=temporalRgbToYCoCg(feather(uv+offset/iResolution.y,t,bg));
        m+=tap*.0625;
        m2+=tap*tap*.0625;
    }
    vec3 sigma=sqrt(max(m2-m*m,vec3(0.)));
    vec3 old=temporalRgbToYCoCg(feather(uv,t-.034906585,bg));
    vec3 clipped=temporalClipVariance(old,m,sigma,GAMMA);
    vec3 rgb=temporalYCoCgToRgb(mix(m,clipped,HISTORY));
    vec3 mapped=tonemapAgXPunchy(max(rgb,vec3(0.))*1.6);
    fragColor=vec4(linearToSrgb(mapped)+ditherTPDF(fragCoord,0),1.);
}
