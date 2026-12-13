// After rain • a peacock train lifting in the breeze
// @render time=1.2
#define SAMPLES 40
const float WIND = 0.036;
const float EXPOSURE = 1.12;
float bell(float x){return exp(-x*x);}
vec3 garden(vec2 uv){
    vec2 p=uv+vec2(3.2,7.);
    float leaf=valueNoise(p*2.7)+.52*valueNoise(p*5.5);
    vec3 c=vec3(.001,.003,.005)+vec3(.014,.046,.048)*leaf*leaf;
    for(int j=0;j<38;j++){
        vec2 h=hash22(vec2(j,18));
        float r=length(uv-(h-.5)*vec2(4.,2.3))/(.03+.27*hash12(h*40.));
        float fall=1.-smoothstep(.48,1.23,r);
        c+=mix(vec3(.013,.056,.068),vec3(.56,.28,.065),smoothstep(.5,.95,h.y-h.x*.55))
            *fall*(.46+.21*bell((r-.8)*6.))*leaf;
    }
    return c;
}
// Coordinates along and across the curved shaft, in half frame heights.
vec2 vane(vec2 uv,float t){
    vec2 q=uv-vec2(.21,.06);
    float y=dot(q,vec2(.893,.45));
    float x=dot(q,vec2(-.45,.893))-WIND*(y+2.)*sin(t-.62*y)+.065*y*y;
    return vec2(x,y);
}
vec3 plume(vec2 p,float t,vec3 bg){
    float y=p.y;
    float x=p.x;
    float a=abs(x);
    float edge=length(vec2(x*1.03,y*.79));
    float flex=smoothstep(.46,1.2,edge);
    // Round the continuous crown beyond the end of the rachis.
    float crown=smoothstep(-.38,.5,y);
    float b=sqrt(a*a+.024*crown);
    float sweep=b*(.56+b*(.21+1.07*b));
    float root=y-sweep;
    // Spacing opens up on the trailing vanes. Perturb entire bundles first.
    root+=a*(.042*sin(9.*root+2.*a+x*2.)+.016*sin(15.*root-6.*a)
          +flex*.034*sin(t-5.*a+root*5.));
    float row=52.*asinh(root*1.33)+x*.42;
    row+=.22*sin(17.*a+.74*row)+.08*sin(39.*a+.39*row);
    row+=flex*(1.55*(valueNoise(vec2(6.*a,.24*row))-.5)+.62*sin(11.*a-.4*row+t));
    float id=floor(row+.5);
    vec2 h=hash22(vec2(id,4.));
    float f=row-id+.14*(h.x-.5);
    float radius=length(vec2(x*1.12,y*.95));
    float tip=edge+.16*(h.y-.5)+.065*sin(id*.47+x);
    float loose=smoothstep(.68,1.04,radius+.23*(h.x-.5));
    float width=mix(.50,.052+.088*h.y,loose);
    // Longer loose filaments carry short, tapering side branches.
    float comb=fract(81.*(a+.92*a*a)+h.y*7.-abs(f)*2.2)-.5;
    width+=loose*.27*bell(8.*comb)*(.35+.65*sin(37.*a+id)*sin(37.*a+id));
    width*=1.-smoothstep(1.04,1.32,tip);
    if(y<0.)width=max(width,(.034+.057*h.x)*(1.-smoothstep(.83,1.28,a+.23*h.x)));
    vec3 c=bg;
    float roll=sin(t-.75*y);
    float tilt=x+.19*y+.15*roll+.038*sin(12.*y+4.*x);
    float key=bell((tilt-.285)*5.)+.46*bell((tilt+.41)*7.);
    if(abs(f)<width){
        float v=f/width;
        float z=sqrt(max(0.,1.-v*v));
        // Each barb carries oblique paired barbules with staggered tips.
        float u=a+.38*a*a+.8*a*a*a;
        float thread=u*(144.+25.*h.y)-abs(f)*1.6+3.*h.x;
        float tooth=fract(thread)-.5;
        float facet=hash12(vec2(id,floor(thread)));
        float k=bell(3.6*(tooth+.045));
        float glint=bell(8.*(tooth-.14))*(.32+2.5*facet*facet);
        float r=radius+.022*(h.x-.5)+.006*sin(38.*u+h.y*8.)+.004*tooth
             +.014*sin(16.*x+8.*y)+.011*sin(19.*y-6.*x);
        float inner=length(vec2(x*1.12,y-.048))+.16*bell(x*10.)*(1.-smoothstep(-.18,.024,y))+.42*(r-radius);
        float hue=.5+.5*sin(7.*tilt+3.*h.x+1.45*k+.65*facet);
        vec3 dye=mix(vec3(.001,.002,.009),vec3(.013,.014,.068),hue);
        dye=mix(dye,mix(vec3(.011,.049,.51),vec3(.003,.39,.91),hue),smoothstep(.245,.268,inner));
        dye=mix(dye,mix(vec3(.001,.32,.43),vec3(.01,.83,.64),hue),smoothstep(.324,.443,r));
        dye=mix(dye,vec3(.016,.055,.038),smoothstep(.445,.475,r));
        dye=mix(dye,mix(vec3(.32,.064,.013),vec3(.78,.39,.085),hue),smoothstep(.47,.51,r));
        dye=mix(dye,vec3(.84,.52,.098),smoothstep(.58,.68,r));
        dye=mix(dye,mix(vec3(.012,.13,.065),vec3(.09,.48,.136),hue),smoothstep(.69,.724,r));
        dye=mix(dye,vec3(.23,.21,.036),smoothstep(.85,1.04,r));
        float scatter=(.18+1.23*h.x)*(.17+.97*k+1.16*glint)*(.18+.82*z);
        float spec=bell(8.*(v-.32-.24*sin(17.*a+h.y*8.)-.21*roll));
        c=dye*(.17+2.7*key)*scatter;
        c+=mix(dye,vec3(.43,.74,.86),.26)*spec*(.12+key)*(.09+glint);
        c+=vec3(.78,.69,.51)*smoothstep(.24,.36,r)*smoothstep(.83,.99,facet)*glint*spec*key;
        c+=vec3(.72,.43,.11)*smoothstep(.79,1.16,r)*(.07+.93*h.x*h.x)*z*bell(3.*(x-.72));
    }
    float w=.021*max(0.,-y-.34);
    if(w>0.){
        c*=1.-.86*bell((x+.54*w)/(1.52*w));
        if(a<w){
            float v=x/w;
            float grain=valueNoise(vec2(17.*v,21.*y));
            c=vec3(.52,.278,.083)*(.16+bell(1.65*(v-.35)))*(.69+.5*grain);
            c+=vec3(1.,.84,.46)*bell(10.*(v-.57+.07*roll))*(.17+.52*grain);
        }
    }
    return c;
}
// Dew in the vane's moving frame. Light enters at upper left.
void dew(inout vec3 c,vec2 p,vec2 center,float size,float t,vec3 bg){
    vec2 d=(p-center)/size;
    float rr=dot(d,d);
    if(rr>5.)return;
    vec2 l=vec2(.91,-.414);
    float h=dot(d,l);
    float lateral=dot(d,vec2(-l.y,l.x));
    c*=1.-.86*exp(-2.*dot(d+.71*l,d+.71*l));
    c*=1.-.73*bell((sqrt(rr)-.95)*9.);
    c+=(c+.02)*4.6*bell(9.*(h+1.12+.52*lateral*lateral))*bell(3.2*lateral);
    if(rr>=1.)return;
    float z=sqrt(1.-rr);
    vec3 n=vec3(d,z);
    vec3 refl=reflect(vec3(0.,0.,-1.),n);
    float sky=dot(refl.xy,l)+.07*sin(t-center.y);
    float fres=.021+.979*pow(1.-z,5.);
    vec3 env=mix(vec3(.014,.017,.007),vec3(1.9,2.4,2.7),smoothstep(.17,.29,sky));
    env*=.31+.69*smoothstep(-.5,.38,refl.z);
    vec3 lens=plume(center+size*d*(.24-.71/(z+.23)),t,bg);
    c=mix(lens*(.48+3.3*bell(3.*(h+.66))),env,fres);
    c+=vec3(.42,.83,1.)*bell(8.*(sqrt(rr)-.81))*smoothstep(.24,.87,-h);
    c+=vec3(24.,21.,16.)*bell(16.*(h-.51))*bell(9.7*(lateral-.12));
    c+=vec3(3.,5.,6.)*bell(21.*(h-.43))*bell(17.*(lateral+.18));
}
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    float t=6.2831853*fract(iTime/3.);
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 bg=garden(uv);
    vec3 total=vec3(0.);
    for(int i=0;i<SAMPLES;i++){
        vec2 o=aaOffset(i);
        vec2 p=vane(uv+2.*o/iResolution.y,t);
        // Separate fixed aperture pattern for the out-of-focus fringe.
        float blur=smoothstep(.64,1.46,length(p*vec2(1.12,.98)));
        vec2 aperture=fract(float(i)*vec2(.381966,.238095)+vec2(.48,.14))-.5;
        p+=.014*blur*aperture;
        vec3 c=plume(p,t,bg);
        dew(c,p,vec2(.203,-.493),.111,t,bg);
        dew(c,p,vec2(.358,-.573),.041,t,bg);
        dew(c,p,vec2(.093,-.633),.024,t,bg);
        dew(c,p,vec2(-.333,.23),.052,t,bg);
        total+=tonemapAgXPunchy(c*EXPOSURE/(1.+.23*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(total/float(SAMPLES))+ditherTPDF(fragCoord,0),1.);
}
