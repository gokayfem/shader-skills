// Cytokinesis | dark-field study
// @render time=0.72
#define DEBUG_MODE 0
const float NECK = 0.36;
const vec2 KEY = vec2(-0.6,0.8);
float phase, spread;
vec2 pole(float s){
    return s*vec2(spread,0.194+0.026*sin(phase));
}
float field(vec2 p){
    return smin(length(p-pole(-1.0))-0.632,length(p-pole(1.0))-0.535,NECK);
}
float bell(float x){return exp(-x*x);}

// Jittered, non-intersecting inclusions. x is the imaged shell,
// y the shadow and z the light scattered by the whole body.
vec3 beads(vec2 p,float blur){
    vec2 id=floor(p);
    vec2 seed=hash22(id);
    float size=0.055+0.26*seed.y*seed.y;
    vec2 v=fract(p)-0.5+(seed-0.5)*(0.91-2.0*size);
    float r=length(v);
    float edge=(r-size)/(0.028+blur);
    float side=dot(v,KEY)/(r+0.001);
    float rim=bell(edge)*(0.18+0.65*abs(side));
    float glint=bell(length(v-KEY*size*0.57)/(0.034+blur));
    float core=1.0-smoothstep(-1.0,1.0,edge);
    float shine=bell(length(v+KEY*size*0.72)/(0.075+blur));
    return (1.0-smoothstep(0.37,0.50,max(abs(fract(p).x-0.5),abs(fract(p).y-0.5))))*vec3(rim+glint+0.38*shine,core,bell(r/(size+blur)))*smoothstep(0.04,0.17,size);
}

vec3 organelles(vec2 v,float s,float haze){
    float r=length(v);
    vec2 dir=v/max(r,0.001);
    vec2 drift=vec2(sin(phase+s),cos(phase*2.0+s))*0.013;
    vec2 u=v+drift+0.032*vec2(fbm(v*7.0,3),fbm(v*6.0+3.0,3));
    // Swept filaments narrow towards the centre
    vec2 polar=dir*16.0+vec2(3.0*r+2.0*haze,r*3.0);
    float strand=bell(6.0*gradientNoise(polar))*valueNoise(polar*vec2(3.0,1.0));
    strand*=smoothstep(0.17,0.35,r)*bell((r-0.42)*5.5);
    vec3 b=beads(u*10.0+8.0*s,0.022);
    vec3 dots=beads((v-drift)*24.0,0.07);
    vec3 fluid=vec3(0.09,0.45,0.68)*(strand*0.41+b.x*0.59+dots.x*0.27);
    fluid+=vec3(0.1,0.45,0.5)*dots.z*0.4;
    // Lobed nuclear envelope and folded chromatin
    u*=vec2(0.89,1.12);
    float a=length(u)-0.234+0.021*s+0.02*(dir.y*(3.0-4.0*dir.y*dir.y)*cos(s)+dir.x*(4.0*dir.x*dir.x-3.0)*sin(s));
    vec2 w=u*16.0+3.0*s;
    float fold=fbm(w,4);
    vec3 gran=beads(w*2.2,0.085);
    float web=bell(7.0*fold);
    float light=0.58+dot(u,KEY)*1.55;
    vec3 nucleus=vec3(1.0,0.35,0.075)*(0.09+0.72*web+gran.x+1.4*gran.z)*light;
    nucleus+=vec3(1.0,0.57,0.14)*bell((a+0.018)*55.0)*(0.5+fold)*1.6;
    nucleus*=0.42+valueNoise(w*5.0);
    vec2 pit=u-vec2(0.054*s,0.05);
    float h=length(pit)-0.061;
    nucleus*=0.19+0.81*smoothstep(-0.016,0.014,h);
    nucleus+=vec3(1.0,0.69,0.31)*bell(h*111.0)*(0.68+fold);
    nucleus+=vec3(1.0,0.86,0.48)*bell((a-0.002)*180.0)*light*1.8;
    return mix(nucleus,fluid,smoothstep(0.005,0.035,a))+vec3(0.12,0.038,0.007)*bell(a*10.0);
}

// Defocus extends beyond each particle's home cell.
float suspension(vec2 p,float blur){
    float total=0.0;
    for(int y=-1;y<=1;y++) for(int x=-1;x<=1;x++){
        vec2 k=vec2(x,y);
        vec2 id=floor(p)+k;
        vec2 delta=fract(p)-k-hash22(id);
        float seed=hash12(id+17.0);
        float rad=blur*(0.26+0.66*seed);
        float d=length(delta)/rad;
        total+=smoothstep(0.42,1.0,seed)*(0.68*bell(d)+0.32*bell((d-0.81)*3.1));
    }
    return total;
}

vec3 specimen(vec2 p){
    vec2 q=p+0.062*vec2(fbm(p*2.6,4),fbm(p*2.6+71.0,4));
    float d=field(q);
    vec3 dye=debugDistance(d);
#if DEBUG_MODE == 1
    return dye;
#endif
    vec2 grad=vec2(field(q+vec2(0.002,0.0)),field(q+vec2(0.0,0.002)))-d;
    float key=dot(grad,KEY)/max(length(grad),0.0001);
    float haze=fbm(p*4.0,5);
    float tissue=fbm(q*43.0,3);
    float inside=1.0-smoothstep(-0.01,0.01,d);
    float lumen=0.39+0.29*key+0.28*haze;
    vec3 c=pow(dye,vec3(2.3))*mix(vec3(0.54,0.37,0.28),vec3(0.41,1.26,1.59),inside);
    c*=max(0.08,lumen+0.24*tissue);
    vec2 flow=vec2(cos(phase),sin(phase))*0.032;
    float motes=suspension(p*3.7+flow*2.0,0.36);
    float dust=suspension(p*14.0-flow*4.0,0.22);
    float speck=suspension(p*25.0+flow*6.0,0.15);
    c+=vec3(1.0,0.56,0.18)*(motes*0.12+dust*0.21+speck*0.49+0.003)*(1.0-inside);
    c+=vec3(0.004,0.010,0.019)*(0.9+haze);
    for(int j=0;j<2;j++){
        float s=float(j)*2.0-1.0;
        vec2 v=q-pole(s);
        c+=organelles(v,s,haze)*(1.0-smoothstep(-0.085,-0.035,d))*(1.0-smoothstep(0.49,0.69,length(v)));
    }
    // Refracted rim, scattered light and the white zero crossing
    float edgeLight=0.17+1.7*pow(abs(key),4.0)+0.45*key;
    float pores=0.6+0.75*valueNoise(q*116.0);
    c+=vec3(0.13,0.69,1.0)*edgeLight*pores*(bell((d+0.032)*152.0)+0.37*bell((d+0.046)*39.0));
    c+=vec3(1.0,0.53,0.19)*edgeLight*(0.36*bell((d-0.022)*115.0)+0.15*bell(d*13.0));
    c+=dye*dye*bell(d*82.0)*(1.4+edgeLight*3.0)*pores;
    return tonemapAgXPunchy(c*1.42*exp(-0.41*dot(p,p)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=TAU*fract(iTime/3.0);
    spread=0.58-0.18*cos(phase);
    vec3 c=vec3(0.0);
    for(int i=0;i<4;i++){
        vec2 offset=vec2(i%2,i/2)*0.5-0.25;
        c+=0.25*specimen((2.0*(fragCoord+offset)-iResolution.xy)/iResolution.y);
    }
#if DEBUG_MODE == 0
    c=linearToSrgb(c)+ditherTPDF(fragCoord,0);
#endif
    fragColor=vec4(c,1.0);
}
