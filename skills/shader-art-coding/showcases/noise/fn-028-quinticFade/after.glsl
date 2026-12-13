// The train | peacock covert in a passing breeze
// @render time=1.2
#define DEBUG_MODE 0
const float turn = 6.28318530718;

// Each corner stores local displacement, tilt and flex.
vec3 planeField(vec3 c, vec2 w) {
    return mix(mix(hash33(c),hash33(c+vec3(1,0,0)),w.x),
               mix(hash33(c+vec3(0,1,0)),hash33(c+vec3(1,1,0)),w.x),w.y);
}
vec3 field(vec3 p) {
    vec3 w = quinticFade(fract(p));
    vec3 c = floor(p);
    c.z = mod(c.z,4.0);
    vec3 low = planeField(c,w.xy);
    c.z = mod(c.z+1.0,4.0);
    return mix(low,planeField(c,w.xy),w.z)-0.5;
}
float sq(float x){return x*x;}
float bell(float x){return exp(-x*x);}
// Defocused train behind the focal feather.
vec3 understory(vec2 uv,float a){
    vec2 q=uv+.025*vec2(cos(a),sin(a));
    float r=length((q-vec2(-1.53,.85))*vec2(.8,1.0));
    vec3 c=vec3(.003,.009,.009)+vec3(.006,.052,.043)*bell((r-.84)*4.0)
         +vec3(.064,.029,.006)*bell((r-.65)*9.0);
    for(int i=0;i<21;i++){
        vec3 k=hash33(vec3(i,52,17));
        float d=length(q-(k.xy-.5)*vec2(3.9,2.25));
        c+=vec3(.041,.112,.095)*sq(k.z)*(1.0-smoothstep(.04,.16,d));
    }
    float b=q.x-.46*q.y+.18*sq(q.y);
    return c+vec3(.008,.024,.021)*bell((b-1.52)*3.0)*(.6+.26*sin(29.0*b)+.14*sin(40.0*b));
}
vec3 pigment(vec2 p,float tilt,float grain){
    float x=p.x,y=p.y;
    float r=length(vec2(x*(1.09+.19*y),y+.012))+.022*grain;
    float heart=length(vec2(x*1.05,y+.097+.102*bell(x*11.0)))+.011*grain;
    vec3 col=mix(vec3(.014,.106,.047),vec3(.14,.21,.033),smoothstep(-.4,.5,tilt));
    col=mix(col,vec3(.51,.4,.062),1.0-smoothstep(.718,.78,r));
    col=mix(col,vec3(.038,.023,.009),1.0-smoothstep(.697,.71,r));
    col=mix(col,vec3(.68,.221,.032),1.0-smoothstep(.64,.691,r));
    col=mix(col,vec3(.21,.085,.028),1.0-smoothstep(.525,.62,r));
    col=mix(col,vec3(.005,.59,.38),1.0-smoothstep(.5,.536,r));
    col=mix(col,mix(vec3(.004,.028,.31),vec3(.002,.195,.54),smoothstep(-.6,.5,tilt)),1.0-smoothstep(.36,.431,r));
    return mix(col,vec3(.002,.002,.012),1.0-smoothstep(.21,.23,heart));
}
vec3 photo(vec2 uv,float t,float px,vec3 bg){
    float a=t*turn;

    vec2 p=uv-vec2(.14,-.015);
    p=mat2(.56,.82849,-.82849,.56)*p;
    vec3 wind=field(vec3(1.54*p,4.0*t));
    p.x+=.064*sin(a-1.6*p.y)+.055*wind.x+.025*sq(p.y);
    p.y+=.023*wind.z;
    vec3 grain=field(vec3(14.0*p,1.6));
    float y=p.y;
    // Inverse vane coordinates. Round the chevron above the shaft.
    float taper=1.0+.66*sq(max(0.0,y+.04));
    float gap=.048*smoothstep(-.43,-.04,y);
    float x=sqrt(sq(p.x+.022*gap*sin(14.0*y))+sq(gap))*taper;
    float root=y-x*(.63+.49*y)-.91*x*x;
    float loose=smoothstep(.68,1.14,-root);
    float u=x/(1.0+.24*abs(root));
    // Bend bundles in unison before resolving the individual filaments.
    root+=u*(.065*wind.z+.019*sin(5.0*y+1.0+a)*loose);
    root=max(root,-.66)-1.38*log(1.0+max(0.0,-root-.66)/1.38);
    vec3 clump=field(vec3(root*9.0,5.0,u*1.6));
    float bent=root+(.035+.01*loose)*min(.82,u)*clump.x+.005*grain.y;
    float b=bent*55.0+270.0;
    vec3 id=hash33(vec3(floor(b),1.0,8));
    float h=fract(b)-.5;
    float end=1.12-.22*loose+.45*clump.z+.41*(id.y-.5);
    float cover=(1.0-smoothstep(end-.045,end,u))*(1.0-smoothstep(.87,1.11,y+.16*id.x+.09*clump.z));
    cover*=1.0-smoothstep(1.04,1.29,x+.14*id.y);
    float tilt=wind.y+.25*sin(a+y*3.0)+.24*p.x/sqrt(.016+sq(p.x))+clump.y*.57+grain.x*.23;
    float light=.15+3.4*bell((p.x-.45*y+.13+tilt*.42)*4.3);
    light+=1.85*bell((y+.24+.27*p.x+tilt*.22)*7.0)+.97*bell((y-.68+tilt*.36)*6.0);
    // Paired rows of tiny hooked branches along each barb.
    float node=(x+.12*y)*74.0-abs(h)*1.75+id.y+grain.z*1.35;
    float rib=.5+.5*cos(turn*node)*exp(-sq(134.0*px));
    float tuft=loose*(.66+.36*id.x);
    float fluff=.07*grain.x+.085*cos(turn*node)*exp(-sq(140.0*px));
    float web=1.0-smoothstep(.39-.35*tuft,.50-.26*tuft,abs(h)+fluff*tuft);
    // Occlusion across a rounded barb and a narrow longitudinal reflection.
    float glint=bell((tilt+.45*grain.y+id.z-.66)*9.0);
    vec3 dye=pigment(p+.016*grain.xy,tilt,id.x+grain.z-.5);
    vec3 vane=dye*(.21+1.42*id.z)*light*(.28+rib*.88+glint*2.8*sq(rib));
    vane*=.28+.72*bell(h*3.4);
    vane+=sqrt(dye)*vec3(.73,.63,.39)*bell((h+.074)*14.0)*(.13+glint*1.8)*(.45+rib);
    float shaft=.038*smoothstep(.25,1.7,-y);
    float v=p.x/max(shaft,.0001);
    vane*=1.0-.79*bell((v-1.1)*1.22);
    vec3 c=mix(bg*(1.0-.52*cover),vane,web*cover);
    // Cool reflection along the exposed side of the vane.
    c+=vec3(.055,.19,.14)*web*cover*glint*loose*(.26+rib);
    vec3 quill=vec3(.39,.236,.095)*(.06+bell((v+.38)*1.8)+.3*bell((v-.73)*7.0));
    quill*=.79+.14*cos(24.0*v+grain.x)+.14*grain.y;
    quill+=vec3(.48,.37,.21)*bell((v+.55+.12*wind.y)*13.0)*(.6+grain.z);
    c=mix(c,quill,(1.0-smoothstep(shaft,shaft+.001,abs(p.x)))*smoothstep(.0,.003,shaft));
    #if DEBUG_MODE == 5
    return wind+.5;
    #endif
    return c;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 sum=vec3(0);
    const int N=6;
    float px=2.0/iResolution.y;
    vec2 center=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t=fract(iTime/3.0);
    vec3 bg=understory(center,t*turn);
    float blur=.011*smoothstep(.62,1.63,length(center-vec2(.14,0)));
    // Peripheral focus rolloff, with a fixed sampling pattern to keep the loop stable.
    for(int j=0;j<N;j++)for(int i=0;i<N;i++){
        vec2 grid=(vec2(i,j)+.5)/float(N)-.5;
        vec2 lens=vec2(grid.x+.16*grid.y,grid.y-.16*grid.x);
        vec2 uv=center+grid*px+blur*lens*(1.6-1.7*dot(lens,lens));
        sum+=tonemapAgX(photo(uv,t,px,bg));
    }
    fragColor=vec4(linearToSrgb(sum/float(N*N))+ditherTPDF(fragCoord,0),1.0);
}
