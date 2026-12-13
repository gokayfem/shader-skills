// Perijove | late afternoon over the South Tropical Zone
// @render time=1.2
#define DEBUG_MODE 0 // 5 cloud height
const float cycle = 6.283185307;
const float radius = 3.32;
const float circulation = 0.94;
vec2 turn(vec2 v,float a) {
    return mat2(cos(a),sin(a),-sin(a),cos(a))*v;
}
vec2 eddy(vec2 p,vec2 c,float scale,float strength) {
    vec2 v=p-c;
    return c+turn(v,strength*exp(-dot(v,v)/(scale*scale)));
}
// Backtrace parcels along opposed jets and around the anticyclone.
vec3 parcels(vec2 q,float age,float seed) {
    float r=length(q);
    float ring=1.-smoothstep(.42,.94,r);
    vec2 v=turn(q,-age*circulation*ring);
    v.x+=age*(1.-ring)*.19*sin(7.*q.y+.5);
    v=eddy(v,vec2(-1.02,.18),.29,3.5);
    v=eddy(v,vec2(-1.53,.35),.21,-3.);
    v=eddy(v,vec2(.86,-.49),.21,3.);
    v=eddy(v,vec2(-.55,-.78),.24,-3.);
    v=eddy(v,vec2(-.19,.86),.17,3.);
    v=eddy(v,vec2(-.26,-.12),.13,2.4);
    v=eddy(v,vec2(.17,-.06),.16,-2.8);
    v=turn(v,4.2*exp(-2.8*dot(v,v)));
    vec3 p=vec3(v,1.27+.32*r+seed);
    float a=fbm(p*2.7,5,2.04,.46);
    float b=fbm(p*4.4+vec3(.9*a,-.5*a,2.),5,2.01,.48);
    p.xy+=.22*vec2(b,a);
    float streak=fbm(p*vec3(5.,19.,6.),4,2.01,.51);
    float tuft=fbm(vec3(turn(q,-age*.52*ring),2.1+seed)*24.+vec3(.5*b,1.3*a,0.),3,2.04,.54);
    return vec3(a+.45*b,b+.64*streak,tuft);
}
vec4 clouds(vec2 p,float t) {
    vec2 q=(p-vec2(.26,-.09))*vec2(.74,1.22);
    vec3 air=vec3(q,1.4+.034*sin(cycle*t));
    q+=.064*vec2(fbm(air*4.,4,2.04,.53),fbm(air*5.7,4,2.02,.5));
    q+=.028*vec2(sin(6.*q.y),sin(4.*q.x));
    float r=length(q);
    // Each window has zero value and slope when its parcel resets.
    float u=fract(t+.5);
    vec2 weights=.5+.5*cos(cycle*vec2(t,u)); // strongest at age zero
    vec3 flow=(parcels(q,t-.5,.63)*weights.y+parcels(q,u-.5,0.)*weights.x)/length(weights);
    float a=flow.x,b=flow.y,f=flow.z;
    // Cloud height and color follow the same deformed streamlines.
    float d=r+.095*a+.038*b+.009*f;
    float eye=1.-smoothstep(.45,.52,d);
    float deflect=.48*exp(-1.38*q.x*q.x)*tanh(q.y*5.)*exp(-1.45*q.y*q.y);
    float y=q.y-deflect+.26*a+.064*b+.013*f;
    float belt=.46+.24*sin(8.*y+.2)+.13*sin(22.*y)+.07*sin(51.*y+2.)+.66*b+.22*f;
    vec3 rust=vec3(.29,.103,.041), blue=vec3(.046,.089,.139);
    vec3 cream=vec3(1.,.86,.68);
    vec3 c=mix(blue,rust,smoothstep(.06,.41,belt+.24*sin(5.*y)));
    c=mix(c,cream,smoothstep(.25,.82,belt));
    float rim=exp(-48.*(d-.605)*(d-.605));
    c=mix(c,cream,rim*clamp(.84+.63*b+.32*f,0.,1.));
    float core=.47+1.15*b+.48*a+.21*f+.16*sin(43.*d+6.*a);
    vec3 storm=mix(vec3(.37,.02,.008),vec3(1.28,.285,.073),smoothstep(.04,.92,core));
    storm=mix(storm,cream,.48*smoothstep(.79,1.23,core));
    c=mix(c,storm,eye);
    float h=mix(.52*belt+.22*rim,.38+.32*core,eye)+.28*f+.09*a;
    // Convective towers break through where the lighter belts converge.
    float lift=smoothstep(.02,.44,b+.55*a+.19*f+.18*rim);
    float plume=smoothstep(-.06,.28,f+.14*a)*lift*(1.-.82*eye);
    h+=.33*plume;
    c=mix(c,vec3(1.29,1.19,1.08),.76*plume);
    return vec4(c*(.91+.31*f+.23*b),h);
}
// Compare cloud heights upstream at two distances for soft self-shadow.
vec3 shade(vec2 uv,float t) {
    vec2 xy=(uv+vec2(.55,1.74))/radius;
    float disc=1.-dot(xy,xy);
    float z=sqrt(max(.00001,disc));
    vec3 n=vec3(xy,z);
    vec2 p=vec2(uv.x,radius*dot(n.yz,vec2(.852,-.524)));
    vec4 deck=clouds(p,t);
    vec3 sun=normalize(vec3(-.94,.23,.63));
    float mu=dot(n,sun);
    vec3 tangent=sun-mu*n;
    vec2 stepSun=vec2(tangent.x,dot(tangent.yz,vec2(.852,-.524)));
    float nearH=clouds(p+.005*stepSun,t).a;
    float farH=clouds(p+.018*stepSun,t).a;
    float shadeFar=smoothstep(.01,.29,farH-deck.a-.52*max(0.,mu));
    float slope=clamp((deck.a-nearH)*1.45,-.36,.36);
    float direct=max(0.,mu+slope*smoothstep(.0,.33,mu))*(1.-.54*shadeFar);
    vec3 col=deck.rgb*(.032+1.46*direct)*mix(vec3(1.,.62,.41),vec3(1.,.98,.97),smoothstep(-.05,.52,mu));
    float haze=exp(-5.*z);
    col=mix(col,vec3(.26,.56,.94)*max(.08,mu+.47),haze);
    col*=smoothstep(-.001,.001,disc);
    col+=vec3(.12,.32,.6)*exp(-115.*abs(disc))*max(.08,mu+.42);
#if DEBUG_MODE == 5
    return vec3(deck.a);
#endif
    return col/(.85+.34*col);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord) {
    vec3 col=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 offset=turn(vec2(float(i%2),float(i/2))-.5,.45)*.55;
        vec2 uv=turn((2.*(fragCoord+offset)-iResolution.xy)/iResolution.y,.195);
        col+=.25*shade(uv,fract(iTime/3.));
    }
    fragColor=vec4(linearToSrgb(max(col,vec3(0.)))+ditherTPDF(fragCoord,0),1.);
}
