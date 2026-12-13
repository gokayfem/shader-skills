// Foxfire • the answering grove
// @render time=0.71
const vec3 mint=vec3(0.055,1.0,0.64);
const vec3 sky=vec3(0.26,0.54,1.0);
const float rate=5.0;
float px;
float bell(float x){return exp(-x*x);}
float cover(float d){return 1.0-smoothstep(-px,px,d);}
float pulse(float delay){
    float t=mod(iTime-delay,3.0);
    return expImpulse(t,rate)*(1.0-smoothstep(2.5,3.0,t));
}
float grain(vec2 p){
    return valueNoise(p)*0.5+valueNoise(mat2(1.6,1.2,-1.2,1.6)*p)*0.32+valueNoise(p*4.3)*0.18;
}
vec3 forest(vec2 p){
    vec2 b=vec2(p.x+0.16*p.y,p.y);
    float mist=grain(b*vec2(3.7,0.88))*grain(p*2.0);
    vec3 c=sky*(0.008+0.25*mist)*bell((p.x+0.78)*1.32)*smoothstep(-0.9,1.0,p.y);
    for(int i=0;i<78;i++){
        vec2 h=hash22(vec2(i,23));
        vec2 q=p-(h-0.5)*vec2(4.0,2.3);
        float r=0.021+0.16*hash12(vec2(i,2));
        float d=length(q)/r;
        c+=mix(vec3(0.04,0.22,0.28),vec3(0.29,0.125,0.026),step(0.67,h.x))
            *(1.0-smoothstep(0.72,1.26,d))*(0.29+0.09*bell((d-0.87)*7.0))*h.y*h.y*grain(h*8.0);
    }
    return c;
}
// Wet skin. Parameterize by lateral angle, with wrinkles fanning out to the lip.
vec3 skin(vec2 q,float u,float v,float edge,float glow,float seed){
    float a=asin(clamp(q.x,-1.0,1.0));
    vec2 st=vec2(a*(1.0-0.29*v)+seed,v);
    float folds=grain(st*vec2(55.0,3.0));
    float mottling=grain(st*vec2(8.0,6.0));
    vec3 pores=valueNoiseD(q*98.0);
    float ridges=0.48*folds+0.52*mottling;
    vec3 n=normalize(vec3(q.x,1.4*v-0.15,u*sqrt(max(0.0,1.0-v*v)))+
        vec3((folds-0.5)*0.58,0.0,0.0)+vec3(pores.yz,0.0)*0.057);
    vec3 L=normalize(vec3(-0.72,0.72,0.24));
    float lambert=max(0.0,dot(n,L));
    float shine=max(0.0,dot(n,normalize(L+vec3(0,0,1))));
    vec3 pigment=mix(vec3(0.12,0.018,0.009),vec3(1.0,0.245,0.042),smoothstep(0.23,0.77,ridges));
    vec3 c=pigment*(0.056+lambert*1.24)*(0.42+pores.x);
    c+=sky*(0.15*pow(shine,10.0)+2.8*pow(shine,115.0)+
        1.2*exp(-abs(edge)*36.0)*(0.63-0.54*q.x));
    c+=vec3(1.0,0.53,0.14)*(0.35+glow*1.3)*exp(-v*6.0)*folds*2.0;
    c+=vec3(1.0,0.76,0.4)*(0.3+lambert)*smoothstep(0.7,0.81,pores.x*mottling+0.1);
    // Condensation with dark meniscus, focused crescent and reflected skylight
    for(int j=0;j<2;j++){
        vec2 cell=q*(j==0?9.0:26.0)+seed;
        vec2 h=hash22(floor(cell));
        vec2 b=(fract(cell)-0.25-h*0.5)/(0.076+0.16*h.y);
        b.y*=0.87;
        float d=length(b);
        float mask=(1.0-smoothstep(0.78,1.13,d))*smoothstep(0.6,0.72,h.x)*smoothstep(0.0,0.12,v);
        c=mix(c,c*(0.24+1.7*bell((d-0.69)*4.0)*max(0.0,-b.y))
          +sky*(4.0*bell(length(b-vec2(-0.32,0.43))*5.2)+0.2*bell((d-0.87)*9.0)),mask);
    }
    return c;
}
void fungus(inout vec3 c,vec2 p,vec2 center,float size,float tilt,float delay,float depth){
    vec2 q=(p-center)/size;
    q=mat2(cos(tilt),-sin(tilt),sin(tilt),cos(tilt))*q;
    float flash=pulse(delay+0.09);
    c+=mint*(0.008+flash*0.13)*exp(-dot(q,q*vec2(1.6,4.0)));
    if(abs(q.x)>1.1 || q.y>1.0)return;
    float seed=delay*17.0;
    float x=q.x;
    float y=q.y+0.033*sin(x*5.0+seed)+0.012*sin(x*12.0+seed)+0.006*sin(x*27.0);
    float u=sqrt(max(0.0,1.0-x*x));
    float top=u*(0.69+0.13*cos(x*4.0+seed*0.24));
    float r=length(vec2(x,y/depth));
    float a=atan(y/depth,abs(x)<0.000001?0.000001:x);
    float ripple=(0.007*sin(43.0*a+seed)+0.004*sin(81.0*a))*u;
    float rim=r-1.0+ripple;
    float light=pulse(delay+0.19*r);
    if(r<1.12){
        // Primary septa and shorter interleaved lamellae
        float phase=38.0*a+1.8*sin(4.0*a+seed)+1.2*sin(9.0*a+r*2.0)+2.6*r;
        float t=0.5+0.5*cos(phase);
        float split=smoothstep(0.32,0.91,r+0.15*sin(13.0*a));
        float f=mix(t,t*t+(1.0-t)*(1.0-t),split);
        float ribs=pow(max(0.0,f),5.0);
        ribs=mix(0.39,ribs,smoothstep(0.11,0.44,r*size/0.7));
        float scatter=0.46+0.72*grain(vec2(sin(a)*12.0,cos(a)*10.0+r*4.0));
        vec3 under=mint*(0.15+light*2.2)*(0.033+0.84*ribs)*scatter;
        // Grazing reflection along each pleat. Scattered light persists in the valleys.
        float veil=grain(vec2(sin(a)*18.0,cos(a)*17.0+r*19.0));
        float edge=bell((sin(phase-0.38))*5.0)*mix(t,1.0,split);
        under*=0.52+0.88*veil;
        under+=vec3(0.58,1.0,0.73)*edge*(0.13+1.41*light)*smoothstep(0.12,0.68,r*size)*scatter;
        under+=vec3(1.0,0.49,0.16)*(0.011+0.11*ribs)*r;
        under*=(0.23+0.77*smoothstep(0.02,0.4,r))*(1.0-0.82*smoothstep(0.86,1.0,r));
        under+=vec3(1.0,0.59,0.21)*(0.26+0.86*light)*bell((rim+0.024)*40.0)*scatter;
        c=mix(c,under,cover(rim*size*depth));
    }
    if(y>0.0 && abs(x)<1.012){
        float v=clamp((y-depth*u)/max(0.001,top-depth*u),0.0,1.0);
        float capD=max(abs(x)-1.0,(y-top)*max(0.18,u));
        vec3 cap=skin(q,u,v,top-y,flash,seed);
        cap+=vec3(1.0,0.71,0.34)*(0.42+flash)*bell((rim+0.02)*35.0);
        c=mix(c,cap,cover(size*capD)*cover(-size*depth*(rim+0.038)));
    }
    float h=max(0.0,-q.y);
    float w=0.073+0.087*exp(-h*10.0)+0.04*h*h/(1.0+h);
    float s=(x+0.13*sin(h*2.4+0.6*seed)-0.13*sin(0.6*seed))/w;
    if(abs(s)<1.3 && q.y<0.12){
        float joint=smoothstep(-0.035,0.106,q.y+0.097*s*s);
        float z=sqrt(max(0.0,1.0-s*s));
        float threads=grain(vec2(s*13.0+h*2.0,h*4.0));
        vec3 stem=vec3(0.52,0.25,0.09)*(0.26+0.18*z-0.21*s)*(0.28+threads*1.2);
        stem*=smoothstep(0.0,0.49,h);
        stem+=mint*(0.06+1.8*pulse(delay-h*0.15))*exp(-h*1.7)*(1.2-0.93*z)*threads*1.8;
        stem+=sky*0.21*bell((s+0.86)*9.0)*threads;
        stem*=smoothstep(-0.74,-0.3,p.y);
        stem=mix(stem,c,0.97*joint);
        c=mix(c,stem,cover(size*max(q.y+0.097*s*s-0.103,(abs(s)-1.0)*w)));
    }
}
float hill(float x){return -0.73+0.09*sin(3.0*x)+0.13*grain(vec2(x*5.0,5.3));}
void bed(inout vec3 c,vec2 p){
    if(p.y>0.0)return;
    float y=p.y-hill(p.x);
    float spill=pulse(0.57)*bell((p.x+0.12)*1.8)+pulse(1.1)*bell((p.x-0.76)*3.5)+pulse(1.58)*bell((p.x+0.89)*5.0);
    vec3 tint=vec3(0.29,0.38,0.34)+mint*spill*1.6;
    c=mix(c,tint*0.055*grain(p*40.0),cover(y));
    for(int j=0;j<13;j++){
        float layer=float(j)/12.0;
        float scale=mix(24.0,10.0,layer);
        float id=floor(p.x*scale)+float(j)*51.0;
        for(int k=-2;k<=2;k++){
            float key=id+float(k);
            vec2 h=hash22(vec2(key,4.7));
            float x=(key-float(j)*51.0+h.x)/scale;
            float height=0.052+0.13*h.y*h.y+0.07*layer;
            float v=(p.y-hill(x)+layer*0.52+0.034*h.x)/height;
            if(v<0.0 || v>1.1)continue;
            float b=(p.x-x)*scale+0.21*sin(12.0*x+v*3.0)+0.094*v*sin(6.283185*iTime/3.0+4.0*x)+(h.x-0.5)*1.5*v*v;
            float width=0.016+0.32*sin(3.14159*min(v,1.0));
            float d=max((abs(b)-width)/scale,(v-1.0)*height);
            float lit=(0.09+0.94*v*v)*(0.15+0.85*h.x);
            vec3 leaf=mix(vec3(0.076,0.17,0.025),vec3(0.32,0.21,0.035),h.y)*tint;
            leaf*=lit*(0.55+0.54*smoothstep(-0.04,0.0,b)+0.47*bell(b*42.0));
            leaf+=tint*lit*0.21*bell(d*460.0);
            leaf*=0.16+0.84*bell((layer-0.18)*3.6);
            leaf*=1.0-0.86*bell((p.x-0.06+layer*0.2)*12.0)*bell(layer*6.0);
            c=mix(c,leaf,1.0-smoothstep(-px-layer*layer*0.034,px+layer*layer*0.034,d));
        }
    }
}
// Spores rise on the same clock. Fade out before wrapping to their origin.
vec3 drift(vec2 p){
    vec3 light=vec3(0.0);
    for(int i=0;i<65;i++){
        vec2 h=hash22(vec2(i,98));
        float t=fract(iTime/3.0+h.x);
        vec2 q=p-vec2(3.52*(h.y-0.5)+0.097*sin(6.283185*t+float(i)),1.91*t-0.8);
        float d=length(q)/(0.0029+0.009*h.x*h.x);
        float scatter=pulse(0.41+0.24*length(p-vec2(-0.26,0.15)));
        light+=(sky*0.09+mint*scatter*0.77)*bell(d)*bell((t-0.5)*5.0)*smoothstep(0.0,0.1,min(t,1.0-t));
    }
    return light;
}
// Curved moss setae, with swollen tips and a shaded side.
void capsules(inout vec3 c,vec2 p){
    if(p.y>0.02)return;
    for(int j=0;j<26;j++){
        vec2 h=hash22(vec2(j,46));
        float x=(j<14?-1.31:1.27)+(h.x-0.5)*0.63;
        float height=0.12+0.24*h.y;
        float v=clamp((p.y-hill(x)+0.07)/height,0.0,1.0);
        float sway=0.019*sin(iTime*6.2831853/3.0+x*5.0);
        float b=p.x-x-(0.22*(h.x-0.5)+sway)*v*v;
        float y=p.y-hill(x)+0.07-height;
        float radius=0.008+0.006*h.y;
        float tube=max(abs(b)-0.003,y);
        vec2 tip=vec2(b+(0.48+0.54*h.x)*y,0.45*y);
        float d=length(tip)-radius;
        vec3 glow=vec3(0.76,0.29,0.065)+mint*pulse(x<0.0?1.58:1.1);
        vec3 stalk=glow*(0.043+0.33*v*v)*(0.52+0.5*h.x);
        c=mix(c,stalk,cover(tube)*smoothstep(0.0,0.3,v));
        c=mix(c,glow*(0.06+0.24*bell((tip.x/radius+0.55)*3.5)+0.62*bell(length(tip/radius-vec2(-0.4,0.45))*4.0)),cover(d));
    }
}
vec3 sampleGrove(vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    px=1.25/iResolution.y;
    vec3 c=forest(p)+drift(p);
    capsules(c,p);
    fungus(c,p,vec2(1.04,-0.055),0.445,-0.32,0.79,0.275);
    fungus(c,p,vec2(-0.27,0.215),0.816,0.19,0.27,0.42);
    fungus(c,p,vec2(-1.205,-0.319),0.245,0.38,1.38,0.22);
    bed(c,p);
    c*=1.3*exp(-0.27*dot(p,p));
    return tonemapAgX(c);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0.0);
    for(int i=0;i<4;i++){
        vec2 offset=vec2(i%2,i/2)*0.5-0.25;
        c+=0.25*sampleGrove(fragCoord+offset);
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.0);
}
