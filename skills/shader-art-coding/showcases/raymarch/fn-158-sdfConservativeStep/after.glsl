// Sporefall • beneath a saffron milk cap
// @render time=1.2
#define DEBUG_MODE 0
const float H=.006;
const float TAU_F=6.2831853;
const float STEP_SCALE=.57;
const float HIT_EPS=.00024;
float phase;
float boxField(vec3 q,vec3 b){
    vec3 d=abs(q)-b;
    return length(max(d,0.))+min(0.,max(d.x,max(d.y,d.z)));
}
// Sample a rounded lamella in its unrolled local frame.
float lamella(vec3 q,vec3 b){
    float rough=boxField(q,b)-.004;
    if(rough>.024) return rough;
    vec3 c=floor(q/H), f=fract(q/H);
    float d=0.;
    for(int i=0;i<8;i++){
        vec3 k=vec3(i&1,(i>>1)&1,i>>2);
        vec3 w=mix(1.-f,f,k);
        d+=w.x*w.y*w.z*boxField((c+k)*H,b);
    }
    return d-.004;
}
vec3 localPoint(vec3 p){
    p.x+=.24*p.y+.17*p.y*p.y;
    p.y-=.14*p.x;
    return p;
}
float joinSoft(float a,float b,float k){
    float m=max(k-abs(a-b),0.);
    return min(a,b)-.25*m*m/k;
}
float rim(float a){
    return 1.+.056*sin(5.*a)+.025*cos(9.*a)+.011*sin(16.*a+2.)+.005*sin(35.*a);
}
float underside(float a,float r){
    float flutter=.038*sin(4.*a+.5)+.023*sin(7.*a)+.009*sin(13.*a)+.004*sin(26.*a);
    return r*(.44-.19*r+flutter*r)+.004*sin(17.*r+4.*a)*r;
}
vec2 map(vec3 p){
    p=localPoint(p);
    float r=length(p.xz);
    float a=atan(p.z,p.x+1.e-7);
    float edge=rim(a);
    float y=p.y-underside(a,r);
    float stem=r-.104-.075*exp(-abs(p.y+.024)*6.)-.017*sin(6.*p.y)
        -.003*sin(13.*a+p.y*4.)-.0014*sin(31.*a+p.y*6.);
    stem=max(stem,p.y-.103);
    float cap=boxField(vec3(r,y-.066,0),vec3(edge-.05,.018,1))-.049;
    float body=joinSoft(cap,stem,.085);
    float gap=edge-r;
    if(gap<-.04 || y>.046 || r<.119) return vec2(body,stem<cap?1.:2.);
    if(y<-.21) return vec2(min(body,-y-.17),1.);
    float u=a*48./TAU_F+.116*sin(r*9.+3.*a)+.048*sin(r*23.-a*8.)+.029*sin(21.*a+13.*r)+.022*sin(37.*a+42.*r);
    float blade=1.;
    for(int j=0;j<2;j++){
        float s=u+float(j)*.5;
        float id=mod(floor(s+.5),48.)+float(j)*48.;
        float v=hash12(vec2(id,1.));
        float root=j==0?.026:.31+.34*v;
        float growth=smoothstep(root-.03,root+.22,r);
        float depth=(.116+.03*v-.048*float(j)+.007*sin(17.*r+id)+.003*sin(45.*r+id))*
                    smoothstep(.014,.27,gap)*growth;
        depth-=.038*(1.-smoothstep(.015,.092,gap)*growth);
        float x=(fract(s+.5)-.5)*r*TAU_F/48.;
        float b=.002+.0016*v+.009*smoothstep(-.08,.02,y);
        float d=lamella(vec3(x,y+depth*.5,r-.53),vec3(b,max(0.,depth*.5),edge-.51));
        blade=min(blade,max(d,.019-gap));
    }
    return vec2(joinSoft(body,blade,.016),blade<body?3.:stem<cap?1.:2.);
}
vec3 woods(vec2 uv){
    uv+=.017*vec2(sin(phase),cos(phase));
    float v=fbm(uv*1.8+5.,5);
    float shaft=exp(-3.4*abs(uv.x+.35*uv.y+1.12));
    vec3 col=mix(vec3(.001,.005,.008),vec3(.036,.12,.092),v*v)*(.18+shaft*2.);
    for(int i=0;i<86;i++){
        vec2 p=hash22(vec2(i,7))*vec2(4,2.4)-vec2(2,1.2);
        float h=hash12(p);
        float d=length(uv-p)/(.045+.16*h);
        float b=(1.-smoothstep(.58,1.29,d))*(.8+.41*d);
        col+=mix(vec3(.07,.23,.21),vec3(.71,.77,.37),shaft)*b*h*h*(.084+shaft*.33);
    }
    return col;
}
vec3 tissue(vec3 p,vec3 n,vec3 rd,float mat){
    vec3 q=localPoint(p);
    float r=length(q.xz), a=atan(q.z,q.x+1.e-7);
    float pores=valueNoise(q*235.);
    float grain=valueNoise(q*91.);
    float marble=fbm(q*12.,4,2.04,.54);
    vec2 fibre=vec2(a*27.+.55*sin(q.y*9.+a*3.)+.35*marble,q.y*7.);
    float silk=.65*fbm(fibre,4)+.35*fbm(fibre*vec2(1.8,3.2)+marble,3);
    float ridge=mat==1.?silk:grain;
    vec3 l=normalize(vec3(-1.,-.26,-.36));
    float wrap=clamp(.36+.65*dot(n,l),0.,1.);
    float ao=clamp(.5*map(p+n*.026).x/.026+.5*map(p+n*.066).x/.066,.025,1.);
    float sh=1., t=.004;
    for(int i=0;i<38;i++){
        float d=map(p+n*.0025+t*l).x;
        sh=min(sh,6.*d/t);
        if(sh<.01 || t>.65)break;
        t+=max(.002,d*.67);
    }
    sh=clamp(sh,0.,1.);
    float open=pow(ao,.78);
    float side=exp(-1.94*(q.x+.85));
    float sky=smoothstep(.45,1.08,r+.12*(marble-.5));
    float wax=clamp(dot(n,vec3(.1,-.98,.05)),0.,1.);
    vec3 tint=mix(vec3(.59,.135,.023),vec3(1.,.57,.23),.62*marble+.33*ridge+.18*wax);
    if(mat==1.) tint=mix(vec3(.36,.137,.064),vec3(1.,.72,.43),smoothstep(.18,.81,silk+.19*(grain-.5)+.21*(marble-.5)));
    if(mat==2.) tint*=vec3(.8,.56,.32)*(.6+smoothstep(.13,.67,marble+.29*(grain-.5)));
    vec3 back=vec3(1.,.245,.022)*(.125+side*1.87)*(.17+sky*2.)*(.13+.87*open);
    vec3 col=tint*(vec3(.072,.09,.125)*open+vec3(3.7,2.,.92)*wrap*sh+
             vec3(.29,.12,.038)*open*max(0.,-n.y));
    col+=back*(.52+marble)*(.54+.46*wax);
    float spec=pow(max(dot(n,normalize(l-rd)),0.),24.);
    col+=sh*spec*vec3(1,.82,.52)*(.16+pores*.38);
    // A soft strip of skylight catches the damp lip.
    float fresnel=pow(1.-clamp(dot(n,-rd),0.,1.),3.);
    col+=vec3(.41,.54,.6)*fresnel*open*(.05+.6*sky)*(.35+pores);
    return col*(.64+.3*pores+.24*grain+.18*ridge);
}

// Pin a bead to the underside just inside the rolled margin.
// Two interfaces of a spherical lens, lit by a simplified canopy.
vec3 dew(vec3 col,vec3 ro,vec3 rd,float hit,float a,float size){
    float r=rim(a)-.052;
    vec3 center=vec3(r*cos(a),underside(a,r)-.62*size,r*sin(a));
    center.y+=.14*center.x;
    center.x-=.24*center.y+.17*center.y*center.y;
    vec3 oc=ro-center;
    float b=dot(oc,rd);
    vec3 rel=(oc-b*rd)/size;
    float h=1.-dot(rel,rel);
    if(h<=0.){
        float nearBead=length(ro+hit*rd-center)/size;
        return col*(1.-.68*(1.-smoothstep(.89,1.58,nearBead)));
    }
    if(-b-size*sqrt(h)>=hit)return col;
    vec3 n=rel-rd*sqrt(h);
    vec3 insideRay=refract(rd,n,.75188);
    vec3 exitNormal=n-2.*insideRay*dot(n,insideRay);
    vec3 through=refract(insideRay,-exitNormal,1.33);
    vec3 refl=reflect(rd,n);
    float fres=.02+.98*pow(1.-sqrt(h),5.);
    float stripes=.5+.5*sin(23.*through.x+13.*through.y+5.*through.z+2.*a);
    vec3 amber=vec3(1.,.4,.09)*(.085+.39*stripes);
    vec3 forest=vec3(.052,.108,.098)*(.36+.55*cos(16.*through.x)*sin(7.*through.y)+.29);
    vec3 lens=mix(forest,amber,smoothstep(.1,.31,through.y));
    lens+=vec3(1,.8,.42)*pow(max(0.,dot(through,normalize(vec3(-.57,.61,-.55)))),28.)*3.;
    vec3 reflection=mix(vec3(.014,.039,.041),vec3(1.2,.55,.21),smoothstep(-.1,.15,refl.y));
    float sun=max(0.,dot(refl,normalize(vec3(-1.,-.26,-.36))));
    reflection+=vec3(1.,.87,.68)*(420.*pow(sun,80.)+13.*pow(sun,7.));
    reflection+=vec3(3,5,7)*smoothstep(.7,.96,refl.x);
    float window=max(0.,dot(refl,normalize(vec3(-.74,.33,.59))));
    reflection+=vec3(94.,113.,117.)*pow(window,44.);
    return mix(lens,reflection,fres);
}
vec3 photograph(vec2 uv){
    float a=.469+.072*cos(phase);
    vec3 rd=vec3(0,sin(a),-cos(a)), up=vec3(0,cos(a),sin(a));
    vec3 ro=vec3(.774*uv.x-.095,.208,0)+up*.774*uv.y-2.*rd;
    float yaw=.066*sin(phase);
    mat2 sweep=mat2(cos(yaw),sin(yaw),-sin(yaw),cos(yaw));
    ro.xz=sweep*ro.xz;
    rd.xz=sweep*rd.xz;
    vec3 col=woods(uv);
    float t=.52;
    for(int i=0;i<235;i++){
        vec3 p=ro+t*rd;
        vec2 h=map(p);
        float ds=sdfConservativeStep(h.x,STEP_SCALE,H,HIT_EPS);
        if(ds==0.){
            vec3 n=calcNormal(p,.003);
            col=tissue(p,n,rd,h.y);
            if(DEBUG_MODE==2) col=.5+.5*n;
            if(DEBUG_MODE==4) col=vec3(float(i)/130.);
            break;
        }
        t+=ds;
        if(t>3.5)break;
    }
    if(DEBUG_MODE==0){
        col=dew(col,ro,rd,t,2.84,.034);
        col=dew(col,ro,rd,t,2.94,.013);
        col=dew(col,ro,rd,t,3.22,.019);
        col=dew(col,ro,rd,t,.45,.026);
        col=dew(col,ro,rd,t,.51,.011);
        // Spores fall from a disk inside the cap. Fade through the
        // release point and below frame before recycling each particle.
        for(int i=0;i<215;i++){
            vec2 h=hash22(vec2(16,i));
            float age=fract(h.y+phase/TAU_F);
            float az=h.x*TAU_F;
            float rad=.28+.58*hash12(vec2(7,i));
            vec3 spore=vec3(cos(az)*rad,0,sin(az)*rad);
            spore.y=underside(az,rad)+.14*spore.x-.146-1.56*age;
            spore.x-=age*(.29+.124*sin(phase+az));
            spore.z+=.092*age*cos(phase+6.*h.y);
            vec3 v=spore-ro;
            float z=dot(rd,v);
            float radius=.0021+.018*pow(abs(z-1.72),2.);
            float d=length(v-z*rd)/radius;
            float alpha=smoothstep(0.,.087,age)*(1.-smoothstep(.86,1.,age));
            alpha*=smoothstep(0.,.016,t-z)*(1.-smoothstep(.18,1.21,d));
            col+=vec3(1,.64,.23)*alpha*(.0025/radius)*(.4+1.4*h.y);
        }
    }
    return tonemapAgX(col*1.48*exp(-.22*dot(uv,uv)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=TAU_F*fract(iTime/3.);
    vec3 c=vec3(0);
    for(int i=0;i<4;i++){
        vec2 offset=vec2(i&1,i>>1)-.5;
        vec2 uv=(2.*fragCoord+offset-iResolution.xy)/iResolution.y;
        c+=.25*photograph(uv);
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1);
}
