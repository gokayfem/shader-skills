// Coronal rain | narrowband study of an active region
// @render time=1.2
const float R = 4.25;
const float EXPOSURE = 1.0;
float gaussian(float x) { return exp(-x*x); }

// A fan of magnetic arches. x is arc length on the limb, y is altitude.
// Convert to flux coordinates, so the fine folds follow each strand.
float arcade(vec2 xy, float center, float span, float lift, float seed, float a) {
    vec2 q=vec2((xy.x-center-.17*xy.y)/span,xy.y/lift);
    float u=atan(max(.00001,q.y),q.x);
    float s=sin(u);
    float d=length(q)-1.;
    float window=1.-smoothstep(.51,.84,abs(d));
    if(window==0.) return 0.;
    float w=seed+3.*u-a;
    vec3 phase=vec3(cos(w),sin(w),seed);
    float bend=gradientNoise(vec3(3.*u,d*2.,seed)+.25*phase);
    d+=s*(.125*sin(2.*u+seed)+.045*sin(4.*u-a+seed)+.145*bend);
    d+=.015*gradientNoise(vec3(11.*u,6.*d,seed)+.45*phase);
    // Higher arcs splay apart near the apex.
    d/=.62+.58*s;
    float packet=2.*u-a+seed;
    float knots=turbulence(vec3(cos(packet),sin(packet),d*6.+seed)*1.65,5);
    float fold=turbulence(vec3(u*3.,d*11.,seed)+.35*phase,5);
    float fiber=turbulence(vec3(u*5.,d*51.,seed)+.24*phase,3);
    float core=gaussian((d+.24*(fold-.18))/.166);
    // Packets travel from the right foot to the left in one cycle.
    float rain=turbulence(vec3(cos(packet),sin(packet),seed+d*3.)*4.5,4);
    float emission=(.042+13.*knots*knots)*(.10+12.*fold*fold)*(.31+3.65*rain);
    return window*(core*emission*(.17+19.*fiber*fiber)+.12*gaussian(d/.34)*fold);
}
vec3 sun(vec2 p, float a) {
    vec2 pos=p+vec2(1.59,4.21);
    float h=length(pos)-R;
    float x=R*(atan(pos.x,pos.y)-.374);
    vec3 pulse=vec3(cos(a),sin(a),0.);
    vec2 q=vec2(x,h);
    float roots=gaussian((abs(x)-.79)/.21);
    float halo=exp(-3.8*abs(h));
    float light=.025*halo;
    float hot=0.;
    if(h>-.1){
        float rope=arcade(q,.0,.79,.85,1.4,a);
        rope+=.56*arcade(q,-.085,.68,.66,4.2,a);
        rope+=.28*arcade(q,-.46,.38,.43,6.3,a);
        rope+=.24*arcade(q,.97,.28,.32,3.4,a);
        float haze=turbulence(vec3(q*vec2(5.,3.),4.)+.22*pulse,6);
        light+=smoothstep(-.1,.02,h)*rope*1.7+smoothstep(-.1,.0,h)*halo*(.25+roots)*haze*haze*4.;
        hot+=smoothstep(-.1,.02,h)*rope*rope*.19;
        // Diffuse scattering around the two concentrated ribbons.
        light+=smoothstep(-.1,.0,h)*roots*.47*exp(-abs(h)*6.);
    }
    // Forest of short jets and bright flare ribbons at the footpoints.
    float jets=turbulence(vec3(107.*x+(sin(9.*x)*42.+27.*sin(x*22.+.3*sin(a)))*h,13.*h,7.)+.17*pulse,4);
    float rim=smoothstep(-.088,.0,h)*exp(-abs(h)*28./(.51+2.*jets+roots));
    light+=rim*(.13+13.*jets*jets)*(1.+3.*roots);
    hot+=rim*roots*1.4;
    if(h<0.){
        float z=sqrt(max(0.,-h*(2.*R+h)));
        vec3 surface=vec3(pos,z);
        float cells=turbulence(surface*3.+.11*pulse,5);
        float veins=turbulence(surface*14.+1.9*cells+.12*pulse,5);
        float grain=turbulence(surface*51.+.06*pulse,3);
        float disk=(.15+2.8*cells*cells)*(.28+11.*veins*veins)*(.6+2.7*grain);
        // Twisted fibrils around the two active regions on the near hemisphere.
        vec2 f=vec2(abs(x)-.79,z-.87);
        float radius=length(f);
        float swirl=2.8*exp(-2.5*radius);
        vec2 m=mat2(cos(swirl),sin(swirl),-sin(swirl),cos(swirl))*f;
        float fibrils=turbulence(vec3(38.*m.x,7.*m.y,8.)+.09*pulse,4);
        float activity=gaussian(radius/.65);
        float umbra=gaussian((radius+.09*(cells-.2))/.105);
        disk*=1.+activity*(5.*fibrils-.65);
        disk*=1.-.97*umbra;
        light+=smoothstep(0.,.017,-h)*disk*2.25;
        hot+=activity*gaussian((radius-.36)/.15)*veins*veins*4.;
    }
    vec3 energy=light*vec3(1.95,.28,.021)+hot*vec3(.55,.64,.41);
    return 1.-exp(-energy*EXPOSURE);
}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    float a=6.2831853*fract(iTime/3.);
    vec3 sum=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 shift=vec2(float(i%2),float(i/2))*.5-.25;
        sum+=sun(1.08*(2.*(fragCoord+shift)-iResolution.xy)/iResolution.y,a);
    }
    fragColor=vec4(pow(max(sum*.25,vec3(0.)),vec3(.62)),1.);
}
