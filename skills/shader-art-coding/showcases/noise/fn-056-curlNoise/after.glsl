// After the wish • orthographic macro, units at 540p
// @render time=0.45
const float TURBULENCE=1.17;
const int SLICES=128;
float bell(float x){return exp(-x*x);}
float grain(vec3 p){return valueNoise(p)-.5;}
vec3 room(vec2 u){
    vec3 c=vec3(.006,.022,.042)*(.12+1.2*bell(length(u-vec2(-210,300))/270.));
    for(int i=0;i<24;i++){
        vec3 h=hash33(vec3(i,4,7));
        vec2 p=(h.xy-.5)*vec2(1320,840)+vec2(154,15);
        float r=length(u-p)/(39.+98.*h.z);
        c+=mix(vec3(.006,.018,.035),vec3(.063,.022,.004),step(.5,h.x))*
           (.08+.92*h.y*h.y)*(1.-smoothstep(.79,1.15,r)+.34*bell(r*.61));
    }
    return c;
}
// Soft faceted charcoal on a rounded square splint.
vec2 surface(vec3 p){
    vec3 q=p;
    q.yz=mat2(.88,-.475,.475,.88)*p.yz;
    float burnt=smoothstep(-255.,-155.,p.x);
    q.y+=burnt*6.;
    vec2 b=abs(q.yz)-vec2(27.-5.*burnt);
    float wood=max(p.x,length(max(b,0.))+min(0.,max(b.x,b.y))-3.);
    wood+=grain(q*vec3(.028,.27,.27))*(.9+2.*burnt);
    float head=length(p*vec3(.73,1.,1.))-60.-p.x*.095;
    head+=14.*grain(p*.043)+6.*grain(p*.124)+1.6*grain(p*.35);
    return vec2(min(wood,head),float(head<wood));
}
float dist(vec3 p){return surface(p).x;}
// Shrinkage fractures follow the grain on the shaft.
vec3 crust(vec2 p,float head){
    vec2 q=p*mix(vec2(.016,.116),vec2(.042,.053),head);
    q+=.31*vec2(valueNoise(q*2.1),valueNoise(q*2.4+6.1));
    q+=.12*vec2(valueNoise(p*.29),valueNoise(p*.28+15.));
    vec4 cell=voronoi(q,.94);
    float gap=cell.y-cell.x;
    float chip=hash12(cell.zw);
    float pores=valueNoise(p*.54);
    float shell=smoothstep(.008,.19,gap)*(.45+.55*chip)+.22*pores;
    return vec3(shell,1.-smoothstep(.0,.092,gap),pores);
}
vec3 splint(vec2 xy,float t,vec3 bg){
    if(xy.x>106.||abs(xy.y)>78.)return bg;
    vec3 p=vec3(xy,78.);
    for(int i=0;i<74;i++){
        float d=dist(p);
        if(d<.12)break;
        p.z-=.54*d;
        if(p.z< -44.)return bg;
    }
    vec2 hit=surface(p);
    if(hit.x>.3)return bg;
    float head=hit.y;
    vec2 e=vec2(.55,0);
    vec3 n=normalize(vec3(dist(p+e.xyy)-dist(p-e.xyy),dist(p+e.yxy)-dist(p-e.yxy),
                           dist(p+e.yyx)-dist(p-e.yyx))+vec3(0,0,.0001));
    vec2 uv=p.xy+vec2(.23,.19)*p.z;
    vec3 ash=crust(uv,head);
    float burnt=smoothstep(-265.,-178.,p.x+32.*grain(p*.052)+25.*n.y);
    vec2 grad=vec2(crust(uv+e.xy,head).x,crust(uv+e.yx,head).x)-ash.x;
    vec3 m=normalize(n-vec3(grad,0)*burnt*2.);
    vec3 l=normalize(vec3(.28,.82,.35));
    float shadow=1.;
    for(int i=1;i<=9;i++){
        float s=float(i*i)*1.55;
        shadow=min(shadow,clamp(3.*dist(p+l*s)/s,0.,1.));
    }
    float contact=mix(smoothstep(66.,116.,-p.x),1.,head);
    float fiber=valueNoise(vec2(p.x*.019,p.y*.57+p.z*.13+grain(p*.043)*.32));
    float soot=smoothstep(-218.,-155.,p.x+32.*grain(p*.041));
    float flakes=smoothstep(-.17,.23,grain(p*.058)+.43*grain(p*.26)+.22*n.y);
    float cover=mix(.085,1.,flakes)*(.36+.64*soot);
    vec3 base=mix(vec3(.75,.40,.16)*(.32+fiber),vec3(.17,.163,.15)*ash.x*ash.x*cover,burnt);
    float diffuse=max(dot(l,m),0.);
    float spec=pow(max(0.,dot(m,normalize(l+vec3(0,0,1)))),23.);
    vec3 c=(base*diffuse+.068*spec)*shadow*vec3(1.45,1.89,2.3);
    c+=base*(.06+.15*contact)+base*vec3(.46,.18,.05)*max(0.,-m.y);
    float pulse=.77+.16*sin(t*2.+p.x*.06)+.07*cos(3.*t+p.y*.09);
    float coal=smoothstep(-.18,.21,grain(p*.036+1.7)+.25*grain(p*.22)-.12*n.y);
    float heat=bell((p.x+68.+24.*grain(p*.049))/88.)*(.6+grain(p*.072));
    float fire=heat*pulse*(.04+ash.y*5.6+pow(ash.z,6.))*(.08+coal)*soot;
    c+=vec3(3.*fire,.46*fire*fire,.036*fire*fire*fire);
    return c;
}
// Integrate a hollow smoke filament across its depth. The circular
// noise path closes at 3 s. Phase delay carries each fold upward.
vec3 plume(vec2 uv,float t){
    float h=uv.y-43.;
    if(h<=0.)return vec3(0);
    float a=t-.019*h;
    float wind=smoothstep(0.,225.,h);
    float w=7.+.228*h;
    float x=uv.x-15.-h*(.16+wind*.76+.23*sin(a)+.09*sin(2.*a+1.));
    if(abs(x)>5.*w)return vec3(0);
    float sum=0.;
    for(int i=0;i<SLICES;i++){
        vec3 p=vec3(x,h,(float(i)+.5-float(SLICES)*.5)*6.*w/float(SLICES));
        vec3 q=vec3(p.x*.013+.78*sin(a),.83*cos(a),p.z*.014);
        vec3 v=curlNoise(q+3.2);
        p+=w*TURBULENCE*.66*v;
        // Use the displaced height as the travel time for smaller folds.
        float b=t-.019*p.y;
        vec3 eddy=curlNoise(vec3(p.x*.028+1.4*sin(b),1.6*cos(b),p.z*.025)+1.2);
        p+=w*TURBULENCE*.21*eddy;
        float r=length(p.xz)/w+.11*TURBULENCE*eddy.y;

        sum+=(bell((r-.72)/.19)+.18*bell(r))*clamp(1.+.38*TURBULENCE*eddy.y,.1,2.);
    }
    return mix(vec3(2.,.35,.08),vec3(.46,.73,1.),smoothstep(0.,85.,h))*sum*
       smoothstep(3.,24.,h)*4.55/(float(SLICES)*(1.+.009*h));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(fragCoord-.5*iResolution.xy)*540./iResolution.y+vec2(147,101);
    float t=6.2831853*fract(iTime/3.);
    vec2 p=mat2(.973,-.231,.231,.973)*uv;
    vec3 bg=room(uv);
    vec3 c=bg;
    if(p.x<110.&&abs(p.y)<82.){
        c=vec3(0);
        for(int i=0;i<4;i++){
            vec2 off=vec2((i*2+i/2+1)%4,i)*.25-.375;
            off*=1.+1.65*smoothstep(190.,345.,-p.x);
            c+=.25*splint(p+off*540./iResolution.y,t,bg);
        }
    }
    vec3 smoke=plume(uv,t);
    // A finer thread peels off the smouldering wood behind the head.
    vec2 tail=uv+vec2(104.,49.);
    tail.x-=.11*tail.y;
    if(tail.y<270.)
        smoke+=.32*(1.-smoothstep(42.,270.,tail.y))*plume(tail*vec2(1.62,1.),t+.43);
    c=c*exp(-.59*smoke.g)+smoke;
    c+=vec3(.026,.002,.0001)*bell(length(p+vec2(53,0))/108.);
    fragColor=vec4(linearToSrgb(tonemapAgX(c))+ditherTPDF(fragCoord,0),1);
}
