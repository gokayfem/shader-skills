// First lift • silk over the flood plain
const float hazeG=.8;
const float eye=.115;
float cover(float d,float w){return 1.-smoothstep(-w,w,d);}
float sqrA(float x){return x*x;}
float bell(vec2 p){return exp(-dot(p,p));}

// Height above the river. Fold ridges away from a meandering channel.
float land(vec2 v){
    float d=abs(v.x-.28*v.y-.57*sin(2.23*v.y));
    vec2 b=v*vec2(1.16,.84);
    float h=.59+.78*fbm(b,6)+.17*fbm(3.6*b,5);
    return max(.0,h)*smoothstep(.47,1.37,v.y)*smoothstep(.16,1.55,d);
}
vec3 valley(vec2 p,vec2 sun,float angle){
    vec3 ray=normalize(vec3(p,1.));
    float mu=clamp(dot(ray,normalize(vec3(sun,1.))),-1.,1.);
    float phase=phaseCornetteShanks(mu,hazeG);
    vec3 gold=vec3(1.,.42,.115);
    // Thin passing cloud attenuates the direct beam feeding the aerosol lobe.
    float beam=.82+.18*cos(angle-2.);
    vec3 halo=gold*phase*beam;
    vec2 l=p-sun;
    float dist=length(l);
    float drift=.012*sin(angle);
    vec2 cloud=vec2(p.x+drift,p.y+.08*p.x)*vec2(3.5,18.);
    float wisps=fbm(cloud+1.35*fbm(cloud*.38,4),7);
    float veil=smoothstep(-.06,.55,wisps);
    vec3 sky=mix(vec3(.29,.29,.31),vec3(.022,.094,.18),smoothstep(.08,.51,p.y));
    sky+=halo*(1.42+.57*veil)+veil*vec3(.28,.19,.13);
    sky+=gold*beam*(4.*exp(-dist*23.)+45.*cover(dist-.025,.0014))*(1.-.83*veil);
    // Find the nearest surface, then bisect the crossing to keep the banks continuous.
    float fall=eye-p.y;
    float water=.93/max(.001,fall);
    float t=min(14.,water);
    float lo=.52;
    bool hit=false;
    for(int i=0;i<216;i++){
        float z=min(t,lo*1.016);
        if(.93-fall*z<land(vec2(p.x,1.)*z)){
            t=z;
            hit=true;
            break;
        }
        if(z>=t)break;
        lo=z;
    }
    vec3 c=sky;
    vec2 dir=vec2(p.x,1.);
    if(hit){
        for(int j=0;j<9;j++){
            float mid=.5*(lo+t);
            if(.93-fall*mid<land(dir*mid))t=mid;
            else lo=mid;
        }
        vec2 v=dir*t;
        float h=land(v);
        float e=.0016*t;
        vec3 n=normalize(vec3(land(v-vec2(e,0.))-land(v+vec2(e,0.)),2.*e,
                              land(v-vec2(0.,e))-land(v+vec2(0.,e))));
        float light=max(0.,dot(n,normalize(vec3(sun.x,sun.y-eye,1.))));
        float vis=1.;
        for(int j=1;j<=9;j++){
            float f=float(j);
            float z=.009*f*f;
            float rise=land(v+vec2(sun.x,1.)*z)-h;
            vis=min(vis,smoothstep(-.09,.12,sun.y-eye-rise/z));
        }
        float trees=fbm(v*113.,3);
        c=vec3(.009,.023,.029)*(.40+.52*n.y+.28*trees);
        c+=gold*beam*(.55+.38*trees)*light*vis;
        c+=vec3(.035,.033,.022)*exp(-h*100.);
    }else if(water<14.){
        vec2 v=dir*water;
        float ripple=fbm(v*vec2(32.,51.)+vec2(drift*12.,.12*cos(angle)),4);
        float glint=exp(-26.*abs(l.x+.15*ripple));
        c=vec3(.048,.089,.11)+halo*.15+gold*beam*.95*glint*(1.+ripple);
        c*=.89+.23*ripple;
    }
    // Integrate stratified haze and shallow banks of moving valley fog.
    vec3 sum=vec3(0.);
    float T=1.;
    float dz=t/36.;
    for(int j=0;j<36;j++){
        float z=(float(j)+.5)*dz;
        float y=.93-fall*z;
        vec2 v=dir*z;
        float density=exp(-max(0.,y-.51)*2.9);
        float fog=0.;
        if(y<1.05){
            float vapor=fbm(v*vec2(1.6,2.4)+vec2(.034*sin(angle),.019*cos(angle)),5);
            fog=exp(-sqrA((y-.36-.24*vapor)/.21))*smoothstep(-.32,.44,vapor+.08);
        }
        float tau=dz*(.17*density+fog*1.37);
        vec3 scatter=vec3(.074,.146,.217)+halo*1.18;
        scatter+=fog*(vec3(.25,.25,.24)+halo*.72);
        scatter*=smoothstep(.0,4.5,z)*.86+.14;
        sum+=T*scatter*(1.-exp(-tau));
        T*=exp(-tau);
    }
    return c*T+sum;
}
float radiusAt(float y){
    return y<-.91 ? .16+.96*(y+1.48) : sqrt(max(0.,1.-y*y*(y<0.?.60:1.)));
}
vec3 silk(vec3 bg,vec2 q,float w,float a,float seed){
    float y=q.y;
    float r=radiusAt(y);
    if(abs(q.x)>max(r,.18)+.05||y>1.03||y< -1.9)return bg;
    float burn=smoothstep(.08,.89,cos(a-2.4+seed)+.07*sin(17.*a));
    // Guy lines, basket and burner cage
    if(y< -1.44){
        for(int i=-2;i<=2;i++){
            float line=abs(q.x-float(i)*(.078+.17*(y+1.48)));
            bg=mix(bg,vec3(.009,.006,.005),cover(max(line-.0035,abs(y+1.60)-.14),w));
        }
        float bx=abs(q.x);
        // Pilot silhouetted above the padded rim.
        float pilot=min(length(q-vec2(-.039,-1.678))-.017,
                        max(abs(q.x+.039)-.023,abs(y+1.72)-.028));
        bg=mix(bg,vec3(.006,.004,.003),cover(pilot,w));
        float basket=max(bx-.08-.08*(y+1.76),abs(y+1.78)-.064);
        vec3 wicker=vec3(.058,.022,.008)*(.67+.18*sin(270.*y)+4.*q.x+burn*.65);
        if(y> -1.74)wicker*=.24;
        bg=mix(bg,wicker,cover(basket,w));
        bg=mix(bg,vec3(.009),cover(max(bx-.067,abs(y+1.65)-.013),w));
        bg+=vec3(7.,2.6,.45)*burn*bell((q-vec2(.003*sin(18.*a),-1.54))*vec2(52.,14.));
    }
    float x=clamp(q.x/max(.01,r),-.99999,.99999);
    float z=sqrt(1.-x*x);
    float u=asin(x)*4.456+.075*sin(a)+seed;
    float k=floor(u);
    float panel=fract(u)-.5;

    float edge=length(vec2(q.x,y*(y<0.?.77459667:1.)))-1.;
    float d=max(y<-.91?(abs(q.x)-r)*.72:edge,-1.48-y);
    float v=asin(clamp(max(y,-.84)*.997,-.997,.997))*8.5+min(y+.84,0.)*11.+.55*z*r;
    float row=floor(v);
    float seam=abs(fract(v)-.5);
    float slope=y<-.91?.96:-y*(y<0.?.6:1.)/max(r,.01);
    vec3 n=normalize(vec3(x,-slope,z)+.87*panel*vec3(z,0.,-x));
    // Dyed nylon, stepped diamonds woven through the waist
    float band=abs(row+1.);
    float tooth=abs(mod(k,6.)-3.);
    vec3 red=vec3(.82,.046,.009), honey=vec3(1.,.51,.11), ink=vec3(.024,.042,.058);
    vec3 dye=mix(red,vec3(.98,.149,.012),step(1.,mod(k,2.)));
    if(band+tooth<4.)dye=honey;
    if(band==5.)dye=ink;
    if(band+tooth==2.)dye=red;
    if(band==4.&&mod(k,2.)==0.)dye=ink;
    if(row>7.||y< -1.34)dye=ink;
    if(row==7.||(band==4.&&mod(k,2.)==1.))dye=honey;
    if(seed>0.)dye=mix(vec3(.014,.082,.115),vec3(.98,.65,.28),step(.5,dye.g+.06));
    float tape=cover(.457-abs(panel),.031+2.*w/max(.02,r*z));
    float stitch=smoothstep(.41,.50,seam);
    float folds=fbm(vec2(u*8.,y*12.),4);
    float crease=fbm(vec2(u*18.,y*7.),3)*(.16+.66*seam);
    n=normalize(n+vec3(crease,.24*folds,0.));
    float weave=.91+.16*hash12(vec2(k,row))+.27*folds+.19*crease;
    weave*=1.-.32*tape-.17*stitch;
    float light=max(0.,dot(n,normalize(vec3(1.,.26,-.62))));
    float rim=pow(1.-clamp(n.z,0.,1.),4.);
    vec3 c=dye*(vec3(.053,.10,.18)*(.6+.4*n.y)+vec3(1.,.48,.18)*(.21+.162*x+.87*light+rim*.45));
    c+=vec3(.005,.009,.015)*(.8+.4*n.y)+vec3(1.,.56,.23)*light*light*.24;
    c+=burn*vec3(3.8,1.1,.15)*dye*bell(vec2(q.x*1.86,(y+1.23)*1.63));
    return mix(bg,c*weave,cover(d,w));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=(fragCoord-.5*iResolution.xy)/iResolution.y;
    float a=2.*PI*fract(iTime/3.);
    vec2 sun=vec2(.246,.20);
    vec3 c=valley(p,sun,a);
    vec3 result=vec3(0.);
    float px=1./iResolution.y;
    for(int i=0;i<4;i++){
        vec2 f=p+(vec2(i%2,i/2)-.5)*.5*px;
        vec2 small=(f-vec2(.485+.004*cos(a),.072+.006*sin(a)))/.047;
        // Undo a thin foreground haze layer before inserting the distant envelope.
        vec3 air=.16*vec3(.42,.24,.135);
        vec3 scene=.84*silk((c-air)/.84,small,.54*px/.047,a,4.)+air;
        vec2 large=(f-vec2(-.305+.017*cos(a),.145+.012*sin(a)))/.242;
        scene=silk(scene,large,.54*px/.242,a,0.);
        result+=.25*tonemapAgXPunchy(scene*(1.-.38*dot(p,p)));
    }
    fragColor=vec4(linearToSrgb(result)+ditherTPDF(fragCoord,0),1.);
}
