// EMBER • thermal expansion in a vintage pilot lamp
// @render time=1.05
const float span=350.;
const float turns=12.;
const float gauge=6.4;
const float drop=21.;
const vec3 amber=vec3(1.,.217,.025);
const vec3 sky=vec3(.42,.73,1.);
float bell(float x){return exp(-x*x);}
float cover(float d,float px){return 1.-smoothstep(-.68*px,.68*px,d);}
float axisY(float x,float sag){
    float s=x/span;
    return 55.-(66.+drop*sag)*(1.-s*s)+4.*sin(s*3.141593);
}
// The wire straightens into each ferrule. The view foreshortens its depth.
vec3 wind(float u,float sag){
    float a=6.2831853*u+3.14159265+.12*sin(u*2.32);
    float x=span*(2.*u/turns-1.);
    float r=(54.+1.6*sin(3.1*u)+sag)*smoothstep(.28,1.42,min(u,turns-u));
    return vec3(x+.46*r*sin(a),axisY(x,sag)+r*cos(a),r*sin(a));
}
vec3 room(vec2 p,float heat){
    float rim=length((p-vec2(40.,-172.))*vec2(.85,1.))-465.;
    vec3 c=sky*(.003+.045*bell((p.x+360.+.36*p.y)/133.)+
        .057*bell(rim/19.)+.04*bell((rim+28.)/6.));
    c+=amber*(.014+heat*.041)*bell((rim+45.)/50.);
    for(int j=0;j<24;j++){
        vec3 h=hash32(vec2(43.,float(j)));
        vec2 center=(h.xy-.5)*vec2(1150.,740.);
        float radius=12.+64.*h.z;
        float d=length((p-center)*vec2(1.14,1.))-radius;
        c+=mix(sky,amber,step(.54,h.x))*(.006+.053*h.z*h.z)*
           (cover(d,26.)+.35*bell(d/8.))*smoothstep(35.,240.,abs(center.y));
    }
    return c;
}
// Drawn nickel leads and swaged end sleeves. Keep machining marks in local coordinates.
vec3 mount(vec3 c,vec2 p,float heat,float px){
    float side=sign(p.x);
    vec2 q=vec2(abs(p.x)-span,p.y-55.);
    vec2 v=normalize(vec2(.31+.03*side,1.));
    vec2 uv=vec2(dot(q,vec2(v.y,-v.x)),dot(q,v));
    float d=sdSegment(q,-540.*v,vec2(0.))-14.;
    float grain=valueNoise(uv*vec2(1.3,.032)+side*11.);
    float oxide=valueNoise(uv*.11);
    float h=uv.x/14.+.064*(grain-.5)+.04*(oxide-.5);
    float shine=.06+.72*bell((h-.63)*7.)+1.9*bell((h-.74)*34.)+.32*bell((h+.87)*18.);
    float bounce=heat*(.1+2.8*bell((h+.46)*7.))*bell((uv.y+95.)/179.);
    vec3 rod=(sky*shine*(.4+.45*oxide)+amber*bounce)*(.72+.55*grain);
    rod*=.16+.84*smoothstep(17.,39.,-uv.y);
    c=mix(c,rod,cover(d,px));
    vec2 f=q+vec2(5.,0.);
    float lip=abs(f.x)-20.;
    float groove=bell((abs(f.x)-14.)/1.7);
    float wall=18.-2.*groove;
    float edge=sdBox(f,vec2(20.,wall-4.))-4.;
    float grit=valueNoise((f+side*92.)*.58);
    float wear=valueNoise(f*.18+side*8.);
    float n=f.y/wall+.1*(grit-.5)+.12*(wear-.5);
    float bevel=smoothstep(-1.,4.,lip);
    float key=.04+.65*bell((n-.55)*5.)+2.*bell((n-.72)*19.)+.23*bell((n+.91)*16.);
    vec3 sleeve=(sky*key+amber*(.12+heat*1.7)*(.08+bell((n+.32)*6.)))*
        (.36+.52*grit+.37*wear)*(1.-.69*groove);
    sleeve=mix(sleeve,(f.x<0.?amber*(.16+heat):sky*.06)*(.55+grit),bevel);
    sleeve+=sky*bell((edge+1.3)*1.4)*(.22+.6*grit);
    c=mix(c,sleeve,cover(edge,px));
    return c;
}
// Two depth layers prevent one turn from cutting through the next.
// Each vec4 stores nearest projected distance, curve parameter, depth and signed offset.
vec3 tungsten(vec3 c,vec4 hit,float heat,float px){
    float u=hit.y;
    float ends=min(u,turns-u);
    float k=heat*smoothstep(.32,2.65,ends)*(.96+.04*sin(4.5*u));
    float rough=valueNoise(vec2(116.*u,hit.w*.48));
    float n=hit.w/gauge+.065*(rough-.5);
    float z=hit.z/56.;
    float diffuse=.04+.48*bell((n-.51)*6.)+1.25*bell((n-.72)*18.)+.23*bell((n+.85)*11.);
    vec3 metal=mix(sky,vec3(.91,.65,.43),.49)*diffuse*(.45+.67*rough);
    vec3 hot=vec3(1.,.036+.37*k*k,.003+.11*k*k)*k*k*(6.4+4.8*z);
    vec3 wire=metal*(1.-.72*k)+hot*(1.18-.64*n*n)*(.93+.13*rough);
    return mix(c,wire,cover(hit.x-gauge,px+1.65*max(0.,-z)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float px=540./iResolution.y;
    vec2 screen=(fragCoord-.5*iResolution.xy)*px;
    vec2 p=mat2(.97014,-.24254,.24254,.97014)*screen;
    float t=6.2831853*fract(iTime/3.);
    float heat=.54-.46*cos(t+.23*sin(t));
    float sag=.5-.5*cos(t-.42);
    vec3 c=mount(room(screen,heat),p,heat,px);
    float v=clamp(.5*(1.+p.x/span)*turns,0.,turns);
    vec4 back=vec4(1000.,0.,0.,0.),front=back;
    float glow=0.;
    if(abs(p.y)<161. && abs(p.x)<410.){
        int start=int(floor(v*40.))-54;
        vec3 a=wind(float(start)/40.,sag);
        for(int i=1;i<=108;i++){
            float u=float(start+i)/40.;
            vec3 b=wind(u,sag);
            if(u>0. && u<=turns){
                float d=sdSegment(p,a.xy,b.xy);
                vec2 ab=b.xy-a.xy;
                float h=clamp(dot(p-a.xy,ab)/max(dot(ab,ab),1e-7),0.,1.);
                float z=mix(a.z,b.z,h);
                float along=u+(h-1.)/40.;
                float s=sign(dot(p-a.xy,vec2(-ab.y,ab.x)));
                vec4 hit=vec4(d,along,z,d*s);
                if(z<0.){if(d<back.x)back=hit;}
                else if(d<front.x)front=hit;
                glow+=bell(d/17.)*length(ab)*smoothstep(.4,2.5,min(along,turns-along));
            }
            a=b;
        }
    }
    c*=1.-.75*bell(min(front.x,back.x)/12.);
    // Where a continuous bend straddles the layer boundary use only its
    // closest point. Otherwise the artificial half-turn cap prints a ring.
    if(abs(front.y-back.y)<.24 && min(front.x,back.x)<16.){
        if(back.x<front.x)front=back;
        back.x=1000.;
    }
    c=tungsten(c,back,heat,px);
    c=tungsten(c,front,heat,px);
    // A pressed band captures the cold tail inside the terminal.
    vec2 f=vec2(abs(p.x)-span+4.,p.y-55.);
    float strap=sdBox(f,vec2(6.,12.))-3.;
    float fleck=valueNoise(f*.62+sign(p.x)*17.);
    float ridge=(f.y+1.1*(fleck-.5))/15.;
    float fillet=bell((strap+1.1)/.82);
    vec3 clip=sky*(.025+.63*bell((ridge-.43)*4.)+1.5*bell((ridge-.62)*14.)+
              .22*bell((ridge+.86)*12.)+.42*fillet);
    clip+=amber*(.09+.53*heat)*bell((ridge+.29)*4.);
    clip*=(.46+.76*fleck)*(1.-.77*smoothstep(6.,9.,abs(f.x)));
    c*=1.-.84*cover(strap-2.,4.);
    c=mix(c,clip,cover(strap,px));
    float halo=bell((p.y-axisY(p.x,sag))/104.)*bell(pow(abs(p.x)/299.,4.));
    c+=amber*heat*heat*(.009*glow+.24*halo);
    // Soft virtual image in the far wall of the lamp envelope.
    vec2 g=p-vec2(7.,-171.);
    float echo=bell((g.y-axisY(g.x,sag)*.43)/31.)*bell(g.x/219.);
    c+=amber*heat*heat*echo*(.023+.039*bell(sin(g.x*.073+.6)*1.5));
    c*=1.-.34*dot(screen/580.,screen/580.);
    fragColor=vec4(linearToSrgb(tonemapAgX(c))+ditherTPDF(fragCoord,0),1.);
}
