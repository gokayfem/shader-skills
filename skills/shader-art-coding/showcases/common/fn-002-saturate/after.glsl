// Train | peafowl ocellus, raking skylight
// @render time=0.35
const float TILT = 1.23;
const float ROCK = 0.53;
const float DENSITY = 55.0;

vec3 canopy(vec2 p){
    float n=valueNoise(p*2.6)+0.45*valueNoise(p*5.0);
    vec3 c=vec3(0.007,0.029,0.028)*n*n;
    for(int i=0;i<27;i++){
        vec2 h=hash22(vec2(float(i),28.0));
        float d=length(p-(h-0.5)*vec2(4.0,2.35));
        float r=0.046+0.1*h.y;
        c+=mix(vec3(0.018,0.087,0.08),vec3(0.11,0.083,0.039),h.x*h.x)
          *(1.0-smoothstep(r*0.65,r*1.28,d))*pow(h.y,3.0);
    }
    return c;
}

vec3 plume(vec2 uv,float t,vec3 bg){
    vec2 p = rot2(TILT + 0.026*sin(t))*(uv-vec2(0.14,0.015));
    float y=p.y;
    p.x+=0.071*y*y+0.033*sin(t-1.8*y)+0.014*sin(2.0*t-2.3*y)*smoothstep(-1.7,0.8,y);
    float x=abs(p.x);
    // Side branches fan off the rachis and straighten in the eye.
    float base=max(0.0,-y-0.16);
    float sweep=0.73*base*base/(base+0.24);
    float side=sign(p.x);
    float u=x+sweep+0.103*base*base+0.15*x*y+0.11*x*y*y;
    float merge=smoothstep(0.0,0.19,x+base);
    float clump=valueNoise(vec2(u*14.0,2.0*y+sign(p.x)*10.0));
    float outer=smoothstep(0.49,0.86,u);
    u+=merge*(0.019*(clump-0.5)+0.008*sin(16.0*x-6.0*y)+outer*0.034*sin(10.0*y+3.0*u+t));
    u=u*side*DENSITY+0.5;
    float id=floor(u);
    vec2 seed=hash22(vec2(id,19.0));
    float h=fract(u)-0.5;
    float along=(y+0.54*x)*103.0+seed.x*31.0-abs(h)*1.4;
    // Paired, angled rows of interlocking barbules. Filter at preview scale.
    float fine=smoothstep(260.0,720.0,iResolution.y);
    float hooks=0.5+0.5*cos(TAU*(along*0.94-1.34*abs(h)));
    float cell=valueNoise(vec2(id,along))*(0.76+0.48*mix(0.5,hooks,fine));
    float small=valueNoise(vec2(id,along*0.29));
    float jitter=0.046*(seed.x-0.5)+0.025*(small-0.5);
    float r=length(vec2(x*1.08,y+0.025))+jitter;
    float heart=length(vec2(x*1.12,y-0.11))+0.133*exp(-76.0*x*x)*smoothstep(0.0,0.23,-y+0.12)+jitter*0.58;
    float phase=ROCK*sin(t)+p.x*1.85-y*0.58+0.67*(seed.y-0.5)+0.6*(small-0.5);
    // RGB passband weights for tilted multilayers
    vec3 blue=saturate(1.48*cos(vec3(3.5,1.02,-0.23)+phase*0.82)-0.14);
    vec3 green=saturate(1.32*cos(vec3(1.29,0.36,-1.42)+phase*0.86)-0.25);
    vec3 c=mix(vec3(0.002,0.002,0.012)+blue*0.012,vec3(0.002,0.036,0.17)+0.46*blue,smoothstep(0.285,0.325,heart));
    c=mix(c,vec3(0.006,0.18,0.22)+blue*0.62,smoothstep(0.43,0.50,r));
    c=mix(c,vec3(0.31,0.094,0.021)+green*vec3(0.54,0.12,0.01),smoothstep(0.546,0.58,r));
    c=mix(c,vec3(0.047,0.063,0.012)+green*0.27,smoothstep(0.70,0.76,r));
    c*=1.0-0.83*smoothstep(0.84,1.25,r);
    float tilt=phase+0.25*h+0.09*(cell-0.5);
    float light=exp(-3.4*tilt*tilt);
    float flash=exp(-24.0*tilt*tilt)*small*small;
    c+=flash*(0.45*c+vec3(0.05,0.08,0.085))*smoothstep(0.26,0.39,heart);
    float groove=1.0-smoothstep(0.29,0.53,abs(h));
    float ridge=exp(-84.0*h*h);
    c*=(0.22+1.14*light)*(0.34+seed.x)*(0.44+1.06*cell)*(0.13+groove*(1.0+0.64*h));
    c+=vec3(0.72,0.76,0.64)*ridge*(0.065+light*0.51)*small*smoothstep(0.26,0.4,heart);
    float width=mix(0.62,0.15+0.25*seed.y,outer);
    float tip=1.09-0.45*x*x+0.17*seed.x+0.085*clump;
    float coverage=(1.0-smoothstep(width-0.105,width+0.11,abs(h)))*(1.0-smoothstep(tip-0.14,tip,y));
    coverage*=1.0-outer*smoothstep(0.42,0.91,clump+0.25*seed.x);
    vec3 col=mix(bg,c,coverage);
    float shaft=x/(0.004+0.025*base);
    float root=smoothstep(0.0,0.38,base);
    col*=1.0-0.86*exp(-0.47*shaft*shaft)*root;
    // Longitudinal keratin bundles on a convex shaft, lit from one side.
    float fiber=valueNoise(vec2(side*shaft*8.0,y*4.0));
    float nx=clamp(side*shaft+0.13*(fiber-0.5),-1.0,1.0);
    float nz=sqrt(max(0.0,1.0-nx*nx));
    float key=max(0.0,0.74*nz-0.67*nx);
    float glint=exp(-39.0*(nx+0.39)*(nx+0.39));
    vec3 quill=vec3(0.46,0.255,0.086)*(0.07+key*key)*(0.56+0.58*fiber)
              +vec3(0.44,0.39,0.24)*glint*(0.32+fiber);
    return mix(col,quill,root*(1.0-smoothstep(0.78,1.1,shaft)));
}
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t=TAU*fract(iTime/3.0);
    vec3 bg=canopy(uv);
    float focus=smoothstep(0.53,1.7,length(uv-vec2(0.18,0.0)));
    vec3 c=vec3(0.0);
    for(int i=0;i<16;i++){
        vec2 off=vec2(i%4,i/4)-1.5;
        c+=tonemapAgX(plume(uv+off*(0.54/iResolution.y+focus*0.003),t,bg)*1.37)/16.0;
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.0);
}
