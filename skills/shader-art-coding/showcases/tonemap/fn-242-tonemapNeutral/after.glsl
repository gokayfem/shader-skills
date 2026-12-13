// Chroma — raking light over a box of cedar pencils
// @render time=0.54
#define AA 3
// @variant DEBUG_MODE=2
// @variant DEBUG_MODE=5
#define DEBUG_MODE 0 // 0 final | 2 normals | 5 HDR shoulder
const float EXPOSURE = 1.08;
const float PITCH = 2.20;
const float ROUNDING = .135;
const vec3 paint[7] = vec3[7](
 vec3(.46,.012,.122),vec3(.77,.026,.019),vec3(.99,.25,.018),
 vec3(.95,.59,.023),vec3(.024,.38,.165),vec3(.009,.27,.57),vec3(.13,.044,.39));
const float lengths[7] = float[7](2.04,2.62,1.94,3.12,2.35,1.24,2.19);
const float rolls[7] = float[7](.27,.08,-.26,.19,-.09,.32,-.13);
float bell(float x){return exp(-x*x);}
float pointY(int k){return lengths[k]+.48*float(k-3)*PITCH;}
float slope(int k){return .254+.026*sin(float(k)*3.7);}
float noiseAt(vec2 p){return valueNoise(p)-.5;}

// Intersect a view ray with the top faces and tangent arcs of the milled stock.
// Include back-facing vertices to keep the projected silhouette continuous.
float stock(float x,float turn,out vec2 normal){
    float h = -5.;
    normal = vec2(0.,1.);
    for(int j=-2;j<=2;j++){
        float a = turn+float(j)*1.04719755;
        vec2 n = vec2(sin(a),cos(a));
        float halfFace = (.905-ROUNDING)*.57735027;
        if(n.y>.001){
            float z = (.905-x*n.x)/n.y;
            if(abs(x*n.y-z*n.x)<=halfFace && z>h){h=z;normal=n;}
        }
        vec2 center = (.905-ROUNDING)*n+halfFace*vec2(n.y,-n.x);
        float dx = x-center.x;
        if(abs(dx)<ROUNDING){
            float dz = sqrt(max(0.,ROUNDING*ROUNDING-dx*dx));
            if(center.y+dz>h){h=center.y+dz;normal=vec2(dx,dz)/ROUNDING;}
        }
    }
    return h;
}

vec3 paper(vec2 p,float key){
    float shadow = 1.;
    vec3 dust = vec3(0.);
    float coverage = 0.;
    for(int j=0;j<7;j++){
        vec2 q = vec2(p.x-float(j-3)*PITCH,pointY(j)-p.y);
        float w = clamp(.042+slope(j)*(q.y-.58),0.,1.);
        float pen = .17+.18*(1.-w);
        float castShadow = smoothstep(-pen,pen,w-abs(q.x-1.04))*smoothstep(-.03,.71,q.y);
        float contact = bell(q.x/(.44+w))*smoothstep(-.2,1.9,q.y);
        shadow *= (1.-.88*castShadow)*(1.-.76*contact);
        vec2 u = q+vec2(.19,.03);
        if(dot(u,u)<1.9){
            vec2 cell = floor(p*13.);
            vec2 f = fract(p*13.)-.8*hash22(cell)-.1;
            float s = hash12(cell+54.);
            float grit = smoothstep(.71,1.,s-.54*dot(u,u*vec2(.84,1.55))+.53*noiseAt(p*4.));
            float spot = (1.-smoothstep(.01,.30,length(f*vec2(.74,1.3))))*grit;
            coverage += spot;
            dust += spot*paint[j]*(.22+.66*hash12(cell-3.));
        }
    }
    float tooth = .36*noiseAt(p*41.)+.21*noiseAt(p*19.)+.16*noiseAt(p*4.);
    float grazing = bell(.49*(p.y+.38*p.x-3.));
    vec3 board = vec3(.048,.059,.066)*(1.+tooth)*(.49+.74*grazing);
    return (board*(1.-coverage)+dust)*(.11+.89*shadow)*key;
}

vec3 scene(vec2 uv,float phase) {
    vec2 p = mat2(.90152,.43273,-.43273,.90152)*uv*4.97;
    int k = clamp(int(floor(p.x/PITCH+3.5)),0,6);
    float x = p.x-float(k-3)*PITCH;
    float y = pointY(k)-p.y;
    float seed = float(k)*23.7;
    vec2 t = vec2(x+seed,y+seed);
    float m = slope(k);
    float r = .042+m*y;
    vec2 face;
    float h = stock(x,rolls[k],face);
    float lamp = 5.75*sin(phase-1.02);
    float key = .55+.52*bell((p.x-lamp)*.19)+.24*bell((uv.x+.7)*.9);
    if(abs(x)>r || y<0. || h< -1.){
#if DEBUG_MODE == 5
        return vec3(0.);
#elif DEBUG_MODE == 2
        return vec3(.5,.5,1.);
#else
        return paper(p,key);
#endif
    }
    float z = sqrt(max(0.,r*r-x*x));
    float theta = atan(x,max(.0001,z));
    float grain = noiseAt(t*vec2(39.,3.));
    float fibre = noiseAt(t*vec2(17.,.72));
    float pore = noiseAt(t*48.);
    float cut = z-h+.018*grain+.009*pore;
    float lead = r-.353-.009*sin(4.*theta+seed)-.009*pore;
    bool wood = cut<0. && lead>0.;
    vec3 n;
    vec3 pigment = paint[k];
    vec3 albedo = pigment;
    float rough = .066;
    float gloss = 1.;
    float foil = 0.;
    if(cut<0.){
        // A rotating blade leaves shallow helical ridges across the axial grain.
        float v = y+.029*theta+.006*fibre;
        float knife = noiseAt(vec2(v*31.,theta*1.7+seed));
        float score = sin(89.*v+4.*knife+seed);
        float facet = floor(theta*6.+.5)/6.;
        float a = mix(theta,facet,.31)+.046*knife+.055*pore;
        n = normalize(vec3(sin(a),m+.029*score+.115*knife,cos(a)));
        if(wood){
            float ring = noiseAt(vec2(z*9.+x*4.+seed+.36*fibre,x*1.7));
            float splinter = noiseAt(vec2(t.x*61.+.48*fibre,t.y*5.));
            float grainTone = .53+.24*fibre+.36*grain+.51*ring+.28*splinter+.25*pore;
            albedo = mix(vec3(.32,.108,.042),vec3(1.,.76,.48),clamp(grainTone,0.,1.));
            albedo *= (1.+.12*knife+.013*score)*(1.-.37*bell(cut*43.));
            n.x += .15*splinter+.14*grain;
            gloss = .11;
            rough = .29;
        }else{
            albedo *= (.74+.35*pore+.21*knife+.025*score);
            rough = .16;
            gloss = .57;
            n = normalize(n+vec3(0.,.72*bell(y*27.),0.));
        }
    }else{
        // Varnish follows the grain. A recessed foil lozenge and twin rules
        // share the local coordinates of the upper flat.
        float u = x*cos(rolls[k])-h*sin(rolls[k]);
        float v = y-4.78;
        float d = abs(u)+.64*abs(v)-.196;
        float outline = abs(d)-.023;
        float rail = max(abs(abs(u)-.32)-.012,.01-v);
        float star = sqrt(abs(u))+.78*sqrt(abs(v))-.34;
        float stamp = min(min(outline,rail),star*.5)+.014*pore;
        foil = 1.-smoothstep(-.009,.009,stamp);
        n = vec3(face.x,0.,face.y);
        n.x += .036*fibre+.041*grain+.018*pore+.082*bell(cut*29.);
        n.y += .017*pore;
        n.x -= .19*bell(stamp*58.)*sign(u)*sign(d);
        albedo *= (1.+.065*fibre+.081*grain+.057*pore)*(1.-.6*bell(stamp*35.));
        albedo = mix(albedo,vec3(.57,.29,.073)*(.83+.43*pore),foil);
        gloss += foil*3.;
        rough += .09*foil+.024*grain;
    }
    n = normalize(n);
    vec3 L = normalize(vec3(-1.,.68,.75));
    float diffuse = max(0.,dot(n,L));
    float ao = 1.-.68*smoothstep(.67,1.04,abs(x))*smoothstep(1.8,3.9,y);
    vec3 fill = vec3(.145,.17,.22)*(.56+.44*n.z);
    vec3 body = albedo*(fill+vec3(1.38,1.23,1.04)*diffuse*key)*ao;
    // A pivoting stripbox and a cool stationary edge card.
    float dx = lamp-p.x+.30*p.y+.32*cos(phase);
    float dy = -1.1+1.7*cos(phase)-p.y;
    float delta = n.x-.124*dx;
    float strip = (.33*bell(delta/(rough+.16))+2.45*bell(delta/rough));
    strip *= bell((n.y-.08*dy)/(.119+rough))*bell(dx*.23);
    float rim = .63*bell((n.x-.67)/(rough+.032))*bell((p.y-1.)*.28);
    float sky = .18*bell((n.x+.49)/(rough+.15));
    vec3 refl = strip*vec3(1.,.89,.73)+rim*vec3(.59,.75,1.)+sky;
    refl *= mix(vec3(1.),vec3(1.,.61,.16),foil)*gloss*ao;
    vec3 hdr = body+refl;
#if DEBUG_MODE == 2
    return n*.5+.5;
#elif DEBUG_MODE == 5
    vec3 c = hdr*EXPOSURE;
    float lo = min(c.r,min(c.g,c.b));
    float offset = lo<.08 ? lo-6.25*lo*lo : .04;
    return vec3(step(.76,max(c.r,max(c.g,c.b))-offset));
#else
    return hdr;
#endif
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c = vec3(0.);
    float phase = 6.2831853*fract(iTime/3.);
    for(int j=0;j<AA;j++)for(int i=0;i<AA;i++){
        vec2 uv = (2.*(fragCoord+(vec2(i,j)+.5)/float(AA)-.5)-iResolution.xy)/iResolution.y;
#if DEBUG_MODE == 0
        c += tonemapNeutral(EXPOSURE*scene(uv,phase));
#else
        c += scene(uv,phase);
#endif
    }
    fragColor = vec4(linearToSrgb(c/float(AA*AA))+ditherTPDF(fragCoord,0),1.);
}
