// Birdwatcher | last light
// @render time=0.75
const float OPEN=0.40, CLOSED=0.095, HEIGHT=0.555;
const float EXPOSURE=1.15;
#define AA 3
float bell(float x){return exp(-x*x);}
float cover(float d,float w){return 1.0-smoothstep(-w,w,d);}
float grain(vec2 p){return valueNoise(p)-0.5;}
vec2 perp2(vec2 p){return vec2(-p.y,p.x);}

// Asymmetric orbital rim, lower tear duct at the nasal corner.
vec2 margins(vec2 p,float blink){
    vec2 a=p;
    a.y+=0.026*sin(4.1*p.x+0.9)+blink*(1.0-0.65*p.x*p.x);
    vec2 b=p;
    b.y+=0.055*sin(3.8*p.x+1.8)-0.045*p.x;
    return vec2(length(a-vec2(0.02,-0.82))-1.56,
                length(b-vec2(0.0,0.85))-1.54);
}

// Each follicle owns a curved taper. Evaluate nearby roots in short, dense layers.
vec3 hair(vec2 p,float rim,float px,float light){
    float patchTone=grain(p*4.0)+0.5*grain(p*11.0);
    float focus=smoothstep(0.25,0.72,rim);
    vec3 tint=mix(vec3(0.09,0.058,0.043),vec3(0.66,0.36,0.17),
        smoothstep(-0.32,0.18,patchTone+0.17*sin(9.0*p.x+5.0*p.y)));
    vec3 c=tint*0.24;
    for(int layer=0;layer<5;layer++){
        float scale=31.0-4.5*float(layer);
        vec2 v=p*scale+float(layer)*38.0;
        for(int j=-2;j<=2;j++)for(int i=-2;i<=2;i++){
            vec2 id=floor(v)+vec2(i,j);
            vec2 seed=hash22(id);
            vec2 off=v-id-seed;
            vec2 root=p-off/scale;
            vec2 dir=normalize(vec2(1.12*root.x+0.55,root.y*1.8)+vec2(0.01,0.001));
            float angle=0.48*grain(root*8.0)+0.32*(seed.x-0.5)-0.42*root.y;
            dir=normalize(dir+angle*perp2(dir));
            float x=dot(off,dir);
            float y=dot(off,perp2(dir))+0.075*x*x*(seed.y-0.4);
            float s=x/(1.2+0.75*seed.y);
            float width=(0.12-0.019*float(layer))*(1.0-s);
            float blur=scale*(px*0.62+0.005*focus);
            float mask=cover(abs(y)-width,blur)*smoothstep(-0.24,0.14,s)*cover(s-0.87,0.13);
            float shine=hash12(id+85.0);
            vec3 strand=mix(tint,vec3(1.0,0.81,0.55),smoothstep(0.96,1.04,shine));
            c=mix(c,strand*(0.11+0.65*shine*shine)*(0.36+0.92*s),mask*min(1.0,0.13/blur));
        }
    }
    return c*(0.33+light*(0.95-0.45*p.x+0.38*p.y))*smoothstep(0.02,0.16,rim);
}

vec3 stroma(vec2 q,float s,float light){
    float r=length(q);
    vec2 u=q/max(r,0.001);
    // Carry radial features with opening tissue.
    q=u*(0.38+0.64*s);
    vec2 v=u+perp2(u)*(0.046*grain(q*8.0)+0.025*grain(q*23.0));
    float fold=grain(v*15.0+s*2.0)+0.45*grain(v*39.0+s*4.0);
    float collar=s-0.24-0.17*fold-0.06*grain(q*52.0);
    float coarse=grain(v*32.0+u*s*6.0);
    float fiber=grain(v*96.0+u*s*13.0);
    float pore=grain(q*67.0)+0.54*grain(q*138.0);
    float ridges=sin(75.0*s+fold*8.0+pore*2.0);
    float relief=0.62*coarse+0.38*fiber+0.5*pore+0.42*fold+0.09*ridges*s;
    vec3 tissue=mix(vec3(0.29,0.065,0.011),vec3(0.67,0.34,0.064),
             smoothstep(-0.19,0.05,collar));
    tissue=mix(tissue,vec3(0.14,0.39,0.29),smoothstep(0.31,0.86,s+0.26*fold));
    tissue*=exp2(2.4*relief)*(1.0+0.68*bell(collar/0.042));
    tissue*=1.0-0.78*smoothstep(0.23,0.55,grain(v*24.0+s*9.0)+0.28*pore)*bell(collar/0.18);
    tissue*=smoothstep(0.008,0.071,s+0.023*pore)*cover(r-0.95+0.035*fold,0.12);
    return tissue*(0.46+0.85*light)*(max(0.0,0.88+0.55*q.x-0.6*q.y));
}

// Curved sky reflection. Project the reflected direction onto a distant treeline.
vec3 sky(vec3 R,float light,float t){
    vec2 p=vec2(atan(R.x,R.z+0.00001),R.y);
    float h=p.y-0.13-0.16*grain(vec2(p.x*5.0,4.0))-0.13*grain(p*15.0)-0.056*grain(p*52.0);
    vec3 c=mix(vec3(1.4,1.21,0.99),vec3(0.45,0.85,1.45),smoothstep(0.14,0.61,p.y));
    float trees=smoothstep(-0.028,0.026,h+0.05*grain(p*83.0));
    // Two depths of leafy canopy with small windows of sky.
    vec2 canopy=p*vec2(2.6,2.0);
    float branch=grain(canopy+21.0)+0.53*grain(canopy*3.1)+0.32*grain(canopy*7.5);
    float leaves=grain(p*42.0)+0.67*grain(p*78.0);
    float crown=p.y-0.245-0.52*branch-0.12*leaves+0.12*bell((p.x+0.25)/0.32);
    trees*=0.045+0.955*smoothstep(-0.035,0.04,crown);
    vec2 sun=p-vec2(-0.32+0.17*sin(t),0.355+0.05*cos(t));
    float d=length(sun);
    c*=0.54+1.85*light;
    c+=vec3(1.0,0.72,0.35)*light*(185.0*cover(d-0.046,0.012)+9.0*bell(d/0.18));
    return c*trees+vec3(1.0,0.52,0.18)*light*0.87*bell(d/0.33);
}

vec3 study(vec2 p,float t,float px){
    p=mat2(0.984,-0.178,0.178,0.984)*p+vec2(-0.09,0.0);
    float light=0.5+0.5*cos(t);
    vec2 m=margins(p,0.032*light);
    float lid=opIntersect(m.x,m.y)+0.016*bell((m.x-m.y)/0.058)+0.003*grain(25.0*p);
    vec2 q=p-vec2(0.078*sin(t-0.24)-0.09,0.015*cos(t));
    float r=length(q);
    // The two circle centres are +/- k. Hold the tips fixed during dilation.
    float w=mix(OPEN,CLOSED,0.5+0.5*cos(t-0.48));
    float k=(HEIGHT*HEIGHT-w*w)/(2.0*w);
    float pupil=opIntersect(length(q-vec2(k,0))-k-w,length(q+vec2(k,0))-k-w);
    float b=k*abs(q.x)/max(r,0.001);
    float inner=sqrt(b*b+HEIGHT*HEIGHT)-b;
    float s=(r-inner)/(1.02-inner);
    // A narrow pigmented sphincter follows the actual intersection boundary.
    vec3 band=vec3(0.091,0.031,0.008)*(0.78+light+0.38*grain(q*53.0));
    vec3 iris=mix(band,stroma(q,s,light),smoothstep(0.009,0.044,pupil));
    vec3 c=mix(iris,vec3(0.0018,0.0011,0.0009),cover(pupil,0.72*px));
    float shade=smoothstep(-0.018,0.62,-m.x+0.09*p.x);
    c*=mix(0.028,1.0,shade)*smoothstep(-0.01,0.25,-m.y);
    vec3 N=normalize(vec3(q,sqrt(max(0.001,1.58-r*r))));
    vec3 R=reflect(vec3(0,0,-1),N);
    float fresnel=0.028+0.91*pow(max(0.0,1.0-N.z),5.0);
    c+=fresnel*sky(R,light,t)*smoothstep(0.0,0.34,-m.x)*cover(r-1.01,0.12);
    c+=vec3(0.06,0.14,0.17)*bell((r-0.94)/0.083)*max(0.0,-q.y);
    // Grazing light scattered by the limbus.
    c+=vec3(0.28,0.53,0.48)*bell((r-0.98)/0.047)*bell((q.y+0.1)/0.39)*light*shade;
    float pebble=grain(p*62.0)+0.5*grain(p*128.0);
    float bead=grain(p*12.0);
    float wet=bell((lid-0.009+0.003*pebble)/0.005);
    float lip=bell((lid-0.031+0.007*bead)/0.013);
    vec3 skin=vec3(0.024,0.014,0.012)*exp2(1.8*pebble);
    skin+=vec3(0.68,0.77,0.86)*(wet+0.19*lip)*(0.025+smoothstep(-0.02,0.46,bead+0.19*pebble))*(0.52-0.48*p.y);
    skin+=vec3(0.31,0.41,0.48)*bell((lid+0.009)/0.008)*max(-p.y,0.0);
    c=mix(c,skin,smoothstep(-0.016,0.002,lid));
    if(lid>0.012){
        float fringe=grain(p*28.0)+0.52*pebble;
        c=mix(c,hair(p,lid,px,light),smoothstep(0.056,0.112,lid+0.047*fringe));
    }
    return c*cover(length(p)-1.65,0.98);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 sum=vec3(0);
    for(int i=0;i<AA;i++)for(int j=0;j<AA;j++){
        vec2 sub=(vec2(i,j)+0.5)/float(AA)-0.5;
        vec2 p=(2.0*(fragCoord+sub)-iResolution.xy)/iResolution.y;
        vec3 col=study(p,6.2831853*fract(iTime/3.0),2.0/iResolution.y);
        sum+=tonemapAgXPunchy(col*EXPOSURE);
    }
    fragColor=vec4(linearToSrgb(sum/float(AA*AA))+ditherTPDF(fragCoord,0),1.0);
}
