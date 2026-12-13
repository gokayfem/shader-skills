// Pavonine | a train feather in raking light
// @render time=1.35
const float CHROMA=1.09;
const float FLEX=.022;
float bell(float x){return exp(-x*x);}


// Defocused train, with distant glints seen through the pupil.
vec3 behind(vec2 p,float t){
    vec2 b=p+vec2(.016*cos(t),.012*sin(t));
    float fog=valueNoise(b*2.);
    vec3 c=mix(vec3(.001,.003,.008),vec3(.019,.092,.077),fog*fog);
    for(int i=0;i<3;i++){
        float k=float(i);
        float a=b.x+.32*b.y-1.43*k+1.35+.29*sin(2.*b.y+k);
        float v=a+.43*b.y*b.y;
        float f=valueNoise(vec2(v*13.,k*4.));
        c+=bell(a*2.)*vec3(.018,.039,.025)*f*f*f;
        c+=bell((a-.37)*10.)*vec3(.08,.05,.018)*fog;
    }
    for(int i=0;i<32;i++){
        vec3 h=hash32(vec2(float(i),18.));
        float r=length(b-(h.xy-.5)*vec2(4.,2.4));
        c+=mix(vec3(.033,.109,.111),vec3(.27,.17,.061),h.x)*h.z*h.z*
           (1.-smoothstep(.035+.06*h.z,.087+.06*h.z,r));
    }
    return c;
}

// Material coordinates. Each barb leaves the taper, bows out and curls back.
vec3 vane(vec2 p,float t,vec3 bg,float px){
    float y=p.y;
    float side=sign(p.x);
    float x=abs(p.x);
    float base=max(-y-.29,0.);
    float flow=x*(1.+.42*y*y+.18*y+.08*x*x)+.66*base*base;
    flow+=x*(.042*sin(5.*y+side*4.*x)+.011*sin(13.*x+9.*y));
    float grid=flow*43.+.32*side;
    grid+=.55*valueNoise(vec2(grid*.31,y*2.+side*9.))+.13*sin(grid*.62+y*8.);
    // Longer free ends separate in uneven locks as the feather flexes.
    float freeEnd=smoothstep(.45,1.04,flow+.63*max(y,0.));
    grid+=freeEnd*(1.08*sin(.32*grid+5.*y+.21*sin(t+y))+
          .73*sin(.17*grid-9.*y)+.22*sin(.66*grid+13.*y));
    float id=floor(grid);
    vec3 h=hash32(vec2(id,side));
    float u=fract(grid)-.5;
    float tip=1.03+.33*h.z-.26*id/43.+.12*sin(id*1.7);
    float taper=1.-smoothstep(tip-.32,tip,y);
    float density=1.-smoothstep(.64,1.37,flow);
    float reach=taper*(.14+.86*density)*(.96+.11*h.y)*(1.-freeEnd*.58*h.x);
    float w=max(.02,reach);
    float v=u/w;
    float aa=px*43.*(1.+.42*y*y+1.3*base);
    float along=y*91.+h.x*78.+id*.71;
    float teeth=along-1.03*abs(u)+.14*sin(1.51*along);
    float fringe=.5+.5*cos(6.2831853*teeth);
    float rib=bell((v+.036)*12.);
    float edge=abs(u)-.49*reach-.038*fringe*reach;
    float halfWidth=min(.49,.5*aa);
    float mask=(1.-smoothstep(-halfWidth,halfWidth,edge))*smoothstep(0.,.09,reach);
    mask*=min(1.,reach/max(.01,aa));
    float fleck=valueNoise(vec2(id*17.,along*1.59));
    float glint=valueNoise(vec2(id*8.,along*.105));
    float angle=.43*sin(t-.94)+.29*cos(4.*y+2.*p.x)+.24*side;
    float radial=length(vec2(p.x*1.24,y*(1.-.18*y)));
    float r=radial+.048*(h.x-.5)+.027*(glint-.5)+.008*sin(y*22.+9.*p.x);
    vec3 dye=mix(vec3(.014,.078,.045),vec3(.071,.32,.175),h.y);
    dye=mix(dye,vec3(.42,.51,.086),bell((r-.77)*12.));
    dye=mix(dye,vec3(.48,.18,.044),1.-smoothstep(.63,.68,r));
    dye=mix(dye,vec3(1.,.56,.082),bell((r-.545)*26.));
    dye=mix(dye,vec3(.022,.10,.052),bell((r-.49)*38.));
    dye=mix(dye,mix(vec3(.013,.17,.65),vec3(.016,.76,.58),smoothstep(.28,.47,r+.06*angle)),1.-smoothstep(.455,.483,r));
    float eye=length(vec2(p.x*1.19,y+.052+.128*bell(p.x*8.)))+.012*(glint+h.x-1.);
    dye=mix(dye,vec3(.003,.005,.035)+vec3(.002,.022,.14)*smoothstep(.18,.29,eye),1.-smoothstep(.265,.302,eye));

    float sweep=.94*sin(t-.74);
    float s=CHROMA*smoothstep(-.62,.31,sweep+p.x+.25*y);
    float lobe=bell((p.x-.29*angle+.31*y-.12+.15*(h.y-.5))*2.9);
    float flash=bell((angle-.45*p.x+.44*(h.x-.5)+.34*(glint-.5))*5.);
    float light=.14+1.22*lobe+1.99*flash;
    float band=bell((r-.57)*12.);
    light+=band*(.44+2.15*bell((y+.32*sin(t))*5.));
    float facets=(.55+.92*fleck)*(.42+.98*fringe)*(.53+.96*glint);
    float relief=.46+.67*bell(v*2.4)-.74*bell((v-.073)*12.);
    vec3 color=max(vec3(0.),saturation(dye,s))*light*facets*relief;
    // Narrow, broken highlights on the lit shoulder of each keratin ridge.
    color+=vec3(.97,.92,.69)*bell((v+.14)*15.)*bell((angle+.45*(h.z-.5)-.14)*9.)
           *(.06+fleck)*(.16+band+.46*freeEnd);
    color+=rib*(.011+.092*flash+.35*band*glint)*vec3(1.,.77,.48);
    color+=vec3(.87,.98,1.)*flash*pow(fleck,5.)*fringe*.48*smoothstep(.17,.39,r);
    vec3 result=mix(bg*(1.-.87*density*taper),color,mask);

    float shaft=.024*max(0.,-y-.18);
    float d=x-shaft;
    float a=p.x/max(.0001,shaft);
    float grain=valueNoise(vec2(p.x*490.,y*6.));
    vec3 quill=vec3(.7,.44,.16)*(.18+.61*bell((a+.38)*1.8))*(.57+.58*grain);
    quill+=vec3(.57,.41,.24)*bell((a+.51)*12.)*(.3+grain);
    result*=1.-.78*bell((d-.002)*98.)*smoothstep(.0,.009,shaft);
    return mix(result,quill,(1.-smoothstep(-px,px,d))*smoothstep(0.,.004,shaft));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float t=6.2831853*fract(iTime/3.);
    float px=2./iResolution.y;
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 bg=behind(uv,t);
    vec3 sum=vec3(0.);
    // Tilted focal plane through the ocellus. Fixed aperture samples avoid temporal grain.
    float blur=smoothstep(.49,1.69,length((uv-vec2(.21,.055))*vec2(.89,1.22)));
    for(int i=0;i<16;i++){
        float a=float(i)*2.399963;
        vec2 disk=vec2(cos(a),sin(a))*sqrt((float(i)+.5)/16.);
        vec2 q=uv+disk*(.62*px+.008*blur*blur);
        vec2 p=mat2(.565,.82509,-.82509,.565)*(q-vec2(.21,.055))*.94;
        p.x+=.058*p.y*p.y+FLEX*sin(t-1.3*p.y)*(1.+.45*p.y);
        vec3 c=vane(p,t,bg,px*.27+.0016*blur*blur)*(max(.1,1.27-.21*dot(q,q)));
        sum+=c/(1.+c);
    }
    fragColor=vec4(linearToSrgb(sum/16.),1.);
}
