// The last watch • North Atlantic, civil twilight
// @render time=0.12
const vec2 beacon=vec2(.285,.46);
const vec3 fire=vec3(1.,.49,.15);
const vec3 iron=vec3(.004,.007,.012);
float px;
float sqrL(float x){return x*x;}
float cover(float d){return 1.-smoothstep(-px,px,d);}
float ridge(vec2 p){
    float v=0.,a=.52;
    for(int i=0;i<6;i++){
        v+=a*valueNoise(p);
        p=mat2(1.78,1.02,-1.02,1.78)*p+4.3;
        a*=.5;
    }
    return v;
}
void plate(inout vec3 c,vec2 p,float y,float w,float h,vec3 tint){
    c=mix(c,tint,cover(max(abs(p.x)-w,abs(p.y-y)-h)));
}
void station(inout vec3 c,vec2 p,float flash){
    float h=p.y+.36;
    float r=.049-.055*h;
    float x=clamp(p.x/r,-1.,1.);
    float z=sqrt(max(0.,1.-x*x));
    float sun=max(0.,.33*z-.94*x);
    vec3 stone=mix(vec3(.68,.65,.57),vec3(.49,.035,.014),step(.5,fract(h*9.)));
    stone*=vec3(.032,.069,.115)*(.48+.52*z)+sun*vec3(.54,.29,.17);
    float damp=ridge(p*vec2(470.,50.));
    float course=fract(104.*h+.13*z);
    stone*=(.32+.92*damp)*(.8+.2*smoothstep(.0,.24,course));
    stone*=.32+.68*smoothstep(.008,.055,h);
    stone*=.25+.75*smoothstep(0.,.036,.296-h);
    plate(c,p,-.207,r,.143,stone);
    for(int i=0;i<4;i++){
        vec2 q=p-vec2(-.011,-.305+.069*float(i));
        plate(c,q,.0,.005,.011,iron);
        plate(c,q,-.011,.007,.0015,vec3(.13));
        plate(c,q,.0,.003,.008,i==1?fire*.7:vec3(.02,.04,.058));
        plate(c,q,.0,.004,.001,iron);
    }
    plate(c,p,-.354,.055,.011,iron*(2.4-1.8*x));
    plate(c,p,-.344,.056,.002,vec3(.095,.11,.14)*(.7-.5*x));
    plate(c,p,-.07,.036+clamp((p.y+.084)*.65,0.,.017),.014,iron*2.);
    plate(c,p,-.056,.056,.005,iron);
    plate(c,p,-.04,.031,.012,iron*2.);
    plate(c,p,.0,.029,.029,fire*(.09+8.*exp(-length(p*vec2(1.,1.5))*145.))*(.87+.13*cos(p.y*1450.))*(1.+flash));
    for(int i=-5;i<=5;i++){
        float u=sin(float(i)*.306);
        plate(c,p-vec2(.053*u,0.),-.041,.001,.012,iron);
        if(abs(i)<4)plate(c,p-vec2(.029*sin((float(i)+.5)*.46),0.),0.,.0013,.028,iron);
    }
    plate(c,p,-.029,.055,.0014,iron);
    plate(c,p,-.039,.054,.0008,iron);
    plate(c,p,.029,.035,.003,iron);
    plate(c,p,.045,.036*clamp((.061-p.y)/.031,0.,1.),.015,iron*(1.7-1.3*x));
    plate(c,p,.032,.035,.0009,vec3(.25,.119,.03));
    plate(c,p,-.052,.056,.001,vec3(.094,.072,.052));
    plate(c,p,.065,.003,.008,iron);
    plate(c,p,.081,.0009,.019,iron);
}
// Cross-jointed basalt. The closest two fracture centers define a
// sloping face and an inset crack. Smaller fractures chip the edges.
vec3 basalt(vec2 p,float scale){
    vec2 uv=mat2(17.,4.,-8.,10.)*p*scale;
    uv+=.45*ridge(uv*3.)+.07*valueNoise(uv*17.);
    vec2 id=floor(uv),f=fract(uv),face=vec2(0.);
    float first=6.,second=6.,v=0.;
    for(int i=-1;i<=1;i++)for(int j=-1;j<=1;j++){
        vec2 o=vec2(i,j),r=hash22(id+o);
        vec2 q=f-o-.12-.76*r;
        float d=dot(q,q);
        if(d<first){second=first;first=d;face=q;v=r.x;}
        else second=min(d,second);
    }
    float gap=sqrt(second)-sqrt(first);
    float chips=ridge(uv*vec2(7.,3.));
    float wet=smoothstep(.03,.16,gap);
    float lit=smoothstep(.16,.48,face.y-face.x*(v-.3)+.61*(chips-.55)+.18*(v-.5));
    float schist=.28+.72*smoothstep(.32,.64,chips);
    return (iron*(.24+v)+vec3(.079,.136,.185)*lit*(.24+.64*v)
           +vec3(.036,.032,.023)*max(0.,-face.x))*schist*(.23+.77*wet);
}
// Projected wave slopes. Suppress short swells near the horizon.
vec3 sea(vec2 p,float t){
    float d=-p.y;
    vec2 uv=vec2(p.x*13./(.55+d),19.*log(.095+d));
    vec2 slope=vec2(0.);
    float freq=1.;
    for(int i=0;i<10;i++){
        vec2 rnd=hash22(vec2(i,12));
        vec2 k=vec2(rnd.x*2.-1.,1.+rnd.y);
        float phi=dot(k,uv)*freq+t*(1.+floor(float(i)*.25))+rnd.y*23.;
        slope+=k*cos(phi)*(.22-.013*float(i))*(1.-smoothstep(.9,2.8,px*19.*freq*k.y/(.095+d)));
        freq*=1.31;
    }
    slope+=vec2(.07,.134)*sin(uv.y*7.+4.*uv.x+4.*t);
    slope.y+=.56*(valueNoise(uv*vec2(3.6,2.)+vec2(sin(t),cos(t)))-.5);
    float reflection=p.x-beacon.x+slope.x*.29;
    float crest=smoothstep(.31,1.13,slope.y);
    vec3 c=mix(vec3(.005,.017,.028),vec3(.081,.152,.207),.25+.72*crest+.15*slope.x);
    c*=1.-.74*exp(-sqrL(reflection/.32));
    c+=fire*exp(-sqrL(reflection/.048))*pow(crest,3.)*(.51+max(0.,sin(t)));
    return mix(vec3(.082,.156,.19)+vec3(.156,.065,.022)*exp(-sqrL((p.x+.36)*2.8)),c,smoothstep(0.,.068,d))*exp(-3.8*d);
}
void cottage(inout vec3 c,vec2 q){
    plate(c,q,.019,.041,.025,vec3(.056,.073,.075));
    plate(c,q,.019,.022,.025,vec3(.129,.132,.12));
    plate(c,q-vec2(.027,0.),.053,.004,.019,iron);
    plate(c,q,.055,.046*clamp((.071-q.y)*35.,0.,1.),.014,iron);
    plate(c,q,.04,.045,.002,iron);
    for(int i=-1;i<2;i++){
        vec2 w=q-vec2(.026*float(i),.02);
        plate(c,w,0.,.006,.011,iron);
        plate(c,w,0.,.004,.008,fire*(i==1?.06:.85));
        plate(c,w,0.,.0008,.008,iron);
        c+=fire*.13*exp(-length(w)*87.);
    }
}
vec3 viewCoast(vec2 p,float t){
    vec2 b=p-beacon;
    float flash=pow(max(0.,sin(t)),18.);
    float haze=exp(-max(p.y,0.)*6.);
    float cloud=ridge(p*vec2(3.,8.)+vec2(.013*sin(t),1.2));
    float breakLight=exp(-sqrL((p.x+.36)*2.8));
    vec3 c=mix(vec3(.002,.009,.027),vec3(.136,.32,.46),haze);
    c+=vec3(.76,.28,.115)*breakLight*exp(-sqrL((p.y-.12)*5.3));
    c*=.34+1.02*smoothstep(.26,.74,cloud);
    for(int i=0;i<3;i++){
        float k=float(i);
        float hill=(ridge(vec2(p.x*3.,10.+k))-.29)*(.54-.14*k)-.018*k;
        vec2 fault=mat2(19.,-4.,11.,5.)*p+14.*k;
        fault.x+=.34*ridge(p*28.)+.084*valueNoise(p*84.);
        float snow=.5*ridge(fault)+.3*ridge(fault*vec2(3.8,2.))+.2*ridge(p*87.);
        snow-=.16*ridge(p*6.3+2.*k);
        float veil=exp(-max(0.,p.y+.14*(cloud-.5))*10.);
        vec3 mountain=vec3(.015,.039,.063)*(.45+snow);
        mountain+=vec3(.24,.19,.15)*smoothstep(.445,.695,snow+.58*(p.y-.14));
        mountain=mix(mountain,vec3(.12,.23,.31)+vec3(.37,.146,.047)*breakLight,(.21+.62*veil)*(1.-k*.36));
        mountain=mix(mountain,vec3(.12,.2,.24)+vec3(.221,.083,.025)*breakLight,.76*exp(-abs(p.y)*30.));
        c=mix(c,mountain,smoothstep(-.003,.003,hill-p.y));
    }
    if(p.y<0.)c=sea(p,t);
    float ground=.15-abs(b.x+.03)*.49+.18*(ridge(vec2(p.x*10.,1.3))-.5);
    ground=mix(.101+.009*valueNoise(p*68.),ground,smoothstep(.05,.131,abs(b.x)));
    float foot=-.104+.087*abs(b.x)+.046*ridge(p*vec2(9.,36.));
    float edge=max(p.y-ground,foot-p.y);
    if(edge<px)c=mix(c,basalt(p,1.)*(.36+.64*smoothstep(.0,.063,length(b+vec2(-.02,.36)))),cover(edge));
    if(abs(b.x)<.065&&b.y>-.4)station(c,b,flash);
    if(abs(b.x+.107)<.052)cottage(c,b+vec2(.107,.394));
    // Weathered parapet and handrail on the path to the keeper's house.
    if(b.x>-.078&&b.x<.102){
        float deck=-.363-.32*max(0.,abs(b.x)-.05);
        plate(c,b,deck,.102,.005,iron);
        plate(c,b,deck+.005,.102,.00075,vec3(.122,.13,.14));
        plate(c,b,deck+.021,.102,.0008,iron);
        plate(c,vec2(mod(b.x+.009,.018)-.009,b.y),deck+.012,.0008,.01,iron);
    }
    float spur=.088-.38*abs(b.x+.083)+.078*(ridge(vec2(p.x*22.,5.))-.44);
    spur=min(spur,.079+.017*valueNoise(p*69.));
    spur=max(spur,.086-.61*abs(b.x-.042)+.027*(ridge(vec2(p.x*44.,2.))-.5));
    float shelf=max(p.y-spur,foot-.012-p.y);
    if(shelf<px)c=mix(c,basalt(p+7.,1.6)*.63,cover(shelf));
    if(p.y<.02){
        float wash=ridge(p*vec2(24.,93.)+vec2(.38*sin(t),.42*cos(t)));
        float foam=exp(-sqrL((p.y-foot+.01+.023*(wash-.5))/.024));
        c+=vec3(.31,.5,.59)*smoothstep(.41,.81,wash)*foam*(1.-smoothstep(.275,.435,abs(b.x+.03)));
    }
    float reach=-cos(t);
    float along=b.x*reach;
    float cone=exp(-sqrL((b.y+.028*abs(b.x))/(.013+.073*abs(b.x))));
    c+=fire*cone*smoothstep(.0,.055,along)*smoothstep(.0,.17,abs(reach))*exp(-2.*length(b)/(.15+abs(reach)))*(.29+.74*cloud);
    c+=fire*(.19+flash*2.)*(exp(-length(b)*32.)+.07*exp(-length(b)*6.));
    return c*exp(-.64*dot(p-vec2(0,.2),p-vec2(0,.2)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    px=.51/iResolution.y;
    float phase=mod(iTime,3.)/3.;
    vec3 light=vec3(0.);
    for(int j=0;j<4;j++){
        vec2 p=(fragCoord+aaOffset(j)-.5*iResolution.xy)*.868/iResolution.y+vec2(0.,.202);
        light+=.25*tonemapAgX(viewCoast(p,6.2831853*phase)*1.25);
    }
    vec3 code=linearToSrgb(light);
    code+=ditherTPDF(fragCoord,int(floor(phase*180.+.0001)));
    fragColor=vec4(code,1.);
}
