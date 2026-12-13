// Cathode exercise • 139
// @render time=1.55
const float pitch=1.45;

float bell(float x){return exp(-x*x);}
float wire(vec2 p,vec2 a,vec2 b){
    vec2 v=b-a;
    return length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.0,1.0));
}
// Three bent wire cathodes
vec3 digits(vec2 p){
    float one=min(wire(p,vec2(.045,-.47),vec2(.045,.47)),wire(p,vec2(.045,.47),vec2(-.165,.27)));
    vec2 q=vec2(p.x,abs(p.y)) -vec2(-.04,.235);
    float three=abs(length(q)-.235);
    if(q.x<0.0)three=min(length(q-vec2(0,-.235)),length(q-vec2(0,.235)));
    three=min(three,wire(q,vec2(0,.235),vec2(-.21,.235)));
    vec2 r=p-vec2(0,.22);
    float nine=min(abs(length(r)-.25),wire(r,vec2(.217,-.124),vec2(-.108,-.69)));
    return vec3(one,three,nine);
}
vec3 power139(float id){
    float t=mod(mod(iTime,3.)+.16-.21*id+id,3.0);
    vec3 a=abs(mod(t-vec3(.5,1.5,2.5)+1.5,3.0)-1.5);
    // Pulse overshoot and relaxation of the driver current
    float age=fract(t+.05);
    float current=.76+.49*(exp(-age*4.)-exp(-4.))*smoothstep(0.,.055,age)+.045*sin(6.2831853*t);
    return current*(1.0-smoothstep(vec3(.475),vec3(.525),a));
}
// Distant bench lights, outside the focal plane.
vec3 room(vec2 p){
    vec3 col=vec3(.028,.083,.109)*(.16+.84*bell((p.x+1.5)*.74))*smoothstep(-1.,1.6,p.y);
    for(int j=0;j<21;j++){
        vec2 a=hash22(vec2(j,87.));
        vec2 q=p-(a*vec2(5.,2.3)-vec2(2.5,.75));
        float r=.052+.18*hash12(a);
        float k=length(q)/r;
        col+=mix(vec3(.06,.27,.36),vec3(.61,.22,.056),step(.56,a.y))*
          (.39*bell(k)+.25*(1.-smoothstep(.62,1.19,k)))*a.x;
    }
    return col;
}
float band139(float x,float w,float f){return 1.-smoothstep(w,w+f,abs(x));}
float hexGrid(vec2 p){
    vec2 s=vec2(1.,1.73205);
    vec2 a=mod(p,s)-.5*s,b=mod(p+.5*s,s)-.5*s;
    vec2 q=abs(dot(a,a)<dot(b,b)?a:b);
    return .5-max(q.x,dot(q,vec2(.5,.866025)));
}
// Rolled brass with blackened grooves, lathe marks and chipped lacquer.
vec3 collar(vec2 p,float seed){
    float u=asin(clamp(p.x/.643,-1.,1.)),v=p.y+.88;
    vec2 uv=vec2(u+seed*21.,v);
    float patina=valueNoise(uv*vec2(9.,37.));
    float grain=valueNoise(uv*vec2(87.,250.));
    float cut=abs(abs(v)-.076);
    float edge=abs(v)-.099;
    float flutes=.5+.5*cos(u*144.);
    float grip=band139(v,.044,.004);
    float a=u+.035*grain+.14*grip*(flutes-.5);
    float lighting=.065+.13*patina+1.8*bell((a+.6)/.21)+.55*bell((a-.92)/.23)
       +.45*bell((a+.31)/.045)+.27*bell((a+.91)/.05);
    float bevel=bell((edge+.005)/.006)+.68*bell((cut-.011)/.004);
    vec3 c=vec3(.53,.25,.072)*lighting*(.37+.5*grain+.42*patina);
    c+=vec3(.78,.51,.23)*bevel*(.11+lighting);
    c+=vec3(.34,.52,.68)*bell((a+1.06)/.09);
    c+=vec3(.41,.063,.01)*bell((v-.114)*38.);
    c*=1.-.82*band139(cut,.002,.005);
    c*=1.-grip*(.46+.43*flutes);
    return c*smoothstep(-.124,-.096,v);
}
vec3 study(vec2 uv){
    float id=clamp(domRepeatId(uv.x,pitch),-1.,1.);
    float seed=hash12(vec2(id,6.));
    vec2 p=uv-vec2(id*pitch,.058*id);
    p*=1.+.049*id;
    float x=p.x,y=p.y,ax=abs(x);
    vec3 col=room(uv)*.47;
    vec3 power=power139(id);
    float energy=dot(power,vec3(.68,1.,1.12))*(.93+.14*seed);
    vec3 glow=vec3(1.,.077,.003);
    float z=sqrt(max(0.,.59*.59-x*x));
    float h=y+.24*z;
    // Steel instrument face and contact under the socket
    if(uv.y<-.62+.04*uv.x){
        vec2 table=vec2(uv.x,(uv.y+1.-.04*uv.x)/.24);
        float grain=valueNoise(table*vec2(32.,115.));
        vec3 steel=vec3(.019,.034,.047)*(.62+.47*grain)*(.42+valueNoise(table*6.));
        steel+=vec3(.085,.16,.2)*bell((table.x+2.)*2.)*(.55+.42*grain);
        // Overlapping penumbrae extend past the nearest cell.
        float visibility=1.;
        for(int k=-1;k<=1;k++){
            float cell=float(k);
            vec2 delta=(uv-vec2(cell*pitch,.058*cell))*(1.+.049*cell);
            float radius=length(vec2(delta.x,(delta.y+1.)/.24));
            float illum=dot(power139(cell),vec3(.68,1.,1.12));
            steel+=glow*.146*illum*bell((delta.x+.04)/.36)*(.43+grain);
            visibility*=smoothstep(.635,.78,radius)*(.37+.63*smoothstep(.65,1.34,radius));
        }
        steel*=visibility;
        col=mix(col,steel,smoothstep(.0,.15,-uv.y-.62+.04*uv.x));
    }
    vec2 g=vec2(x,max(0.,y-.49));
    float d=length(g)-.59;
    float lean=.018*(seed-.5);
    vec2 cp=p-vec2(.04*id+.024+lean,.03);
    vec3 dist=digits(cp);
    float hot=dot(exp(-dist*27.),power);
    float halo=dot(exp(-dist*7.),power);
    // Evacuation pip
    float pip=ax-(.019+.078*bell((y-1.054)/.052));
    if(y>1.03 && y<1.17 && pip<0.)
        col=col*.38+vec3(.22,.44,.56)*(bell((pip+.009)/.008)+bell((y-1.16)/.006));
    if(d<0. && h>-.9){
        vec3 n=vec3(g,sqrt(max(.0,.59*.59-dot(g,g))))/.59;
        float u=asin(clamp(x/.59,-1.,1.));
        vec2 glass=vec2(u+seed*11.,y);
        float ripple=valueNoise(glass*vec2(18.,10.))-.5;
        float dust=valueNoise(glass*vec2(107.,156.));
        col*=.13+.19*abs(n.x);
        col+=vec3(.009,.022,.029)*bell((n.x+.45)/.42);
        // Rear ceramic discs, stamped metal rim and internal supports
        float rz=sqrt(max(0.,.45*.45-x*x));
        float plate=abs(y-.02)-.635;
        if(ax<.45 && abs(plate)<.024+.24*rz){
            col=vec3(.032,.028,.023)*(.53+.74*dust)+glow*.085*energy*bell(x/.28)*(.78+.4*dust);
            if(abs(plate+.24*rz)<.026)col=vec3(.39,.3,.2)*(.14+.93*bell((x+.21)/.08)+.54*bell((x-.31)/.06)+bell((plate+.24*rz-.017)/.005))*(.52+.6*dust);
        }
        if(y<.69 && y>-.91 && ax<.4){
            float rod=abs(ax-.362);
            if(rod<.019) col=vec3(.39,.43,.41)*(.12+bell((rod-.008)/.005))+glow*.13*energy;
            if(rod<.036 && abs(plate)<.061)col=vec3(.69,.52,.33)*(.24+bell((rod-.015)/.009));
            if(ax<.29 && y<-.49 && y>-.9){
                float lead=abs(fract((x+lean)*9.)-.5);
                if(lead<.092)col=vec3(.44,.32,.21)*(.23+.6*bell((lead-.04)/.035));
            }
        }
        // Black phenolic plug with a brass seating lip captures the leads
        float seat=y+.24*sqrt(max(.0,.494*.494-x*x))+.735;
        if(ax<.494 && seat<.0){
            col=vec3(.014,.011,.01)+vec3(.12,.15,.16)*bell((x+.26)/.049);
            col+=vec3(.52,.22,.056)*bell((seat+.009)/.006)*(.4+energy*bell(x/.27));
        }
        float cold=min(dist.x,min(dist.y,dist.z));
        col=mix(col,vec3(.021,.016,.012)+vec3(.065,.048,.029)*bell((cold-.006)/.002),band139(cold,.005,.004));
        col+=glow*(.065*halo+.74*hot);
        col+=vec3(7.2,.64,.023)*dot(power,exp(-dist*dist*3050.));
        col+=vec3(1.5,.56,.12)*dot(power,exp(-dist*dist*21800.));
        // Wrapped honeycomb anode
        if(ax<.403){
            float f=y+.24*sqrt(max(0.,.405*.405-x*x));
            if(abs(f-.02)<.61){
                vec2 mesh=vec2(.405*asin(x/.405),f)*24.+seed;
                float seam=hexGrid(mesh);
                float mask=(1.-smoothstep(.018,.11,seam))*(1.-smoothstep(.346,.405,ax));
                col=mix(col,vec3(.014,.015,.015)+vec3(.055,.048,.038)*bell((seam-.046)/.028)+glow*.25*hot,.68*mask);
            }
        }
        // Reflected strip lights in curved envelope
        n=normalize(n+vec3(.012*ripple,.008*ripple,0.));
        vec3 r=reflect(normalize(vec3(.09+.12*id,-.24,-1.)),n);
        float key=band139(r.x+.88,.028,.016)*band139(r.y-.1,.59,.045)*smoothstep(-.18,.04,r.z);
        float fill=bell((r.x-.76)/.056)*band139(r.y,.49,.18)*smoothstep(.0,.2,r.z);
        float fres=.04+.96*pow(1.-n.z,4.);
        vec3 sky=vec3(.58,.81,1.);
        col+=sky*(key*.53+.18*fill+.88*bell((r.y-.81)/.048)*band139(r.x+.26,.32,.04)*smoothstep(.0,.16,r.z))*(.64+.49*dust);
        col+=sky*(.23*bell((d+.015)/.006)+.068*bell((d+.039)/.009)+fres*.14);
        col+=glow*energy*(.48*bell((ax-.51)/.018)*bell(y/.48)+.24*bell((h+.71)/.027));
        // Inner surface ghost and a grazing reflection from the adjacent bulb
        col+=sky*(.24*bell((r.x+.813)/.014)*smoothstep(.08,.31,r.z)*band139(r.y,.47,.15)
                   +.13*bell((d+.026)/.004)*bell((n.x+.77)/.41));
        float neighbor=id+sign(x);
        if(abs(neighbor)<1.5)col+=glow*dot(power139(neighbor),vec3(.25,.46,.57))
             *bell((ax-.556-.004*ripple)/.009)*bell((y-.03)/.43);
        col+=sky*smoothstep(.926,.995,dust)*(.046+.28*fres);
    }
    // Elliptical upper face of the socket closes the gap around the envelope.
    float flange=length(vec2(x,(y+.77)/.24));
    if(flange<.643 && (ax>.59 || h<-.77))
        col=vec3(.24,.102,.032)*(.5+.7*bell((flange-.626)/.009));
    float b=y+.24*sqrt(max(.0,.643*.643-x*x));
    if(ax<.643 && b<-.77 && b> -1.)col=collar(vec2(x,b),seed);
    col+=glow*(.27*hot+.086*halo)*(.88+.24*seed);
    return col*(1.-.29*dot(uv,uv)/7.);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 sum=vec3(0);
    for(int i=0;i<4;i++){
        vec2 off=(vec2(i%2,i/2)-.5)*.5;
        vec2 p=(2.*(fragCoord+off)-iResolution.xy)/iResolution.y*1.385-vec2(0.,.047);
        sum+=tonemapAgX(study(p)*1.55);
    }
    fragColor=vec4(linearToSrgb(sum*.25),1.);
}
