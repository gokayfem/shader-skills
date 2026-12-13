// Lepidoptera | blue hour
// @render time=0.12
#define DEBUG_MODE 0
// @variant DEBUG_MODE=5
const float PATCH = 3.1;
const float ROCK = .54;
const float DENSITY = 10.5;

// Overlapping charts of rippled chitin. xyz = tilt, optical thickness, wear.
vec3 film(vec2 p) {
    mat3 tri = triangleTileWeights(p*PATCH);
    vec3 c = vec3(0.);
    float total = 0.;
    for(int i=0;i<3;i++){
        vec3 s = hash32(tri[i].xy);
        float w = tri[i].z*tri[i].z;
        vec2 q = rot2(s.x*2.)*p + s.yz;
        c += w*(s + .21*sin(TAU*(q.x*3.+q.y*2.)+6.*s));
        total += w;
    }
    return c/total;
}
float bell(float x){return exp(-x*x);}

// Local distance to a rib, retaining its side for the tangent highlight.
float rib(vec2 p,out float branch){
    float v=p.y-.38*p.x+.12-.083*sin(2.7*p.x);
    float b=v-.93*(1.-exp(-1.45*max(p.x+.64,0.)));
    float t=v+1.04+.21*p.x;
    branch=0.;
    if(abs(t)<abs(v)){ v=t; branch=-1.; }
    if(abs(b)<abs(v)){ v=b; branch=1.; }
    return v+.002*sin(34.*p.x)+.003*sin(13.*p.x);
}
vec3 wing(vec2 p,float a){
    vec3 f=film(p);
#if DEBUG_MODE == 5
    return f;
#endif
    float branch;
    float v=rib(p,branch);
    float d=abs(v);
    vec2 g=p+vec2(3.75,1.6);
    vec2 st=vec2(atan(g.y,g.x)*3.6,length(g)*1.22);
    st+=.037*sin(st.yx*5.+sin(7.*p))+.022*(f.xy-.5);
    st*=DENSITY;
    float margin=p.x-.21*p.y+.12*sin(5.*p.y);
    float spot=length((p-vec2(1.33,.04))*vec2(.77,1.));
    float angle=.53*p.x-.28*p.y+ROCK*sin(a)+.43*(f.x-.5)+.1*sin(7.*v+.5*cos(a));
    vec3 col=vec3(.004,.008,.016);
    // Draw distal ranks first. Two possible plates per rank cover the seam.
    for(int j=2;j>=0;j--){
        float row=floor(st.y)+float(j)-1.;
        float x=st.x+hash11(row);
        for(int k=0;k<2;k++){
            vec2 id=vec2(floor(x+.5)+float(k),row);
            vec3 r=hash32(id);
            vec3 s=hash32(id+65.);
            vec2 q=vec2(x-id.x+.5,st.y-row)+.25*(r.xy-.5);
            q.x+=(.36*(r.z-.5)+.22*(f.x-.5))*q.y;
            q.y+=.24*(s.x-.5);
            float u=q.x*(.94+.25*s.y+.11*q.y*q.y);
            float tooth=cos(u*(23.+8.*r.x)+s.z*6.);
            float chip=smoothstep(.79,.98,s.z)*bell(11.*(u-r.x+.5));
            float h=.57-q.y-.85*u*u+.046*tooth-.21*chip;
            float b=.54-abs(u)-.12*max(0.,-q.y);
            float cut=min(min(h,b),q.y+.86);
            if(cut<-.27) continue;
            col*=1.-.80*smoothstep(-.27,.015,cut);
            if(cut<-.032) continue;
            float phi=TAU*(u*(8.+3.*s.y)+.06*sin(5.*q.y+6.*s.x));
            float visibility=smoothstep(260.,610.,iResolution.y);
            float line=.5+(.21+.29*visibility)*cos(phi);
            float crossbar=sin(58.*q.y+2.*sin(phi)+s.y*20.);
            float ridge=pow(line,3.);
            float slope=angle+.39*(s.x-.5)+.33*u+.16*q.y+.065*(.4+.6*visibility)*sin(phi);
            float shine=bell(5.2*(slope+.042*cos(a)));
            float hue=smoothstep(-.36,.36,slope+.28*(f.y-.5)+.23*(r.x-.5));
            vec3 base=mix(vec3(.016,.016,.31),vec3(.002,.17,.94),smoothstep(.02,.57,hue));
            base=mix(base,vec3(.003,.71,.69),smoothstep(.53,1.,hue));
            float ink=smoothstep(.02,.09,d-.053*r.y+.035*(f.z-.5))*
                smoothstep(.0,.13,1.1-margin+.12*(r.x-.5)+.14*(f.y-.5));
            vec3 brown=mix(vec3(.009,.004,.004),vec3(.093,.044,.022),s.x*s.x);
            brown=mix(brown,vec3(.95,.69,.33),1.-smoothstep(.11,.19,spot+.066*(r.x-.5)));
            vec3 scale=mix(brown*(.44+.42*shine),base*(.08+.46*bell(2.8*slope)+1.46*shine),ink);
            float light=(.32+.74*line+.41*ridge+.115*visibility*crossbar)*(.33+1.15*s.z);
            light*=.26+.74*smoothstep(-.67,.29,q.y);
            scale*=light*(.39+.61*smoothstep(0.,.18,b));
            scale+=vec3(.6,.87,1.)*(.012+.74*shine)*ridge*bell(11.*(slope+.11))*(.15+r.z);
            scale+=mix(vec3(.12,.065,.029),base,ink)*bell(28.*h)*(.12+.72*line)*(.24+.76*shine);
            col=mix(col,scale,smoothstep(-.032,.032,cut));
        }
    }
    // Raised cuticle and bristles
    float width=.024+.008*sin(3.*p.x)+.008*f.y;
    float z=v/width;
    col*=1.-.81*bell((v+.024)/.055);
    float grain=valueNoise(vec2(97.*p.x,11.*z));
    z+=.057*(grain-.5)+.033*sin(159.*p.x+z*2.);
    vec3 vein=vec3(.037,.018,.011)*(.25+grain)+vec3(.46,.31,.16)*bell(5.*(z-.38-.12*sin(a)))*grain;
    vein+=vec3(.22,.23,.26)*bell(14.*(z+.76))*(.12+grain*grain);
    col=mix(vein,col,smoothstep(.9,1.04,abs(z)));
    for(int i=0;i<4;i++){
        float cell=floor(34.*p.x)-float(i);
        vec3 seed=hash32(vec2(cell,branch));
        float t=(34.*p.x-cell-seed.x)/(1.45+2.4*seed.y);
        float hair=v-sign(seed.z-.5)*(.011+.066*t*(.4+seed.x)+.008*sin(4.*t));
        if(t>0.&&t<1.) col=mix(col,vec3(.28,.138,.045)*(.22+seed.y),bell(hair/(.003-.002*t)));
    }
    return col;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float a=TAU*fract(iTime/3.);
    vec3 c=vec3(0.);
    for(int i=0;i<16;i++){
        float theta=2.4*float(i);
        vec2 disc=vec2(cos(theta),sin(theta))*sqrt((float(i)+.5)/16.);
        float blur=.53+3.5*smoothstep(.52,1.85,abs(uv.x*.65+uv.y+.1*sin(a)));
        vec2 p=uv+disc*blur*2./iResolution.y;
        p.y+=.027*sin(a+.9*p.x)+.014*cos(a*2.+p.x);
        p.x+=.019*cos(a)*p.x;
        c+=tonemapAgX(wing(p,a)*2.3*exp(-.35*dot(p,p)));
    }
    fragColor=vec4(linearToSrgb(c/16.),1.);
}
