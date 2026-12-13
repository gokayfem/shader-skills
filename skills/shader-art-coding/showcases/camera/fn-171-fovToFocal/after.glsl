// ABOVE THE INVERSION • an off-axis dolly zoom
// @render time=1.32
const float wide=90., tele=20.;
const float tau=6.28318530718;
const vec2 sun=vec2(.225,.098);

float alpine(vec2 p,int count){
    float base=-3.2+3.25*smoothstep(1.,34.,p.y);
    float amp=2.8+5.4*smoothstep(0.,36.,p.y);
    vec2 q=p*.136+vec2(8.42,1.93);
    float sum=0.;
    for(int j=0;j<9;j++){
        if(j>=count)break;
        float h=gradientNoise(q);
        sum+=amp*(.19-sqrt(.0008+h*h));
        q=mat2(.8,.6,-.6,.8)*q*2.09+3.8;
        amp*=.493;
    }
    return base+sum;
}
vec3 valley(vec2 r,float phase,float distanceCam){
    float d=length(r-sun);
    float haze=exp(-max(r.y,0.)*10.);
    vec3 sky=mix(vec3(.015,.094,.21),vec3(1.43,.48,.145),haze);
    float clouds=fbm(r*vec2(4.,29.)+.009*sin(phase),7);
    sky=mix(sky,vec3(.22,.13,.135)+vec3(.8,.34,.16)*haze,smoothstep(-.12,.48,clouds)*.61);
    sky+=vec3(1.,.56,.19)*(.034/(d+.005)+14.*(1.-smoothstep(.018,.020,d)));
    vec3 rd=normalize(vec3(r,1.));
    vec3 ro=vec3(0.,0.,-distanceCam);
    float t=.8;
    for(int i=0;i<195;i++){
        vec3 p=ro+t*rd;
        if(t>58.||p.y>8.)break;
        float gap=p.y-alpine(p.xz,7);
        if(gap<.00065*t){
            float e=t*(.0012+.6/(distanceCam*iResolution.y));
            vec2 s=vec2(e,0.);
            vec3 n=normalize(vec3(alpine(p.xz-s,9)-alpine(p.xz+s,9),2.*e,alpine(p.xz-s.yx,9)-alpine(p.xz+s.yx,9)));
            vec3 L=normalize(vec3(.66,.375,1.));
            float shadow=1.,stepLen=e*3.;
            for(int k=0;k<13;k++){
                vec3 b=p+L*stepLen;
                shadow=min(shadow,clamp(6.*(b.y-alpine(b.xz,6)+.072)/stepLen,0.,1.));
                stepLen*=1.57;
            }
            float snow=smoothstep(.42,.84,n.y+.22*p.y+.22*fbm(p.xz*3.,4));
            vec3 rock=mix(vec3(.074,.069,.065),vec3(.7,.81,.89),snow);
            vec3 stone=rock*(vec3(.14,.29,.45)*(.24+.76*n.y)+vec3(3.25,1.37,.43)*max(0.,dot(n,L))*shadow);
            float mist=fbm(p.xz*vec2(.44,.92),6);
            float fog=smoothstep(2.45,3.91,-p.y+mist);
            vec3 air=mix(vec3(.043,.112,.195),vec3(1.46,.487,.165),smoothstep(13.,57.,t));
            air+=vec3(.42,.16,.039)*exp(-d*8.);
            return mix(stone,air,1.-exp(-.026*t-1.81*fog));
        }

        t+=max(gap*.226,.002*t);
    }
    return sky;
}

// 24 inflated gores, tangent cone below the shoulder
float envelope(vec3 p){
    float r=length(p.xz), y=p.y-.212;
    float u=atan(p.x,-p.z+.000001)*24.;
    float radius=.46-.036*r*pow(.5-.5*cos(u),3.);
    return max(-.539-p.y,(y>-.19?length(vec2(r,y)):r*.9107-y*.413)-radius);
}

vec3 nylon(vec3 p,vec3 rd,float phase,float aa){
    vec2 e=vec2(.0012,0.);
    vec3 n=normalize(vec3(envelope(p+e.xyy)-envelope(p-e.xyy),envelope(p+e.yxy)-envelope(p-e.yxy),envelope(p+e.yyx)-envelope(p-e.yyx)));
    float u=atan(p.x,-p.z+.000001)*24./tau;
    float id=floor(u+.5), seam=abs(fract(u)-.5);
    float v=12.*(p.y-.04)+.077*cos(u*tau);
    float row=floor(v);
    float cell=hash12(vec2(id,row));
    float stitch=abs(fract(v+.5)-.5);
    vec3 ruby=vec3(.46,.017,.005);
    vec3 gold=vec3(.95,.31,.029);
    vec3 ink=vec3(.009,.039,.057);
    float chevron=abs(mod(id,6.)-3.);
    vec3 dye=mod(id,6.)<2.?gold:ruby;
    if(abs(row-1.-chevron)<1.5)dye=ink;
    if(row==1.+chevron)dye=vec3(.98,.71,.37);
    if(row>6.)dye=ink;
    if(row< -5.)dye=vec3(.024,.021,.025);
    if(p.y<-.51)dye*=.31;
    float wrinkle=fbm(vec2(u*6.,v*1.4),4);
    float fold=gradientNoise(vec2(u*18.,v*3.));
    float crease=exp(-9.*seam)+.72*exp(-12.*stitch);
    float wear=.88+.22*cell+.19*wrinkle+.49*fold*crease;
    wear+=.10*gradientNoise(vec2(u*29.,v*17.));
    vec3 key=normalize(vec3(.87,.39,.51));
    float nl=dot(n,key);
    float rim=pow(1.-clamp(dot(n,-rd),0.,1.),3.);
    float fire=pow(.5+.5*sin(phase-1.8),4.)*(.92+.08*sin(phase*9.));
    vec3 light=vec3(.165,.211,.285)*(.8+.38*n.y);
    light+=vec3(4.2,1.84,.61)*max(0.,nl);
    light+=vec3(1.15,.54,.19)*(.69+.68*n.x)*smoothstep(-.3,.48,p.y);
    light+=vec3(9.,2.8,.37)*fire*exp(-4.8*(p.y+.54));
    vec3 c=dye*light*wear;
    c+=vec3(1.,.46,.155)*rim*(.085+1.25*max(nl,0.));
    c*=.58+.42*smoothstep(.005,.053+aa*4.,seam);
    c*=.72+.28*smoothstep(.0,.034+aa*6.,stitch);
    return c;
}

vec3 flight(vec2 uv,float f,float phase){
    // Shift the principal point left. At z=0 the factor f cancels,
    // while remote ridge magnification still changes with the lens.
    vec3 ray=vec3(uv+vec2(.51,0.),f);
    vec3 ro=vec3(0.,0.,-f);
    vec3 p=ro+ray;
    p.y-=.018*sin(phase);
    vec2 b=p.xy;
    float aa=1./iResolution.y;
    if(abs(b.x)<.60&&abs(b.y-.09)<.72){
        vec3 rd=normalize(ray);
        p-=rd*.78;
        for(int j=0;j<114;j++){
            float h=envelope(p);
            if(h<.00026)return nylon(p,rd,phase,aa);
            if(h>1.)break;
            p+=rd*h*.51;
        }
    }
    vec3 col=valley(ray.xy/f,phase,f);
    float a=abs(b.x);
    if(a<.21&&b.y<-.535){
        float wire=abs(a-(.058+.49*(b.y+.71)));
        wire=min(wire,abs(a-(.042+.15*(b.y+.71))));
        if(b.y>-.71)col=mix(vec3(.009,.006,.004),col,smoothstep(.0004,.002+aa,wire));
        float flame=pow(.5+.5*sin(phase-1.8),5.);
        col+=flame*vec3(6.,1.52,.19)*exp(-length(vec2(54.*a,23.*(b.y+.55))));
        if(abs(a-.042)<.003&&b.y<-.619&&b.y>-.71) col=vec3(.011,.009,.008);
        if(a<.044&&abs(b.y+.628)<.012)col=vec3(.016);
        if(a<.021&&b.y<-.61&&b.y>-.644)col=vec3(.044,.028,.016);
        if(a<.016&&abs(b.y+.61)<.005)col+=flame*vec3(3.,.6,.035);
        if(a<.061+.09*(b.y+.71)&&abs(b.y+.746)<.043){
            float weave=.81+.19*cos(b.y*755.+sin(b.x*392.));
            float lip=exp(-abs(b.y+.71)*260.);
            weave*=.62+.38*smoothstep(.714,.739,-b.y);
            col=vec3(.116,.044,.014)*weave*(.41+.52*smoothstep(.024,.054,b.x));
            if(abs(a-.036)<.004||b.y>-.714)col*=.21;
            col+=vec3(.58,.22,.061)*(.34*lip+smoothstep(.048,.06,b.x));
            col+=flame*vec3(.28,.068,.007)*lip;
        }
    }
    return col;
}

void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float phase=tau*mod(iTime,3.)/3.;
    float fovDegrees=exp(mix(log(tele),log(wide),.5+.5*cos(phase)));
    float f=fovToFocal(fovDegrees);
    vec3 c=vec3(0.);
    for(int j=0;j<4;j++){
        vec2 offset=vec2(float(j),float((j*2+1- j/2)%4))*.25-.375;
        vec2 uv=(2.*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        float falloff=max(.4,1.-.28*dot(uv,uv)/4.);
        c+=.25*tonemapAgX(flight(uv,f,phase)*falloff*1.15);
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.);
}
