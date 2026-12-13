// CORONAL RAIN / false-colour solar limb study
// @render time=1.2
const float HEIGHT = 0.94;
const float FLOW = 4.3; // angular compression, higher = slower travel
const float RADIUS = 4.8;
const int SHEETS = 10;

float bell(float x) { return exp(-x*x); }

// Projected magnetic sheets. Tilt and fan-out vary with depth.
// Advect a periodic density along each strand while the field stays anchored.
float curtain(vec2 xy, float t, float k) {
    float seed=8.17*k+2.45;
    vec2 id=hash22(vec2(k,9.0));
    float y=xy.y;
    float x=xy.x - y*(0.29+0.48*(id.x-0.5)) + 0.065*sin(5.1*y+seed)*y;
    vec2 p=vec2(x/(0.81+0.11*(id.y-0.5)),y/(HEIGHT*(1.0-0.52*k/float(SHEETS))));
    float a=atan(max(0.0,p.y),p.x+0.00001);
    float d=length(p)-1.0;
    if(abs(d)>0.55) return 0.0;
    // Writhe at the apex, twist narrow bundles about each other.
    d+=0.066*sin(4.0*a+seed+0.34*sin(t))*y;
    d+=0.038*gradientNoise(vec3(xy*5.0,seed+0.14*cos(t)));
    d+=0.013*gradientNoise(vec3(xy*15.0,seed));
    float width=0.093+0.046*y;
    float phi=FLOW*a+t+seed+0.7*sin(d*16.0+seed);
    vec2 orbit=vec2(cos(phi),sin(phi));
    float knots=billowFbm(vec3(orbit*0.86,d*11.0+seed),5);
    float silk=billowFbm(vec3(a*1.7,d*43.0+seed,seed),3);
    float core=bell(d/width);
    float fall=bell((d-0.037*sin(a*6.0+seed))/0.012);
    return (0.08+knots*knots*5.0)*(core*(0.06+silk*silk*3.8)+0.57*fall);
}

vec3 observe(vec2 uv,float t) {
    vec2 q=mat2(0.96377,0.26673,-0.26673,0.96377)*uv;
    vec2 s=q+vec2(0.0,RADIUS+0.32);
    float h=length(s)-RADIUS;
    float u=RADIUS*atan(s.x,s.y);
    vec2 wind=vec2(cos(t),sin(t));
    float feet=abs(u+0.16)-0.82;
    float activity=bell(feet/0.23);
    float halo=bell(feet/0.47);
    // Spicule fans grow in clusters. Divergence changes along the limb.
    float tuft=billowFbm(vec3(u*5.1,h*3.0,0.72)+0.12*wind.xxy,4);
    float lean=0.6*gradientNoise(vec2(4.0*u,0.23))+0.13*sin(14.0*u+t);
    float jets=billowFbm(vec3((u+h*lean)*67.0,h*13.0,3.1)+0.18*wind.yxy,3);
    jets*=0.34+tuft;
    float edge=h-0.032*jets;
    float mask=1.0-smoothstep(-0.005,0.005,edge);
    float e=0.0;
    if(mask>0.0){
        float z=sqrt(max(0.0,-h*(2.0*RADIUS+h)+0.025));
        vec3 p=vec3(s,z);
        vec3 w=p+0.05*vec3(gradientNoise(p*6.0),gradientNoise(p*4.0+12.0),gradientNoise(p*5.0));
        float cloud=billowFbm(w*3.2+0.09*wind.xyx,5);
        float cells=billowFbm(w*28.0+0.12*wind.yxy,3);
        float fibrils=billowFbm(vec3(u*48.0+cloud*2.3,z*5.0,h*4.0),4);
        float plage=activity*bell(z/0.94)*(0.5+cloud);
        // Cool magnetic pore and radially combed penumbra on the near face.
        vec2 spot=vec2(u+0.38,(z-1.53)*0.83);
        float r=length(spot)+0.021*cloud;
        vec2 radial=spot/max(0.012,length(spot));
        float spokes=billowFbm(vec3(radial*10.0,r*6.0+cloud*0.33),3);
        float shade=0.73*bell(r/0.083)+(0.18+0.51*spokes)*bell(r/0.18);
        e=clamp(1.0-shade,0.08,1.0)*mask*(0.17+0.62*cloud+0.81*cells+0.35*fibrils+plage*(0.92+3.0*fibrils));
    }
    float plasma=0.0;
    if(h> -0.14){
        vec2 xy=vec2(u+0.16,h+0.045);
        for(int i=0;i<SHEETS;i++) {
            float depth=curtain(xy,t,float(i));
            plasma=plasma*exp(-0.085*depth)+depth;
        }
    }
    float fog=billowFbm(vec3(u*3.0,h*2.0,4.4)+0.12*wind.xyy,4);
    float veil=exp(-3.9*abs(h))*(0.13+fog*0.34+halo*0.45);
    float fringe=exp(-abs(edge)*(66.0-43.0*tuft))*(0.32+jets*2.5)*(0.5+activity);
    float flare=bell(feet/0.14)*bell(h/0.115)*(0.85+fog*2.6);
    e+=veil+fringe+flare+plasma*smoothstep(-0.10,0.09,h)*1.27;
    // A cooler ribbon seen against the bright core absorbs line emission.
    vec2 rope=vec2((u+0.16-h*0.38)*1.23,(h+0.04)*1.31);
    float lane=length(rope)-1.0+0.044*sin(u*9.0+t)*h;
    float strand=billowFbm(vec3(u*3.0,lane*39.0,2.2)+0.21*wind.xyy,3);
    e*=exp(-1.94*strand*bell(lane/0.083)*smoothstep(-0.02,0.3,h));
    // Compressed narrowband exposure, with yellow-white hot cores.
    vec3 c=1.0-exp(-vec3(1.34*e,0.38*e*sqrt(e),0.043*e*e));
    return c+vec3(0.014,0.007,0.023);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord) {
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t=6.2831853*fract(iTime/3.0);
    vec3 col=vec3(0.0);
    for(int i=0;i<4;i++){
        vec2 offset=vec2(float(i%2),float(i/2))-0.5;
        col+=0.25*observe(uv+offset/iResolution.y,t);
    }
    fragColor=vec4(col,1.0);
}
