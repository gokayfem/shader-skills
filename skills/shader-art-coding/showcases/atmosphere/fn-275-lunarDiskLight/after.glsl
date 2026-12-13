// THE PALE EYE | compressed phase survey
// @render time=0.52
#define DEBUG_MODE 0 // 6 direct irradiance
const float radius=0.732;
const float tilt=-0.424;
const float opening=0.216;
float band(float x,float a,float b,float w){
    return smoothstep(a-w,a+w,x)*(1.0-smoothstep(b-w,b+w,x));
}
// Normal optical depth. Narrow resonances sit in a diffuse sheet of dust.
float ice(float r,float w){
    if(r<1.08||r>2.45)return 0.0;
    float grain=valueNoise(vec2(r*163.0,3.0));
    float fine=valueNoise(vec2(r*54.0,19.0));
    float tau=0.012*band(r,1.13,2.41,0.045)
        +0.064*band(r,1.25,1.49,0.026)
        +0.29*band(r,1.49,1.86,w)
        +0.39*band(r,1.62,1.79,w)
        +0.13*band(r,1.93,2.215,w)
        +0.044*band(r,2.25,2.29,w)
        +0.11*band(r,2.34,2.348,w);
    tau*=1.0-0.93*band(r,2.135,2.157,w)-0.74*band(r,1.58,1.596,w);
    return tau*(0.16+grain*grain+0.9*fine);
}
vec3 clouds(vec3 n,float t,vec3 pole){
    // Advect local longitude into an elliptical vortex in the north temperate jet.
    vec2 p=vec2(n.x,dot(n,pole));
    p.x+=0.026*n.z*sin(t+4.0*p.y);
    vec2 eye=vec2(0.35,0.49);
    vec2 v=(p-eye)*vec2(1,1.85);
    float d=length(v);
    float a=5.8*exp(-16.0*d*d)+0.13*sin(t)*exp(-23.0*d*d);
    p=eye+mat2(cos(a),sin(a),-sin(a),cos(a))*v/vec2(1,1.85);
    float eddies=fbm(p*7.0,6);
    float y=p.y+0.066*eddies+0.009*fbm(p*32.0,4);
    float bands=fbm(vec2(p.x*2.5,y*19.0),6,2.08,0.62);
    float wisps=fbm(vec2(p.x*12.0,y*115.0),4);
    float k=0.18*sin(y*24.0)+bands+0.25*wisps+0.18*eddies;
    vec3 gas=mix(vec3(0.009,0.035,0.084),vec3(0.062,0.34,0.42),smoothstep(-0.43,0.22,k));
    gas=mix(gas,vec3(0.47,0.78,0.77),smoothstep(0.08,0.59,k));
    float storm=1.0-smoothstep(0.13,0.32,d+0.08*eddies);
    gas=mix(gas,vec3(1.0,0.64,0.32),storm*smoothstep(-0.21,0.32,k));
    gas*=0.25+0.75*smoothstep(0.028,0.068,d+0.02*eddies);
    return gas*(0.92+0.27*wisps);
}
vec3 distant(vec2 uv){
    float dust=fbm(uv*2.2,6);
    float lane=exp(-3.2*abs(uv.y-0.51*uv.x-0.21+0.4*dust));
    vec3 sky=vec3(0.00055,0.0011,0.0022)+vec3(0.013,0.017,0.024)*lane*pow(max(0.0,0.5+0.55*dust),3.0);
    vec2 st=uv*38.0;
    vec3 h=hash32(floor(st));
    float d=dot2(fract(st)-0.2-0.6*h.xy);
    sky+=mix(vec3(1.0,0.74,0.53),vec3(0.54,0.78,1.0),h.x)*pow(h.z,24.0)*(0.36*exp(-156.0*d)+0.016*exp(-19.0*d));
    return sky;
}

// Bowl, raised rim and apron, with slope measured in projected moon radii.
vec3 basin(vec2 m,vec2 center,float size){
    vec2 p=(m-center)/size;
    float d=length(p);
    float lip=exp(-30.0*(d-1.0)*(d-1.0));
    float slope=0.55*band(d,0.42,0.96,0.18)-0.33*band(d,1.02,1.32,0.14);
    return vec3(slope*p/max(0.001,d),0.32*lip-0.15*(1.0-smoothstep(0.7,1.0,d)));
}
vec3 satellite(vec2 m,vec3 L){
    float lit=lunarDiskLight(m,L);
    vec3 normal=vec3(m,sqrt(max(0.0,1.0-dot(m,m))));
    vec2 p=m+0.023*(hash22(floor(m*31.0))-0.5);
    vec3 g=basin(p,vec2(0.32,0.24),0.23)+basin(p,vec2(0.18,-0.46),0.146)
        +basin(p,vec2(-0.19,0.5),0.12)+basin(p,vec2(0.58,-0.17),0.082)
        +basin(p,vec2(0.12,0.6),0.067)+basin(p,vec2(-0.43,-0.26),0.27);
    vec2 slope=g.xy+0.17*valueNoiseD(m*11.0).yz+0.13*valueNoiseD(m*27.0).yz;
    vec3 tangent=vec3(slope,0.0);
    vec3 rough=normalize(normal-(tangent-normal*dot(normal,tangent)));
    float relief=dot(rough-normal,L);
    lit=max(0.0,lit+smoothstep(-0.17,0.1,dot(normal,L))*relief);
    float rock=0.58+0.6*fbm(m*3.2,4,2.15,0.72)+g.z;
    return rock*(vec3(0.014,0.023,0.042)+vec3(1.64,1.41,1.16)*lit);
}
vec3 survey(vec2 uv,float t,float px){
    float c=cos(tilt),s=sin(tilt);
    vec2 q=mat2(c,-s,s,c)*(uv-vec2(0.026,0.0))/radius;
    vec3 pole=vec3(0,sqrt(1.0-opening*opening),opening);
    vec3 L=normalize(vec3(1,0.49+0.17*sin(t),-0.26+0.81*cos(t)));
    float direct=lunarDiskLight(q,L);
    float r=length(q);
    vec3 n=vec3(q,sqrt(max(0.0,1.0-r*r)));
    vec3 col=distant(uv);
    float mu=dot(pole,L);
    float edge=max(dot(q,L.xy)+0.12,0.0);
    vec3 haze=vec3(0.14,0.59,1.0);
    if(r<1.0){
        float d=-dot(n,pole)/mu;
        float shade=d>0.0?exp(-ice(length(n+d*L),0.014)/mu):1.0;
        vec3 albedo=clouds(n,t,pole);
        vec3 bounce=vec3(0.005,0.012,0.022)+vec3(0.072,0.052,0.035)*exp(-5.0*abs(dot(n,pole)))*(1.0-n.z);
        col=albedo*(bounce+direct*shade*vec3(2.3,2.02,1.66));
        col+=haze*(0.022+smoothstep(-0.14,0.38,dot(n,L))*shade)*(0.34*exp(-5.0*n.z)+0.84*exp(-27.0*n.z));
    }else{
        col+=haze*(0.008+edge)*(0.57*exp(-236.0*(r-1.0))+0.055*exp(-28.0*(r-1.0)));
    }
    vec3 ring=vec3(q,-dot(q,pole.xy)/pole.z);
    if(r>1.0||ring.z>n.z){
        float R=length(ring);
        // Integrate across the projected radial footprint of this subpixel.
        float span=px*length(vec2(q.x,q.y/(opening*opening)))/(radius*max(R,0.001));
        float tau=0.0;
        for(int k=0;k<5;k++){
            tau+=0.2*ice(R+(float(k)-2.0)*0.23*span,0.003);
        }
        float d=max(0.0,-dot(ring,L));
        float sun=smoothstep(0.984,1.016,length(ring+d*L));
        vec3 tint=mix(vec3(0.43,0.243,0.122),vec3(0.94,0.79,0.55),smoothstep(0.02,0.44,tau));
        float phase=0.61+0.50*pow(1.0-L.z,2.0);
        vec3 scatter=tint*phase*(sun*mu/(mu+opening)+0.01);
        col=mix(col,scatter,1.0-exp(-tau/opening));
    }
    vec2 m=(q-vec2(-1.6+0.085*sin(t),-0.76+0.047*cos(t)))/0.127;
    if(length(m)<1.0)col=satellite(m,L);
#if DEBUG_MODE == 6
    col=vec3(direct);
#endif
    return col;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 col=vec3(0);
    for(int j=0;j<2;j++)for(int i=0;i<2;i++){
        vec2 uv=(2.0*fragCoord+vec2(i,j)-0.5-iResolution.xy)/iResolution.y;
        col+=0.25*(1.0-exp(-survey(uv,TAU*fract(iTime/3.0),1.0/iResolution.y)));
    }
    fragColor=vec4(linearToSrgb(max(col,vec3(0))),1);
}
