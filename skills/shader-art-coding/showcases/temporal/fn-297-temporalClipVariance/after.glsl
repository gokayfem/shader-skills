// Peacock • a breeze in the aviary
// @render time=0.18
const float CLIP_WIDTH=0.92;
const float LAG=0.16;
const float HISTORY=0.39;
const float TAU_F=6.2831853;
float sqF(float a){return a*a;}
float bell(float a){return exp(-a*a);}
mat2 basisF(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}

// Distant leaves and sun through the canopy, integrated over a soft aperture.
vec3 garden(vec2 p){
    float sun=bell((p.x+1.08)*1.14)*bell((p.y-0.85)*1.28);
    float hedge=valueNoise(2.8*p+4.0)+0.43*valueNoise(6.4*p);
    vec3 c=vec3(0.001,0.003,0.007)+vec3(0.004,0.038,0.042)*sqF(hedge)
          +vec3(0.32,0.133,0.032)*sun*hedge;
    for(int i=0;i<42;i++){
        vec2 r=hash22(vec2(i,35));
        float d=length(p-(r-0.5)*vec2(4,2.4));
        float size=0.105+0.076*sin(3.8*float(i));
        float blur=0.026+0.055*abs(cos(float(i)));
        c+=(vec3(0.95,0.61,0.16)*sun+vec3(0.006,0.028,0.022))
           *(1.0-smoothstep(size-blur,size+blur,d))*(0.4+0.24*bell((size-d)/blur));
    }
    return c;
}
// The pigment boundaries are laid out in the material coordinates of the vane.
vec3 eyespot(vec2 p,float shift,float grain){
    float x=p.x,y=p.y;
    float r=length(vec2(x*(1.0+0.23*y),0.82*y))+grain;
    float notch=0.124*bell(10.0*x)*smoothstep(0.0,0.16,-y);
    float inner=length(vec2(x,0.89*y-0.016))+notch+grain;
    vec3 blue=mix(vec3(0.002,0.022,0.34),vec3(0.006,0.31,1.13),shift);
    vec3 c=mix(vec3(0.002,0.001,0.019),blue,smoothstep(0.161,0.186,inner));
    c=mix(c,vec3(0.003,0.48,0.43),smoothstep(0.219,0.268,r+0.028*y));
    c=mix(c,vec3(0.013,0.081,0.028),smoothstep(0.274,0.292,r));
    vec3 bronze=mix(vec3(0.24,0.056,0.012),vec3(0.92,0.54,0.071),shift);
    c=mix(c,bronze,smoothstep(0.288,0.31,r));
    c*=1.0-0.79*smoothstep(0.348,0.411,r-0.082*y);
    vec3 green=mix(vec3(0.065,0.16,0.009),vec3(0.004,0.38,0.24),shift);
    c=mix(c,green,smoothstep(0.399,0.439,r-0.082*y));
    c+=vec3(0.9,0.55,0.057)*bell((r-0.48-0.05*y)*75.0);
    return c;
}
vec3 feather(vec2 uv,float a,vec3 bg,float px){
    vec2 p=basisF(1.14)*(uv-vec2(0.205,-0.036));
    float y=p.y;
    float lift=smoothstep(-2.3,0.95,y);
    p.x+=0.084*y*y+lift*0.145*sin(a-1.08*y);
    p.y+=0.026*cos(a+2.5*p.x);
    y=p.y;
    float x=abs(p.x),side=sign(p.x);
    if(x>0.86||y>1.04)return bg;
    // Bent growth lines. Motion increases away from the rachis.
    float sweep=0.76+1.06*x+1.57*sqF(max(0.0,y));
    float root=y-x*sweep;
    float wave=sin(13.0*root+5.0*y+side);
    float r=root+0.014*wave+0.005*sin(35.0*root+side*7.0*x)
           +x*0.029*sin(8.0*y+side+2.0*a)+0.009*valueNoise(p*12.0);
    float f=r*29.0;
    float k=floor(f+0.5), u=f-k;
    vec2 h=hash22(vec2(k,side));
    float bundle=valueNoise(vec2(k*0.29,side));
    float spread=0.495+0.165*bundle+0.13*h.x-0.081*max(-r-1.2,0.0);
    float endD=min(spread-x,0.801-y+0.089*h.y-0.55*x*x+0.082*bundle);
    if(endD<0.0)return bg;
    float taper=smoothstep(0.0,0.19,endD);
    float dense=smoothstep(-1.18,-0.64,r)*(1.0-smoothstep(0.52,0.89,y));
    float aa=px*29.0*length(vec2(sweep+1.06*x,1.0-3.14*x*max(y,0.0)));
    float w=mix(0.083+0.092*h.y,0.488,dense)*taper;
    float coverage=fillAA(abs(u)-w,aa);
    coverage=mix(coverage,2.0*w,smoothstep(0.45,1.04,aa));
    // Narrow spine, translucent lateral hooks, self-shadow on the far side.
    float rib=bell((u+0.042)/(0.072+0.37*aa));
    float flank=bell((u-0.11)/0.089);
    float hooks=valueNoise(vec2((x+0.45*y)*153.0-2.3*abs(u),k));
    float sheen=0.5+0.5*sin(8.0*p.x-4.4*y+1.0*sin(a)+1.8*h.x+1.7*hooks);
    float key=bell((p.x+0.21-0.18*y+0.13*sin(a))*4.7);
    float rim=bell((p.x-0.38+0.09*sin(a))*8.4);
    float grain=0.017*(h.y-0.5)+0.013*(hooks-0.5);
    vec3 pigment=eyespot(p,sheen,grain);
    vec3 col=pigment*(0.23+2.8*key+1.25*rim+0.36*bell(y*4.0))
            *(0.47+0.89*h.x)*(0.36+1.26*hooks)*(1.0-0.75*flank);
    col+=rib*(0.04+key+0.42*rim)*(pigment*1.6+vec3(0.14,0.095,0.045)*h.x);
    col+=vec3(1.8,0.79,0.13)*rib*bell((p.x+0.55)*9.0)*(0.14+1.7*h.y);
    float width=0.024*clamp(-y-0.34,0.0,1.0);
    col*=1.0-0.82*bell((p.x-width)*52.0)*smoothstep(0.0,0.01,width);
    vec3 c=mix(bg,col,coverage*smoothstep(0.0,0.04,endD));
    float q=p.x/(width+0.0005);
    float stria=valueNoise(vec2(q*6.0,y*16.0));
    vec3 stem=vec3(0.33,0.146,0.042)*(0.09+0.71*bell((q+0.54)*1.65)+0.25*stria)
             +vec3(1.38,0.94,0.42)*bell((q+0.61)*5.4)*(0.42+stria);
    return mix(c,stem,fillAA(x-width,px)*smoothstep(0.0,0.004,width));
}
// Rotated four-point pixel footprint keeps narrow shafts visible in motion.
vec3 sampleVane(vec2 p,float a,float px){
    vec3 b=garden(p);
    vec2 d=vec2(0.375,0.125)*px, e=vec2(-d.y,d.x);
    return 0.25*(feather(p+d,a,b,px*0.58)+feather(p-d,a,b,px*0.58)
                +feather(p+e,a,b,px*0.58)+feather(p-e,a,b,px*0.58));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float a=TAU_F*fract(iTime/3.0),px=2.0/iResolution.y;
    vec3 m=vec3(0),s=vec3(0),now=vec3(0);
    for(int i=-1;i<=1;i++)for(int j=-1;j<=1;j++){
        vec2 tap=uv+px*vec2(i,j);
        vec3 c=sampleVane(tap,a,px);
        if(i==0&&j==0)now=c;
        m+=c/9.0;
        s+=c*c/9.0;
    }
    vec3 h=sampleVane(uv,a-LAG,px);
    vec3 sigma=sqrt(max(s-m*m,vec3(0)));
    vec3 clean=temporalClipVariance(h,m,sigma,CLIP_WIDTH);
    vec3 color=mix(now,clean,HISTORY*exp(-2.8*length(clean-now)));
    fragColor=vec4(linearToSrgb(tonemapAgX(color*vignette(uv,2.6)))+ditherTPDF(fragCoord,0),1);
}
