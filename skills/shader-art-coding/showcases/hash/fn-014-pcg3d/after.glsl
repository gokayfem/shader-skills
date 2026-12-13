// Ocellus | structural colour in a flexing butterfly wing
// @render time=0.19
const float FIELD = 26.;
const float APERTURE = 4.;
const int SAMPLES = 20;
const float SETAE = .068;
const float TAU_W = 6.2831853;
float bell(float x){return exp(-x*x);}

// Position within the curved surface -> follicle lattice.
vec2 wingSpace(vec2 uv,float t){
    vec2 p=mat2(.854,.52,.52,-.854)*uv*FIELD;
    p.y+=.42*cos(t)*(.6+.04*p.x);
    p.x+=.28*sin(t+.11*p.y)+.008*p.y*p.y;
    p+=vec2(.34*sin(.45*p.y+.09*p.x),.42*sin(.36*p.x+.08*p.y));
    p.x*=1.34;
    return p;
}
vec3 wing(vec2 p,float angle,float px){
    vec3 light=vec3(.007,.004,.003);
    // Draw deeper rows first so the free end overlaps the next root.
    for(int j=1;j>=-2;j--){
        float row=floor(p.y)+float(j);
        float shift=.5*mod(row,2.)+.17*sin(row*2.1);
        float col=floor(p.x-shift)+shift+.5;
        for(int i=-1;i<=1;i++){
            vec2 id=vec2(col+float(i),row);
            uvec2 site=uvec2(ivec2(floor(id)+256.));
            vec3 r=vec3(pcg3d(uvec3(site,0u))>>8u)/16777216.;
            vec3 s=vec3(pcg3d(uvec3(site,1u))>>8u)/16777216.;
            vec2 q=p-id-.38*(r.xy-.5);
            q.x+=(r.z-.5)*.41*q.y+.047*sin(3.5*q.y+6.*s.y);
            float w=.57+.118*s.x-.105*(q.y-.92)*(q.y-.92);
            float x=q.x/max(.2,w);
            float teeth=(2.5+floor(3.*s.z))*3.14159*x+s.x;
            float endY=1.34+.49*(s.y-.5)-.235*x*x+.067*cos(teeth)+.025*sin(teeth*2.+r.x*6.);
            // Uneven wear and split distal lobes.
            float chip=bell((x-.98*r.x+.48)*9.);
            endY-=.34*chip*smoothstep(.78,.94,s.z);
            float edge=max(max(abs(q.x)-w,q.y-endY),-.42-q.y);
            // Sparse tapered bristles extend beyond worn scales. Their shadows
            // separate from the shaft as it lifts clear of the row below.
            vec3 hair=vec3(pcg3d(uvec3(site,2u))>>8u)/16777216.;
            if(hair.x<SETAE){
                float h=(p.y-id.y-.63)/(1.12+hair.y);
                if(h>0. && h<1.){
                    float dx=p.x-id.x-.55*(s.x-.5)-h*(r.z-.5)-.32*h*h*(hair.z-.5);
                    float width=.043*(1.-h);
                    float cov=min(1.,2.*width/px);
                    float penumbra=bell((dx-.05-.13*h)/(.05+.09*h));
                    light*=1.-.62*penumbra*(1.-h);
                    float mask=1.-smoothstep(max(0.,width-.52*px),width+.52*px,abs(dx));
                    float shine=bell(5.*(angle+.048*p.x+hair.z-1.+h));
                    vec3 tint=vec3(.105,.053,.019)+vec3(1.,.74,.46)*shine;
                    light=mix(light,tint,cov*mask*smoothstep(0.,.13,h));
                }
            }
            if(edge>.43)continue;
            // Soft shadow offset away from the high left strip light.
            float occ=max(abs(q.x-.075)-w,q.y-endY-.105);
            occ=max(occ,-.48-q.y);
            light*=1.-.91*exp(-max(occ,0.)*9.)*(1.-smoothstep(.22,.43,edge));
            if(edge>px)continue;
            vec2 delta=(id-vec2(5.,2.))*vec2(.64,1.06);
            float radius=length(delta)+1.2*(s.z-.5)+.33*sin(.8*id.y);
            // A curved lamina and a bent tip give two distinct reflection lobes.
            float u=p.x/1.34;
            float fold=sin(.41*p.y+.12*u);
            float slope=angle+.065*u+.036*p.y+.25*fold
                         +.49*(r.z-.5)+.31*x+.14*q.y+.21*bell((endY-q.y)*6.);
            float sheen=bell(2.75*slope);
            float glint=bell(12.*(slope-.09));
            float hue=.5+.5*sin(3.9*slope+1.65*s.y+.21*p.y+.6*fold);
            vec3 metal=mix(vec3(.038,.058,.85),vec3(.004,1.18,.84),hue);
            vec3 c=vec3(.004,.012,.037)+metal*(.046+2.1*sheen);
            float gold=bell((radius-7.35)*.88);
            vec3 amber=mix(vec3(.34,.043,.002),vec3(1.9,.73,.065),s.x);
            vec3 velvet=vec3(.011,.005,.009)+metal*.021*sheen;
            if(radius<10.1+.42*r.z){
                c=velvet+amber*gold*(.54+.68*sheen+.34*fold);
                // Broken sliver of blue within the melanin field.
                float moon=bell((length(delta-vec2(.35,-.55))-5.)*1.26);
                c+=metal*moon*smoothstep(1.,4.,delta.y)*(.08+.85*sheen)*r.y;
            }
            float pearl=length((delta+vec2(1.8,1.6))*vec2(.8,1.33));
            c+=vec3(1.92,1.65,1.21)*(1.-smoothstep(.9,2.23,pearl-.45*r.z))*(.52+.86*s.z);
            // Longitudinal ribs fan out from the root. Filter near Nyquist.
            float rib=TAU_W*((q.x-.105*x*(q.y-.6))*(6.+s.z*2.8)+r.x);
            float bands=cos(rib)*(1.-smoothstep(.028,.085,px));
            float relief=.74+.32*bands;
            float curl=bell((edge+.029)*31.);
            float fleck=valueNoise(vec2(x*8.,q.y*15.)+id*19.);
            c*=relief*(.55+.78*r.x)*(.62+.46*q.y)*(.62+.78*fleck);
            c+=vec3(.62,.85,1.)*(.016*sheen+1.26*glint)*(.6+.4*bands)*s.y*s.y*fleck;
            c+=vec3(.58,.82,1.)*curl*(.008+.34*sheen)*(.54-.46*x)*fleck;
            light=mix(light,c,1.-smoothstep(-.48*px,.48*px,edge));
        }
    }
    return light;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(fragCoord-.5*iResolution.xy)/iResolution.y;
    float t=TAU_W*fract(iTime/3.);
    float px=FIELD/iResolution.y;
    float defocus=dot(uv,vec2(.61,1.))+.08*cos(t);
    float blur=.57+APERTURE*defocus*defocus*iResolution.y/540.;
    vec3 c=vec3(0.);
    for(int k=0;k<SAMPLES;k++){
        float a=2.399963*float(k);
        vec2 off=vec2(cos(a),sin(a))*sqrt((float(k)+.5)/float(SAMPLES));
        vec2 p=wingSpace(uv+off*blur/iResolution.y,t);
        c+=wing(p,.78*sin(t)-.22,px);
    }
    c*=2.06*exp(-2.15*dot(uv,uv))/float(SAMPLES);
    fragColor=vec4(linearToSrgb(tonemapAgX(c)),1.);
}
