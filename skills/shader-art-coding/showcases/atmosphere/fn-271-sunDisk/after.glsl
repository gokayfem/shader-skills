// Coronal rain | false-color solar observatory, compressed time
// @render time=0.65
const float RADIUS = 0.045;
const float SIZE = 0.79;
const vec2 CENTER = vec2(-0.32,-0.03);
const float EXPOSURE = 0.104;

float sqrS(float x){return x*x;}
vec2 turbulence(vec2 p){
    return vec2(fbm(p,4),fbm(p+17.5,4));
}

// Umbra, radial penumbral filaments and an outer plage
float umbra(vec2 p){
    float r = length(p);
    vec2 axis = p/max(r,0.001);
    float streaks = fbm(axis*17.0+2.0*p,3);
    float d = r+0.22*streaks;
    return 0.94*smoothstep(0.28,0.56,d)+0.06
        -0.48*smoothstep(0.31,0.53,d)*(1.0-smoothstep(0.59,1.07,d))
        +0.45*exp(-9.0*sqrS(d-1.16));
}

float region(vec2 p){
    return umbra(p)*umbra((p-vec2(1.6,0.28))*1.9)
        *umbra((p-vec2(-2.4,-0.55))*1.28)*umbra((p-vec2(-1.7,-1.1))*3.2);
}

float surfaceS(vec2 q,vec2 cycle){
    // Stereographic chart compresses granulation toward the limb
    vec2 p=q/(1.0+sqrt(max(0.0,1.0-dot(q,q))));
    vec2 curl=turbulence(p*6.5);
    vec2 cell=p+0.042*curl+0.008*turbulence(p*29.0+0.11*cycle);
    vec4 cells=voronoi(p*118.0+0.42*curl+0.10*cycle,1.0);
    float convection=smoothstep(0.0,0.35,cells.y-cells.x)-0.5;
    float fine=fbm(p*103.0+0.11*cycle,3);
    float field=fbm(cell*9.0,5);
    float network=1.0-smoothstep(0.0,0.16,abs(field));
    float granules=0.56+0.29*convection+0.40*fine+0.38*field+0.28*network;
    vec2 s = p+0.013*turbulence(p*37.0);
    float spots=region((s-vec2(0.175,0.092))*19.0)*region((s+vec2(0.32,0.124))*34.0);
    vec2 f = cell-vec2(0.32,0.19);
    float plage = exp(-18.0*abs(length(f*vec2(0.73,1.1))-0.15));
    // Cool absorbing filament above the southern hemisphere
    vec2 band=mix(p,cell,0.34)-vec2(0.075,-0.239);
    float y=band.y-0.048*sin(11.0*band.x)+0.017*cos(28.0*band.x);
    float thread=fbm(vec2(19.0*band.x,210.0*y)+0.23*cycle,4);
    float tau=exp(-sqrS(y*59.0)-sqrS(band.x*5.6))*max(0.0,1.42+1.7*thread);
    return exp(-tau)*max(0.03,granules)*spots*(1.0+plage*(0.55+2.4*network));
}

// Local coordinates are tangent and altitude. Nested sheared arches share
// footpoints. The angle along a strand drives its travelling density wave.
float loops(vec2 p,float t,float spread,float height,float lean){
    float h=p.y;
    float tilt=h/height;
    p.x-=lean*h+0.10*h*sin(t+3.0*tilt);
    vec2 b=p/vec2(spread,height);
    float a=atan(max(0.001,b.y),abs(b.x)+0.0001);
    float flow=b.x<0.0?a:3.14159265-a;
    vec2 drift=vec2(cos(t),sin(t));
    float bend=fbm(p*7.0+drift*0.23,5);
    float radius=length(b)+0.12*bend+0.04*tilt*sin(t+2.0*flow);
    float halo=exp(-6.0*abs(radius-0.88));
    float strands=0.0;
    for(int i=0;i<19;i++){
        float id=float(i);
        vec2 seed=hash22(vec2(id,13.0));
        float u=flow*2.0-t+id*21.0;
        float line=radius-0.61-0.58*seed.x-0.12*sin(2.0*flow+id)
                  -0.043*sin(4.0*flow+id+t);
        float knot=0.5+0.5*cos(u+1.1*sin(3.0*flow+id));
        float width=0.012+0.026*seed.y;
        strands+=exp(-abs(line)/width)*(0.08+2.1*knot*knot*knot);
    }
    float gas=fbm(vec2(radius*54.0,flow*3.0)+drift*0.36,4);
    return smoothstep(-0.19,0.015,h)*(0.72*halo+strands)*(1.0+0.78*gas);
}

vec3 plate(vec2 uv,float t) {
    vec2 q=(uv-CENTER)/SIZE;
    vec3 rd=normalize(vec3(q*tan(RADIUS),1.0));
    float pixelAngle=2.0*tan(RADIUS)/(SIZE*iResolution.y);
    vec3 disk=sunDisk(rd,vec3(0,0,1),RADIUS,pixelAngle);
    float r=length(q);
    vec2 cycle=vec2(cos(t),sin(t));
    vec2 n=q/max(r,0.001);
    float h=max(0.0,r-1.0);
    vec2 w=n+0.09*h*turbulence(q*4.0+0.1*cycle);
    float rays=fbm(w*41.0+cycle*0.19,4);
    float plumes=fbm(w*6.5,5);
    float corona=(0.16*exp(-2.4*h)+0.45*exp(-10.0*h)+3.0*exp(-115.0*h))
                 *sqrS(max(0.08,0.78+0.51*rays+1.15*plumes));
    float flame=0.0;
    if(q.x>0.55){
        vec2 b=vec2(dot(q,vec2(-0.28,0.96)),dot(q,vec2(0.96,0.28))-0.92);
        flame=loops(b,t,0.255,0.68,-0.18)+0.47*loops(b+vec2(0.15,0.015),t+2.0,0.16,0.39,-0.31);
    }
    if(q.x< -0.63) flame+=0.6*loops(vec2(q.y+0.28,-q.x-0.93),-t,0.136,0.18,0.45);
    vec3 light=vec3(1.0,0.074,0.013)*corona*smoothstep(0.97,1.0,r);
    if(r<1.0)light+=disk*vec3(21.0,3.45,0.17)*surfaceS(q,cycle)
        *(0.45+0.68*disk.g);
    // Concentrated emission at the loop bases and diffuse scattering.
    float base=exp(-sqrS((r-0.955)*15.0));
    light+=vec3(1.0,0.24,0.042)*(2.8*base*flame+0.58*exp(-13.0*abs(r-1.0)));
    light+=vec3(4.0,0.55,0.05)*flame+vec3(0.65,0.32,0.09)*flame*flame;
    return tonemapAgX(max(light,vec3(0))*EXPOSURE);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 sum=vec3(0);
    for(int i=0;i<4;i++){
        vec2 offset=vec2(i%2,i/2)*0.5-0.25;
        vec2 uv=(2.0*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        sum+=plate(uv,6.2831853*fract(iTime/3.0));
    }
    fragColor=vec4(linearToSrgb(sum*0.25)+ditherTPDF(fragCoord,0),1.0);
}
