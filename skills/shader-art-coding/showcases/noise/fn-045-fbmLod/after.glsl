// UNDERTOW • late light on an basalt strand
// @render time=0.45
const float RUNUP = .235;
const float EXPOSURE = 1.45;
const vec2 SUN = vec2(-.94,.341);
float grain(vec2 q) {
    float pixel = max(length(dFdx(q)),length(dFdy(q)));
    return fbmLod(q,8,pixel);
}
// Clipped, tilted cooling blocks. Intersect a low roof with five pairs of facets.
float block(vec2 p, vec2 center, vec2 size, float tilt) {
    vec2 v = p-center;
    vec2 a = vec2(cos(tilt),sin(tilt));
    vec2 q = vec2(dot(v,a),dot(v,vec2(-a.y,a.x)))/size;
    float edge = max(max(abs(q.x),abs(q.y)),max(abs(.79*q.x+.59*q.y),abs(.57*q.x-.87*q.y)));
    edge=max(edge,abs(.95*q.y-.28*q.x+.12));
    float top = min(.68+.21*q.x-.12*q.y,.82-.38*q.x-.25*abs(q.y));
    float wall = 1.8*(1.-edge);
    float bevel = max(.15-abs(top-wall),0.);
    return size.y*(min(top,wall)-bevel*bevel/.6);
}
float reef(vec2 p) {
    float h = block(p,vec2(.51,.145),vec2(.29,.207),.48);
    h=max(h,block(p,vec2(.28,.014),vec2(.152,.132),.93));
    h=max(h,block(p,vec2(.75,.30),vec2(.139,.112),.08));
    h=max(h,block(p,vec2(.43,.37),vec2(.117,.077),-.27));
    h=max(h,block(p,vec2(.59,-.086),vec2(.115,.085),.3));
    h=max(h,block(p,vec2(.09,-.18),vec2(.106,.083),.58));
    h=max(h,block(p,vec2(-.09,-.21),vec2(.055,.051),.08));
    h=max(h,block(p,vec2(.91,.395),vec2(.066,.055),.75));
    h=max(h,block(p,vec2(1.15,-.42),vec2(.115,.079),-.33));
    h=max(h,block(p,vec2(1.30,-.46),vec2(.051,.037),.75));
    // Cooling joints cut across the larger blocks.
    float seam = p.y-.39*p.x+.102+.024*sin(16.*p.x)+.007*sin(39.*p.x);
    float branch = abs(p.x+.27*p.y-.447-.034*sin(p.y*17.))+max(-seam,0.);
    float joint = min(branch,abs(seam)+max(.0,p.x-.63)*.42);
    return h-.036*exp(-joint*135.)*smoothstep(.005,.055,h);
}
float sq(float x){return x*x;}
struct Relief {
    float bed,silt,grit,chip,base,h,shore,dam,curl,froth,fizz,d,seaLevel,contact,crest,chop,web;
    vec2 rockUV;
    vec3 heights;
};
// Evaluate the same three surfaces at adjacent points for continuous normals.
Relief sampleBeach(vec2 u, float t) {
    vec2 p = mat2(.84,-.542586,.542586,.84)*u;
    float bed = grain(p*2.8);
    float silt = grain(p*vec2(23.,6.));
    float grit = .8*grain(91.*u)+.6*grain(103.*p+3.);
    float chip = grain(u*34.);
    vec2 warp = vec2(grain(u*9.),grain(u*11.+17.));
    vec2 rockUV = u+.032*warp+.006*vec2(chip,grit);
    float base = reef(rockUV);
    float h = base+.009*chip+.003*grit+.021*warp.x;
    float shore = p.x+.14*bed+.025*silt;
    float surge = t+.87*p.y+.48*bed;
    float tide = .392+RUNUP*sin(surge);
    float dam = exp(-max(0.,-base)*9.);
    vec2 q = p-vec2(tide-.11*dam,.063*cos(surge));
    float curl = grain(q*3.8);
    q += .066*vec2(curl,grain(4.1*q+7.));
    float froth = grain(q*15.);
    float fizz = grain(q*68.);
    float d = tide-shore+.19*curl+.056*froth-.072*dam;
    float seaLevel = smoothstep(-.03,.075,d)*(.023+.066*max(d,0.));
    float contact = h-seaLevel;
    // The offshore breaker advances one wavelength in three seconds.
    float phase = 4.7*shore-t+1.05*curl+.6*bed;
    float crest = exp(4.*(cos(phase)-1.));
    float chop = grain(q*vec2(22.,10.)+vec2(cos(t),sin(t))*.35);
    float relief = .069*crest+.029*curl+.015*chop+.004*fizz;
    float web = 1.-smoothstep(.012,.108,abs(froth+.24*fizz));

    float cap = .012*froth+.005*fizz+.006*web+.025*crest;
    return Relief(bed,silt,grit,chip,base,h,shore,dam,curl,froth,fizz,d,seaLevel,contact,crest,chop,web,
                  rockUV,vec3(h,relief,cap));
}
vec3 normalAt(float dx,float dy,float stepSize) {
    return normalize(vec3(-dx,-dy,stepSize));
}
vec3 photograph(vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float t = 6.2831853 * fract(iTime / 3.0);
    float px = 2./iResolution.y;
    vec2 u = uv + .036*vec2(cos(t),sin(t)) + .043*uv*sin(t);
    px *= 1.+.043*sin(t);

    float stepSize = .74*px;
    Relief r0 = sampleBeach(u,t);
    vec3 dx = sampleBeach(u+vec2(stepSize,0.),t).heights-r0.heights;
    vec3 dy = sampleBeach(u+vec2(0.,stepSize),t).heights-r0.heights;
    vec3 L = normalize(vec3(SUN,.43));
    vec3 H = normalize(L+vec3(0.,0.,1.));
    float shadow=1.;
    float ao=0.;
    for(int i=1;i<=13;i++){
        float r=.008*float(i)+.002*float(i*i);
        float rise = reef(r0.rockUV+SUN*r)-max(r0.h,r0.seaLevel);
        shadow=min(shadow,smoothstep(-.009-.13*r,.009+.13*r,.43*r-rise));
        ao=max(ao,clamp(rise/(r+.028),0.,1.)*exp(-7.*r));
    }
    vec3 key=vec3(1.38,.94,.58)*shadow;
    vec3 sky=vec3(.21,.34,.47)*(1.-.7*ao);
    vec3 N=normalAt(dx.x,dy.x,stepSize);
    float wet=1.-smoothstep(.01,.115,r0.contact+.04*r0.chip);
    vec3 stone=mix(vec3(.043,.051,.055),vec3(.21,.141,.084),smoothstep(-.32,.57,r0.chip+.5*r0.silt));
    stone *= (1.+.68*r0.grit)*(1.-.61*wet);
    stone *= sky*(.52+.48*N.z)+key*max(dot(N,L),0.);
    stone += key*(.12+.56*wet)*pow(max(0.,dot(N,H)),32.);
    stone += sky*wet*.18*sq(1.-N.z);
    // Falling water leaves a thin reflecting film on the porous beach.
    float film=1.-smoothstep(.58,.78,r0.shore+.067*r0.silt+.015*r0.grit);
    vec3 beach = vec3(.068,.048,.036)*max(.05,1.+1.1*r0.grit+.5*r0.silt+.42*r0.bed);
    beach *= (.99-.78*film)*(sky+.62*key);
    beach += film*sky*(.25+.1*r0.silt+.12*r0.bed);
    beach *= 1.-.66*exp(-abs(r0.contact)*55.);

    // Two old high-water lines collect sorted chips of basalt.
    float line = min(abs(r0.shore-.78+.04*r0.silt),abs(r0.shore-1.16-.08*r0.bed));
    beach *= 1.-.32*exp(-line*36.);
    float scatter = clamp(.027+.52*exp(-line*22.)+.53*exp(-abs(r0.base)*7.)+.26*r0.bed,0.,1.);
    for (int i=0;i<2;i++) {
        float scale = i==0 ? 16. : 39.;
        vec2 cell = u*scale+float(i)*61.;
        vec2 id = floor(cell);
        vec2 seed = hash22(id);
        vec2 v = fract(cell)-.5+.50*(seed-.5);
        float radius = .048+.135*seed.x;
        float cover = smoothstep(.0,.08,scatter-hash12(id+37.));
        float w = px*scale*.66;
        v.y *= 1.+.6*seed.y;
        float m = length(v)+.025*r0.chip;
        float edge = 1.-smoothstep(radius-w,radius+w,m);
        float shade = 1.-smoothstep(.4*radius,radius+w*1.5,length(v+.69*radius*SUN));
        beach *= 1.-.75*cover*shade;
        vec3 facet = normalize(vec3(v/radius,.71));
        vec3 pebble = (.017+.083*seed.y*seed.y)*(sky+key*max(dot(facet,L),0.));
        pebble += key*.29*pow(max(0.,dot(facet,H)),17.);
        beach = mix(beach,pebble,cover*edge);
    }
    vec3 waterN=normalAt(dx.y,dy.y,stepSize);
    float depth = smoothstep(.05,1.97,r0.d+.68*r0.bed+.2*r0.silt);
    vec3 water=mix(vec3(.005,.139,.131),vec3(.001,.012,.026),depth);
    water *= (.58+.55*shadow)*(1.+.53*r0.curl+.27*r0.chop);
    water += sky*(.032+.45*sq(1.-waterN.z));
    water += key*(.48+2.7*exp(-sq((u.y-.59+.32*u.x)*1.6)))*pow(max(dot(waterN,H),0.),80.);

    float rim = exp(-abs(r0.contact)*32.);
    // Capillary foam collects at the lip, the breaker and submerged ledges.
    float density = .85*exp(-max(r0.d,0.)*8.)+.57*r0.crest+.39*rim+.23*r0.dam+.48*r0.curl+.32*r0.chop;
    float suds = smoothstep(.36,.72,density+.40*r0.web+.42*r0.fizz-.30*abs(r0.froth));
    vec3 foamN=normalAt(dx.z,dy.z,stepSize);
    vec3 foam = (sky+key*(.45+.51*dot(foamN,L)))*(.88+.68*r0.fizz);
    water=mix(water,foam,suds);
    float lip = smoothstep(-px*1.6,px*1.6,r0.d);
    beach *= 1.-.58*exp(-abs(r0.d)*63.);
    vec3 col=mix(beach,water,lip);
    float aa=max(px,fwidth(r0.contact)*.55);
    col=mix(col,stone,smoothstep(-aa,aa,r0.contact));
    col *= 1.-.17*dot(uv*vec2(.61,.86),uv*vec2(.61,.86));
    return tonemapAgX(max(col,0.)*EXPOSURE);
}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec3 color=vec3(0.);
    for(int i=0;i<4;i++) {
        vec2 offset=vec2(float(i%2),float(i/2))-.5;
        color+=.25*photograph(fragCoord+mat2(.44,.22,-.22,.44)*offset);
    }
    fragColor=vec4(linearToSrgb(color),1.);
}
