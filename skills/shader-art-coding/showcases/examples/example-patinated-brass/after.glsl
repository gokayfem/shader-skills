// A stamped brass panel. The repeat supplies fine breakup and relief; a separate
// object-local mask allows patina to collect inside engraved paths.
// @render time=1.2
// @variant DEBUG_MODE=2
// @variant DEBUG_MODE=5
#define DEBUG_MODE 0
const float SHUFFLE = 1.0; // 0 periodic brushing, 1 stochastic triangle blend

// Periodic brushed grain. Integer frequencies make both axes wrap.
float rolledGrain(vec2 uv) {
    vec2 phase = TAU * uv;
    return 0.5 + 0.22 * sin(phase.y + 2.6 * sin(phase.x))
               + 0.18 * sin(3.0 * phase.y + 1.8 * cos(phase.x))
               + 0.10 * cos(phase.x + 5.0 * phase.y);
}

float sheetGrain(vec2 p) {
    mat3 tiles = triangleTileWeights(p);
    float grain = 0.0;
    float total = 0.0;
    for (int i = 0; i < 3; i++) {
        vec3 vertex = tiles[i];
        vec3 seed = hash32(vertex.xy);
        float weight = vertex.z * vertex.z;
        vec2 uv = rot2(TAU * seed.x) * p + seed.yz;
        grain += weight * rolledGrain(uv);
        total += weight;
    }
    return mix(rolledGrain(p), grain / total, SHUFFLE);
}

// Winged solar scarab, chased from one sheet. x = die height, y =
// distance to the nearest cut, z = direction of the finishing tool.
float rounded(float d,float bevel) {
    float u=clamp(d/bevel,0.0,1.0);
    return (sqrt(u*(2.0-u)+0.04)-0.2)*1.22;
}
float oval(vec2 p,vec2 size){
    return (1.0-length(p/size))*min(size.x,size.y);
}
float bar(vec2 p,vec2 a,vec2 b){
    vec2 v=b-a;
    return length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.0,1.0));
}
vec3 die(vec2 p){
    vec2 q=vec2(abs(p.x),p.y);
    float x=q.x,y=q.y;
    float h=0.0,d=1.0,tool=0.0;
    // The stamped double ring and diamond now form a narrow frieze.
    float border=abs(y);
    if(border>0.815){
        vec2 cell=vec2(fract(x*2.55+0.5)-0.5,(border-1.101)*2.55);
        float ring=min(abs(length(cell)-0.33),abs(length(cell)-0.385));
        float diamond=abs(abs(cell.x)+abs(cell.y)-0.42)*0.7071;
        d=min(min(ring,diamond)/2.55,min(abs(border-0.902),abs(border-1.302)));
        float rail=0.032-abs(border-0.864);
        h=0.048*rounded(rail,0.033)-0.012*(1.0-smoothstep(0.0,0.009,d));
        h+=0.017*rounded(0.036-length(cell)*0.392,0.036);
        h+=0.009*rounded(0.009-abs(length(cell)-0.357)*0.392,0.009);
        d=min(d,abs(rail));
    }
    // Bend the sheet coordinates first. This keeps shafts continuous
    // between the coverts and the longer, swept primary feathers.
    float u=(x-0.17)*0.70;
    float crest=0.15+0.24*u+0.345*u*u;
    float drop=crest-y;
    float s=x-0.44*drop+0.13*drop*drop;
    float span=0.67+0.17*u-0.54*u*u;
    float outline=min(min(x-0.155,1.60-x),min(drop,span-drop));
    if(outline>-0.09 && border<0.818){
        float shelf=0.103+0.035*u;
        float row=shelf+0.186-0.038*u;
        float pitch=drop<row?0.102:0.139;
        float col=fract((s+0.018)/pitch)-0.5;
        float shaft=abs(col)*pitch;
        float side=0.5*pitch-shaft;
        float end=span-drop-0.064*col*col*4.0;

        float edge=min(outline,end);
        float seam=abs(drop-shelf);
        if(drop>shelf) seam=min(seam,min(abs(drop-row+0.014*col*col),side));
        float lip=min(edge,seam);
        float rise=0.055+0.029*(1.0-u)+0.016*(1.0-drop);
        rise+=0.025*(1.0-smoothstep(shelf-0.016,shelf,drop));
        float wing=rise*rounded(edge,0.035)-0.034*(1.0-rounded(seam,0.021))*rounded(edge,0.02);
        wing+=0.023*rounded(lip-0.004,0.056);
        if(drop>row) wing-=0.006*(1.0-smoothstep(0.0,0.010,shaft))*rounded(edge,0.03);
        h=max(h,wing);
        d=min(d,max(-edge,abs(lip)));
        tool=drop>shelf?1.99:atan(0.17+0.48*u);
    }
    if(x<0.49 && border<0.818){
        // Split convex wing cases, thorax, head and forelegs.
        vec2 a=q-vec2(0,-0.15);
        float shell=oval(a,vec2(0.284,0.449));
        float split=abs(y-0.004-1.23*x*x);
        float groove=min(split,y<0.01?x:1.0);
        float body=0.228*rounded(shell,0.276)-0.044*(1.0-rounded(groove,0.021));
        body+=0.022*rounded(shell,0.022);
        // Curved chased striae stop short of the edge of each wing case.
        float channels=abs(fract((x+0.38*a.y*a.y+0.009)*18.0)-0.5)/18.0;
        float score=min(channels,abs(shell-0.032));
        body-=0.006*(1.0-smoothstep(0.0,0.009,score))*smoothstep(0.016,0.041,shell)
                    *smoothstep(0.026,0.06,groove)*(1.0-smoothstep(-0.048,0.005,y-1.23*x*x));
        body-=0.009*(1.0-smoothstep(0.0,0.009,abs(split-0.043)));
        float skull=oval(q-vec2(0,0.222),vec2(0.176,0.135));
        float head=0.189*rounded(skull,0.137);
        float arm=min(bar(q,vec2(0.132,0.178),vec2(0.34,0.388)),
                      bar(q,vec2(0.34,0.388),vec2(0.212,0.571)));
        float leg=min(bar(q,vec2(0.143,-0.409),vec2(0.384,-0.581)),
                      bar(q,vec2(0.384,-0.581),vec2(0.294,-0.721)));
        float claw=0.041-min(arm,leg);
        if(body>h) {
            tool=1.57+0.67*y;
            d=y<0.0 && shell>0.028 ? score+0.012 : 1.0;
        }
        h=max(max(h,body),max(head,0.087*rounded(claw,0.043)+0.034*rounded(0.048-min(length(q-vec2(0.384,-0.581)),length(q-vec2(0.34,0.388))),0.048)));
        d=min(d,min(body>0.101?1.0:abs(claw),min(body>head?1.0:abs(skull),max(-shell,min(abs(shell),groove)))));
        float r=length(q-vec2(0,0.588));
        float sun=0.188-r;
        if(r<0.225){
            h=max(h,max(0.123*rounded(sun,0.162)+0.014*rounded(0.009-abs(r-0.146),0.012),0.072*rounded(0.016-abs(r-0.207),0.017)));
            d=min(d,min(abs(sun),abs(r-0.224)));
            tool=atan(y-0.588,x+1e-6)+1.57;
        }
    }
    return vec3(h,d,tool*sign(p.x));
}

// Intersect the actual relief along the view ray. Refine the first
// bracket, retaining the frontmost overhang in oblique views.
vec2 hitPoint(vec2 base,vec2 slope){
    float z=0.266;
    for(int i=0;i<50;i++){
        if(die(base+slope*z).x>=z) break;
        z-=0.0058;
    }
    float dz=0.0058;
    for(int i=0;i<7;i++){
        dz*=0.5;
        if(die(base+slope*(z+dz)).x>=z+dz) z+=dz;
    }
    return base+slope*z;
}
float visibility(vec2 p,float z,vec3 l){
    float vis=1.0,t=0.009;
    for(int i=0;i<22;i++){
        float gap=z+t*l.z-die(p+l.xy*t).x;
        vis=min(vis,smoothstep(-0.19,0.19,(gap+0.002)/t));
        t=t*1.131+0.005;
        if(z+l.z*t>0.265||vis<=0.0) break;
    }
    return vis;
}
float softbox(vec3 r,vec3 center,vec3 axis,float width,float height,float blur){
    vec3 c=normalize(center);
    vec3 t=normalize(cross(c,axis));
    vec2 q=abs(vec2(dot(r,t),dot(r,cross(c,t))));
    vec2 edge=smoothstep(vec2(width,height)-blur,vec2(width,height)+blur,q);
    return (1.0-edge.x)*(1.0-edge.y)*smoothstep(0.15,0.6,dot(r,c));
}

vec3 samplePlate(vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float time=iTime*0.45;
    float px=2.0/iResolution.y;
    float tilt=0.695;
    float roll=-0.142;
    vec2 lens=rot2(roll)*uv*1.061;
    vec2 base=lens*vec2(1.0,1.0/cos(tilt))/(1.0-lens.y*tan(tilt)*0.16);
    // Keep the eye fixed so the narrow scores stay registered as light moves.
    vec2 slope=vec2(0,-tan(tilt))-base*0.16/cos(tilt);
    vec2 p=hitPoint(base,slope);
    vec3 shape=die(p);
    float h=shape.x;
    vec2 e=vec2(px*0.64,0.0);
    vec2 grad=vec2(die(p+e).x-die(p-e).x,die(p+e.yx).x-die(p-e.yx).x)/(2.0*e.x);
    vec3 n=normalize(vec3(-grad,1));
    // A swaying key and an offset cool strip sweep the die in succession.
    float swing=sin(time-0.68);
    float shadowDir=1.85-0.94*swing;
    vec3 key=normalize(vec3(cos(shadowDir),sin(shadowDir),0.64+0.17*cos(time-0.68)));
    float light=visibility(p,h,key);
    // A dark sulfide band precedes the blue-green bloom. Capillary
    // retention in the chased lines seeds irregular runoff below them.
    float grain=sheetGrain(p*4.3);
    float valley=exp(-shape.y*48.0);
    float runoff=exp(-die(p+vec2(0,0.049)).y*30.0);
    float recess=max(valley,1.0-smoothstep(-0.012,0.002,h));
    float cloud=fbm(p*3.67,6);
    float fleck=fbm(p*31.0,4);
    float grit=valueNoise(p*215.0)-0.5;
    float deposit=smoothstep(-0.18,0.42,cloud+0.49*fleck+0.42*(grain-0.5)+0.19*grit);
    float polish=smoothstep(0.0,0.103,h);
    // High spots lose oxide to handling. The burnisher cannot reach
    // the bottom of a narrow incision, even high on the shell.
    float trapped=polish*exp(-shape.y*114.0);
    float damp=0.38*deposit+0.25*recess+0.134*runoff+0.378-0.60*polish+0.44*trapped;
    float patina=smoothstep(0.58,0.84,damp+0.086*grit);
    patina*=mix(0.39,1.0,smoothstep(0.1,0.65,n.z));
    float stain=smoothstep(0.12,0.50,damp);
    // Abrasions follow the die, with circular burnishing on the sun.
    vec2 b=rot2(-shape.z)*p;
    if(length(p-vec2(0,0.588))<0.225) b=vec2(p.x,length(p-vec2(0,0.588)));
    b=mix(p,b,smoothstep(0.0,0.016,h));
    // Faint individual burin tracks run diagonally out from the quill.
    float u=(abs(p.x)-0.17)*0.70;
    float drop=0.15+0.24*u+0.345*u*u-p.y;
    float shaft=abs(fract((abs(p.x)-0.44*drop+0.13*drop*drop+0.018)/0.139)-0.5);
    float barb=smoothstep(0.30,0.34,drop)*smoothstep(0.29,0.36,abs(p.x))
              *smoothstep(0.04,0.074,h)*(1.0-smoothstep(0.003,0.007,px));
    float strokes=barb*sin(345.0*(drop+shaft*0.108));
    float file=valueNoise(b*vec2(9,196))-0.5;
    float cut=valueNoise(b*vec2(23,328))-0.5;
    float scuff=smoothstep(0.75,0.94,valueNoise(rot2(0.23)*b*vec2(5,156)));
    cut+=scuff*(1.0-stain);
    vec2 tooth=rot2(shape.z)*vec2(0.026*grit,0.11*file+0.070*cut+0.028*strokes);
    n=normalize(n+vec3(tooth+vec2(grit,fleck)*(0.03+0.25*patina)+0.021*vec2(cloud,grain-0.5),0));
    vec3 v=normalize(vec3(slope,1));
    vec3 r=reflect(-v,n);
    float rough=0.105+0.27*stain+0.047*grain+0.066*fleck;
    vec3 panel=vec3(-0.29+1.18*swing,0.68,0.88);
    float window=softbox(r,panel,vec3(0.2,1,0),0.145,0.535,rough);
    float strip=softbox(r,vec3(0.87,0.28+0.29*cos(time),0.51),vec3(-0.3,1,0),0.086,0.77,rough);
    float bounce=softbox(r,vec3(0,-0.95,0.45),vec3(1,0,0),0.17,0.68,rough);
    float ndl=max(0.0,dot(key,n))*light;
    vec3 env=vec3(0.03,0.049,0.076)+vec3(0.057*n.z+0.29*ndl)+
        vec3(3.72,3.51,3.37)*window*(0.06+0.94*light)+vec3(1.65,2.38,3.49)*strip+
        vec3(1.25,0.74,0.45)*bounce+vec3(5.8,4.5,2.8)*pow(max(0.0,dot(key,r)),36.0)*light;
    vec3 brass=mix(vec3(0.94,0.505,0.155),vec3(0.045,0.023,0.013),stain);
    brass*=0.85+0.29*grain+0.26*file+0.20*cut+0.28*cloud+0.052*strokes;
    vec3 verdigris=mix(vec3(0.008,0.049,0.041),vec3(0.075,0.37,0.306),
        smoothstep(-0.21,0.56,fleck+0.54*grit+0.42*cloud+0.1*runoff));
    vec3 color=mix(brass*env,verdigris*(0.37+0.66*ndl+0.045*window),patina);
    // A shallow pool of indirect light around the raised work.
    float cavity=0.0;
    for(int k=0;k<6;k++){
        vec2 dir=rot2(float(k)*TAU/6.0)*vec2(0.074,0);
        cavity+=clamp((die(p+dir).x-h)*9.0,0.0,1.0);
    }
    color*=exp(-0.205*cavity)*(1.0-0.42*recess);
    color*=mix(0.72,1.0,smoothstep(0.0,0.08,h));
    color*=1.13/(1.0+0.24*dot(uv,uv));
#if DEBUG_MODE == 2
    return n*0.5+0.5;
#elif DEBUG_MODE == 5
    return vec3(deposit,recess,patina);
#else
    return tonemapAgX(color);
#endif
}

void mainImage(out vec4 fragColor,in vec2 fragCoord) {
    vec3 col=vec3(0.0);
    for(int i=0;i<4;i++){
        vec2 offset=vec2(float(i%2),float(i/2))-0.5;
        col+=0.25*samplePlate(fragCoord+0.5*offset);
    }
#if DEBUG_MODE == 0
    col=linearToSrgb(col);
#endif
    fragColor=vec4(col,1.0);
}
