// Tarocco — transmitted light study
// @render time=0.4
const float MAJORANT=6.0;
const float RADIUS=0.88;
const float SOURCE_SWING=0.54;
const int AA=2;
float phase;
int errors=0;

// Condition on the number of events. Integrate independent uniform
// event depths by quadrature before multiplying their expected weights.
vec3 transmit(vec3 pigment,float cloud){
    vec3 w=vec3(0.0);
    for(int j=0;j<4;j++){
        float z=(float(j)+0.5)*0.25;
        vec3 s=pigment*(0.76+0.24*cos(5.0*z+cloud));
        for(int k=0;k<3;k++)w[k]+=0.25*ratioTrackNullWeight(s[k],MAJORANT,errors);
    }
    vec3 term=vec3(exp(-MAJORANT)),sum=term;
    for(int n=1;n<=22;n++){
        term*=w*MAJORANT/float(n);
        sum+=term;
    }
    return sum;
}

// Nearest two juice vesicle axes
vec4 sacs(vec2 p){
    vec2 d=vec2(9.0),v=vec2(0.0);
    for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){
        vec2 g=vec2(i,j);
        vec2 q=g+0.08+0.84*hash22(floor(p)+g)-fract(p);
        float l=dot(q,q);
        if(l<d.x){d=vec2(l,d.x);v=q;}
        else d.y=min(d.y,l);
    }
    return vec4(sqrt(d),v);
}
float wave(vec2 p){
    vec2 v=vec2(cos(phase),sin(phase));
    return fbm(p*2.3+v*SOURCE_SWING,3)+0.32*gradientNoise(p*6.0-v*0.7);
}
float outline(vec2 p){
    return length(p)+0.019*fbm(3.0*p,5)+0.003*gradientNoise(42.0*p);
}
vec3 fruit(vec2 p,float rim,float lime,out vec3 filterLight){
    float rough=fbm(p*19.0,4),grain=gradientNoise(p*116.0);
    vec2 q=p+0.026*vec2(fbm(p*3.0,4),fbm(p*4.0+12.0,4));
    float r=length(q);
    float a=atan(q.y,q.x+0.000001);
    float h=a*(11.0-lime*2.0)+0.74*sin(5.0*a)+0.44*sin(3.0*a)+0.22*rough;
    float sector=floor(h/6.2831853);
    float seam=abs(sin(h*0.5))*r/5.5;
    float inner=r-0.085-0.022*cos(h)-0.024*sin(7.0*a)-0.02*rough;
    float outer=0.896-rim+0.017*rough-0.018*cos(h)+0.022*sin(a*5.0);
    float edge=min(min(seam-0.006-0.002*lime,inner),outer);
    float pulp=smoothstep(-0.003,0.008,edge+0.005*grain);
    // Local axes turn with the individual carpels.
    float angle=(sector+0.5)*6.2831853/(11.0-2.0*lime);
    vec2 axis=vec2(cos(angle),sin(angle));
    vec2 uv=vec2(dot(q,axis),dot(q,vec2(-axis.y,axis.x)));
    uv.y/=0.76+0.45*uv.x;
    vec2 grid=uv*vec2(10.0,34.0)+0.49*rough+0.26*fbm(p*8.0,3);
    vec4 b=sacs(grid);
    float cell=hash12(floor(grid)+floor(fract(grid)+b.zw));
    float gap=b.y-b.x;
    float wall=exp(-10.0*gap);
    float blood=smoothstep(-0.39,0.37,fbm(q*4.7,4)+0.33*rough+0.22*cos(angle*4.0)+0.24*r);
    vec3 pigment=mix(vec3(0.16,3.2,6.0),vec3(3.46,5.96,6.0),blood);
    pigment=mix(pigment,vec3(2.1,1.45,5.76)+vec3(1.1,0.6,0.2)*blood,lime);
    pigment*=0.67+0.33*cell;
    vec3 flesh=transmit(pigment,rough*4.0+cell*5.0);
    flesh*=0.65+0.55*smoothstep(0.0,0.03,edge);
    flesh*=1.0-0.44*wall+0.14*grain+0.25*b.z;
    float peel=smoothstep(0.943,0.968,rim+0.017*rough+0.008*grain);
    float pore=sacs(p*53.0).x;
    float pits=exp(-38.0*pore*pore);
    vec3 pith=mix(vec3(0.57,0.32,0.105),vec3(0.49,0.57,0.2),lime)
        *(0.7+0.49*rough+0.32*grain-0.38*pits);
    pith*=0.67+0.38*smoothstep(0.0,0.04,-edge);
    vec3 skin=mix(vec3(0.44,0.064,0.001),vec3(0.073,0.18,0.004),lime)
        *(0.73+0.46*grain-0.47*pits);
    // Fine filaments follow each segment, fading into its central stem.
    float fiber=gradientNoise(uv*vec2(15.0,125.0)+rough*0.9);
    flesh*=1.0+fiber*0.3;
    flesh+=vec3(0.12,0.05,0.012)*(1.0-smoothstep(0.0,0.055,seam))*max(0.0,fiber+0.4);
    vec3 col=mix(mix(pith,flesh,pulp),skin,peel);
    filterLight=mix(0.1*col,flesh,pulp);
    // Relief in units of slice radius, with rolled cut edge.
    float height=mix(0.003*rough+0.0016*grain-0.002*pits,
        0.004*sqrt(max(0.0,gap))+0.0015*cell+0.0006*grain+0.004*rough,pulp);
    height-=0.015*smoothstep(0.971,1.013,rim);
    vec2 slope=vec2(dFdx(height),dFdy(height))*iResolution.y*RADIUS*0.5;
    vec3 n=normalize(vec3(-slope,1.0));
    vec3 lamp=normalize(vec3(-0.85,0.44+0.19*sin(phase),0.61));
    float spec=max(dot(n,normalize(lamp+vec3(0,0,1))),0.0);
    float lit=max(dot(n,lamp),0.0);
    float shine=pow(spec,62.0)*0.16+pow(spec,146.0)*1.9;
    col*=mix(0.38+1.1*lit,0.74+0.42*lit,pulp);
    col+=vec3(1.0,0.91,0.75)*shine*(0.08+0.92*pulp*smoothstep(-0.3,0.46,fbm(p*6.5,3)));
    return col;
}
float caustic(vec2 p){
    float w=wave(p);
    return 0.23+0.55*smoothstep(-0.32,0.47,w)+1.46*exp(-53.0*w*w);
}
// Almond-shaped seed, partially submerged. Narrow end faces the core.
vec3 seed(vec3 c,vec2 p,vec2 center,float tilt){
    vec2 axis=normalize(center);
    vec2 v=p-center;
    vec2 st=vec2(dot(axis,v),dot(vec2(-axis.y,axis.x),v));
    st.y+=tilt*st.x;
    st/=vec2(0.091,0.039);
    st.y/=max(0.45,1.0+0.32*st.x);
    float d=length(st);
    float h=sqrt(max(0.0,1.0-d*d));
    vec2 l=vec2(dot(axis,vec2(-0.85,0.53)),dot(axis,vec2(0.53,0.85)));
    float lit=clamp(dot(st,l)*0.68+0.58*h,0.0,1.0);
    float flute=gradientNoise(vec2(st.x*2.0,st.y*12.0));
    vec3 ivory=vec3(0.96,0.71,0.34)*(0.24+lit+0.09*flute);
    ivory+=vec3(1.2)*exp(-65.0*dot(st-l*0.42,st-l*0.42));
    c*=1.0-0.68*exp(-4.0*abs(d-1.0));
    return mix(c,ivory,1.0-smoothstep(0.89,1.06,d));
}
vec3 dew(vec3 c,vec2 p,float scale){
    vec2 g=p*scale;
    vec2 id=floor(g);
    vec2 v=fract(g)-0.5-0.4*(hash22(id)-0.5);
    float size=0.024+0.266*pow(hash12(id+2.21),4.0);
    vec2 u=v/size;
    float f=length(u);
    float aa=scale/(size*iResolution.y);
    vec2 l=vec2(-0.84,0.54);
    float x=dot(l,u);
    float spec=exp(-52.0*dot(u-l*0.48,u-l*0.48));
    vec3 drop=c*(0.23+0.4*smoothstep(-0.1,0.8,-x))+vec3(0.52,0.82,1.0)*
      (spec*2.7+0.45*exp(-22.0*abs(f-0.8))*max(-x,0.0));
    c*=1.0-0.75*exp(-2.0*dot(u+0.65*l,u+0.65*l));
    return mix(c,drop,1.0-smoothstep(0.97-aa,1.0+aa,f));
}
vec3 sampleTray(vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.0);
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec2 p=(uv-vec2(0.485,-0.05))/RADIUS;
    vec2 q=mat2(0.8,0.6,-0.6,0.8)*(uv-vec2(-0.742,0.162))/vec2(0.709,0.681);
    float r=outline(p),s=outline(q);
    vec3 ft,bt;
    vec3 front=fruit(p,r,0.0,ft);
    vec3 back=fruit(q,s,1.0,bt);
    front=seed(front,p,vec2(0.245,0.213),0.19);
    front=seed(front,p,vec2(-0.086,-0.264),-0.21);
    float light=caustic(uv*0.65);
    vec2 source=vec2(-0.25+0.52*cos(phase),0.48+0.25*sin(phase));
    light*=1.36/(1.0+0.53*dot(uv-source,uv-source));
    vec3 bg=vec3(0.009,0.042,0.051)*(0.83+0.68*fbm(uv*9.0,5)+0.22*gradientNoise(uv*120.0));
    bg*=0.35+light;
    bg=dew(dew(bg,uv,4.6),uv+1.0,15.0);
    bg*=0.15+0.85*smoothstep(1.0,1.17,s);
    float lower=1.0-smoothstep(0.996,1.004,s);
    vec3 col=mix(bg,back*light,lower);
    col*=0.09+0.91*smoothstep(1.0,1.19,r);
    // Diffuse fill and forward scatter soften the lower silhouette.
    float overlap=1.0-smoothstep(0.92,1.075,s);
    front*=mix(vec3(1.0),0.23+0.57*bt,overlap*(1.0-smoothstep(0.89,0.984,r)));
    front+=ft*0.14;
    col=mix(front*(0.28+1.55*light),col,smoothstep(0.997,1.003,r));
    col*=1.06-0.18*dot(uv,uv);
    return tonemapAgX(col);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 col=vec3(0.0);
    for(int j=0;j<AA;j++)for(int i=0;i<AA;i++){
        vec2 offset=(vec2(i,j)+0.5)/float(AA)-0.5;
        col+=sampleTray(fragCoord+offset)/float(AA*AA);
    }
    col=linearToSrgb(max(vec3(0.0),mix(vec3(dot(col,vec3(0.21,0.72,0.07))),col,1.14)));
    fragColor=vec4(errors>0?vec3(1.0,0.0,1.0):col,1.0);
}
