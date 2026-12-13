// Pavonine — the eye of a train feather, caught in a draught
// @render time=0.25
const float TILT = .53;
const float FLEX = .038;
const int SAMPLES = 32;
float bell(float x){return exp(-x*x);}

// Defocused train behind the focal plane
vec3 canopy(vec2 p){
    float b=valueNoise(p*1.85);
    vec3 light=vec3(.004,.014,.016)*(.2+2.*b*b);
    for(int i=0;i<24;i++){
        vec2 h=hash22(vec2(i,13));
        float d=length(p-(h-.5)*vec2(4.,2.5));
        float r=.035+.15*hash12(vec2(i,71));
        light+=vec3(.12,.092,.031)*h.y*h.y*(1.-smoothstep(.64,1.22,d/r));
    }
    float arc=length((p+vec2(.72,.85))*vec2(.55,1.));
    light+=vec3(.016,.055,.042)*bell((arc-.66)*4.)*(1.+.13*cos(arc*74.));
    return light;
}

vec3 plumage(vec2 uv,float time,vec3 bg){
    vec2 v=uv-vec2(.25,.015);
    float a=TILT+.022*sin(time);
    vec2 axis=vec2(cos(a),sin(a));
    vec2 p=vec2(dot(v,axis),dot(v,vec2(-axis.y,axis.x)));
    p.y-=FLEX*sin(time-1.6*p.x)+.073*p.x*p.x;
    float s=p.y<0.?-1.:1., y=abs(p.y);
    float wind=sin(time-1.6*p.x+.8*y);
    float r=length(p*vec2(.81,1.03-.19*p.x));
    float loose=smoothstep(.57,.98,r);
    float u=.78*p.x+.74*y;
    // Iso-lines of a softened parabolic fan, increasingly free towards the edges.
    float lateral=sqrt(y*y+.00065*bell(p.x*5.));
    float row=(length(vec2(p.x,lateral+.09))-1.01*p.x+.63*lateral)*28.;
    row+=smoothstep(0.,.19,y)*(.59*valueNoise(p*3.2)+loose*(1.24*valueNoise(p*3.3)+.7*wind*y));
    row+=.52*valueNoise(vec2(row*.23,s*8.));
    float eye=length(vec2((p.x-.015)*.78+.085*bell(y*11.),p.y*1.04));
    float shaft=max(.0001,-p.x*.019-.0045);
    // The dense vane shades the lower feather. Gaps in the pupil stay dark.
    vec3 col=bg*mix(.016,1.,smoothstep(.38,.99,r));
    for(int j=-1;j<=1;j++){
        float id=floor(row)+float(j);
        vec2 key=vec2(id,s*9.);
        vec2 h=hash22(key);
        float flex=sin(u*(4.+4.*h.x)+id+time);
        float twist=valueNoise(vec2(id+s*94.,u*7.));
        float f=row-id-.5+(.29+loose*.68)*(h.x-.5)
              +(.12+.32*loose)*(twist-.5)+loose*.27*flex;
        float end=.73+.48*h.y+.13*twist;
        float width=mix(.585,.125+.139*h.x,smoothstep(end-.23,end,r));
        float fade=1.-smoothstep(1.27,2.16,r+.35*h.y);
        if(abs(f)>width || width<.001)continue;
        float z=f/width;
        // Paired ranks of barbules meet a rounded central spine.
        float k=u*(71.+31.*h.x)+h.y*21.+.56*abs(z)+1.06*twist;
        float ribs=.5+.5*cos(TAU*k);
        float edge=.031*(h.x-.5)+.026*(twist-.5)+.006*z;
        float angle=wind*.033+.034*(h.y-.5)+.014*z;
        float t=.65-.155*smoothstep(.215,.425,eye+edge)
          -.406*smoothstep(.417,.468,r+edge)+.355*smoothstep(.592,.731,r+edge)
          -.114*loose+.036*bell((r+edge-.575)*56.)+angle;
        vec3 dye=cosinePalette(t,vec3(.47,.49,.51),vec3(.44,.45,.46),vec3(1.),vec3(0.,.67,.34));
        vec3 albedo=srgbToLinear(dye);
        float core=smoothstep(.197,.232,eye+edge);
        albedo*=.024+.976*core;
        float tilt=p.x+.51*p.y+.11+.32*wind+.32*(h.y-.5)+.13*(twist-.5);
        float keyLight=bell(tilt*3.1);
        float rim=bell((tilt-.79)*6.);
        float facets=valueNoise(vec2(id*7.+s,u*52.));
        float gain=(.26+.97*h.y)*(.38+.91*twist)*(.41+.64*ribs)*(.48+1.03*facets);
        float occlusion=.4+.6*smoothstep(0.,.38,1.-abs(z));
        vec3 vane=albedo*gain*(.122+3.75*keyLight+1.53*rim)*occlusion;
        float flash=bell((tilt+.075*z+.21*(facets-.5))*16.)*ribs*ribs;
        flash*=.16+3.*facets*facets;
        vane+=mix(vec3(.32,.52,.89),dye,core)*flash*(.03+.57*core);
        vane*=1.-.51*loose;
        float spine=bell((z+.08)*5.);
        vec3 silk=mix(vec3(.004,.008,.038),vec3(.67,.49,.17),core);
        vane=mix(vane,silk*(.028+.8*bell((tilt+.16*z)*6.)+.29*rim),spine);
        col=mix(col,vane,fade*smoothstep(.0,.15,1.-abs(z)));
    }
    // Tapered rachis with a narrow longitudinal reflection and a contact shadow.
    float cover=1.-smoothstep(-.44,-.24,p.x);
    col*=1.-cover*.8*bell((p.y+.98*shaft)/(1.5*shaft));
    float q=p.y/shaft;
    if(abs(q)<1.){
        float n=sqrt(max(0.,1.-q*q));
        float fibre=valueNoise(vec2(p.x*9.,q*12.));
        vec3 bone=vec3(.54,.31,.092)*(.12+.42*n+.36*q)*(.6+.6*fibre);
        bone+=vec3(.95,.79,.52)*bell((q-.46)*8.)*(.25+.54*fibre);
        col=mix(col,max(bone,vec3(.005)),cover);
    }
    return col;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float time=TAU*(mod(iTime,3.)/3.);
    vec3 bg=canopy(uv+.012*vec2(sin(time),cos(time)));
    float blur=smoothstep(.52,1.72,length(uv-vec2(.22,.0)));
    vec3 sum=vec3(0.);
    for(int i=0;i<SAMPLES;i++){
        float theta=float(i)*2.399963;
        vec2 off=.57*sqrt((float(i)+.5)/float(SAMPLES))*vec2(cos(theta),sin(theta));
        vec2 p=uv+off*(2./iResolution.y+.010*blur);
        sum+=tonemapAgX(plumage(p,time,bg)*1.46);
    }
    fragColor=vec4(linearToSrgb(sum/float(SAMPLES))+ditherTPDF(fragCoord,0),1.);
}
