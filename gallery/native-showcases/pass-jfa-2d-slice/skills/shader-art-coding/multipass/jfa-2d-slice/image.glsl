// Image pass: Visualizes the 2D JFA slice distance field and characterizes its pixel/world error vs the exact 2D slice.
// Bind Buffer A to iChannel0 with NEAREST filtering and RGBA32F storage.

#define DEBUG_MODE 0   // 0 split JFA vs exact | 1 JFA contours | 2 nearest-seed vectors | 3 sign & seed check | 4 error heatmap | 5 >1px artifact mask

// Section comparator. A moving strip light follows a closed path above
// the work surface. The lower inset measures absolute error in texels.
float bell(float x){return exp(-x*x);}
float lineAt(float x,float w,float aa){return 1.-smoothstep(w-aa,w+aa,abs(x));}
vec2 directionOf(vec2 v){return v/max(length(v),1e-6);}
vec3 plate(vec2 p,float d,float err,vec2 fc){
    float t=2.094395102*iTime;
    float aa=1.60/iResolution.y;
    float grain=hash12(floor(p*580.));
    float cloud=valueNoise(p*4.)+.45*valueNoise(p*17.);
    vec2 key=directionOf(vec2(-.67+.45*sin(t),.77+.32*cos(t)));
    vec2 q=p-TORUS_CENTER_2D;
    float r=length(q);
    bool ring=p.x<0.;
    vec2 pc=p-CAPSULE_CENTER_2D;
    vec2 radial=vec2(pc.x,min(0.,pc.y+CAPSULE_HALF_H));
    vec2 axis=ring?directionOf(q):directionOf(radial);
    float rad=sqrt(max(.0004,CAPSULE_MID_R*CAPSULE_MID_R-SLICE_Z*SLICE_Z));
    float a=dot(axis,key);
    float b=dot(axis,vec2(-key.y,key.x));
    float brushed=valueNoise(vec2((ring?r:d)*290.,p.y*7.));
    float streak=valueNoise(vec2(p.x*3.,p.y*310.+p.x*90.));
    float light=bell((dot(p,key)-.74+.24*sin(t))*.95);
    float micro=.72+.27*grain+.25*streak+.16*cloud;
    vec3 c=vec3(.021,.037,.049)*micro*(.42+light);
    // Cut grooves and a travelling equal-distance wave on the base.
    float band=fract(d*10.+.5)-.5;
    float crest=bell((fract(d*2.-t/6.2831853+.5)-.5)*10.);
    c*=1.-.8*lineAt(band,.019,aa*10.);
    c+=vec3(.16,.21,.23)*lineAt(band-.038,.011,aa*10.)*(.18+light*.64);
    c+=vec3(.98,.43,.105)*(.025+.35*lineAt(band,.015,aa*10.))*crest;
    c+=vec3(.85,.33,.05)*exp(-abs(d)*24.)*.34;
    // Area shadow of raised edges and ambient occlusion at contact.
    float occ=0.;
    for(int i=1;i<=9;i++){
        float h=float(i)/9.;
        float s=exactSlice2D(p+.092*h*key,SLICE_Z);
        occ=max(occ,1.-smoothstep(-.025*h,.025*h,s));
    }
    c*=(1.-.83*occ)*(.26+.74*smoothstep(0.,.065,d));
    float side=exactSlice2D(p+vec2(0.,.027),SLICE_Z);
    vec3 alloy=ring?vec3(.64,.78,.9):vec3(1.,.46,.112);
    vec3 wall=alloy*(.021+.23*bell((a+.56)*9.)+.11*bell(b*7.))*(.7+.4*grain);
    c=mix(c,wall,1.-smoothstep(-aa,aa,min(side,exactSlice2D(p+vec2(0.,.013),SLICE_Z))));
    // Lathe marks, rolled bevels, softbox reflection and contrasting inlay.
    float x=-d;
    float bevel=1.-smoothstep(.0,ring?.018:.011,x);
    float nd=a*sign(r-.4);

    if(!ring){
        vec2 cap=pc-vec2(sign(pc.x)*rad,CAPSULE_CUT_Y);
        nd=pc.y>CAPSULE_CUT_Y?dot(directionOf(cap),key):a*sign(length(radial)-rad);
    }
    if(!ring && CUTAWAY>.01){
        vec2 e=vec2(.001,0.);
        vec2 g=vec2(exactSlice2D(p+e.xy,SLICE_Z)-exactSlice2D(p-e.xy,SLICE_Z),
                    exactSlice2D(p+e.yx,SLICE_Z)-exactSlice2D(p-e.yx,SLICE_Z));
        nd=dot(key,directionOf(g));
    }
    float scratch=.56+.53*brushed+.28*grain+.10*cloud;
    float lobe=.044+1.65*bell(b*3.7)+.55*bell((a-.51)*5.)+.48*bell((a+.72)*9.);
    if(!ring){
        float strip=bell((pc.y-.06-.15*sin(t)+.12*pc.x)*9.);
        lobe+=.22+.87*strip+.16*cos(pc.y*18.+t);
    }
    float spec=lobe*scratch*(.78+.35*light);
    float edge=.032+2.5*bell((nd-.72)*3.)+1.45*bell((nd+.91)*8.);
    vec3 metal=alloy*mix(spec,edge*scratch,bevel);
    metal+=alloy*lineAt(x-.004,.0017,aa)*(.38+2.*max(nd,0.));
    if(ring){
        float u=abs(r-.40);
        float width=sqrt(max(.0004,.145*.145-SLICE_Z*SLICE_Z))*.49;
        float z=u-width;
        float angle=atan(q.y,q.x+1.e-7);
        float ticks=abs(fract(angle*48./3.14159265+.5)-.5);
        float tall=abs(fract(angle*6./3.14159265+.5)-.5);
        float tick=lineAt(ticks,.054,aa*37.)*smoothstep(width-.027,width-.023,r-.40);
        tick*=1.-smoothstep(width-.017,width-.013,r-.40);
        float lens=bell((a+.34+.12*sin(t))*4.5);
        vec3 glass=vec3(.003,.044,.087)*(.47+cloud)+vec3(.027,.30,.48)*lens;
        glass+=vec3(.16,.68,.96)*bell((z+.009)*115.)*(.16+.65*max(a,0.));
        glass+=vec3(.87,.62,.27)*tick*(.62+.52*lineAt(tall,.036,.012));
        glass+=vec3(.21,.72,1.)*lineAt(u,.0013,aa)*(.26+2.*bell(b*6.));
        metal=mix(metal,glass,1.-smoothstep(-aa,aa,z));
        metal=mix(metal,vec3(.018,.013,.007),lineAt(z-.004,.004,aa));
        metal+=vec3(1.,.49,.12)*lineAt(z-.010,.0025,aa)*(.36+lobe);
        metal*=1.-.72*lineAt(x-.024,.0018,aa);
    }
    c=mix(c,metal,smoothstep(-aa,aa,x));
    c*=1.-.22*dot(p-vec2(0.,.5),p-vec2(0.,.5));
    c=mix(c,vec3(.32,.25,.16),.68*lineAt(p.x,.001,aa));
    float y=fc.y/iResolution.y;
    if(y<.14){
        float level=clamp(log2(1.+err*1024.)/10.,0.,1.);
        c=vec3(.006,.012,.021)+vec3(.09,.34,.58)*level;
        c+=vec3(1.,.25,.028)*smoothstep(.35,.92,level);
        c*=.37+.63*smoothstep(0.,.03,.14-y);
        float tick=abs(fract(p.x*20.+.5)-.5);
        float major=abs(fract(p.x*4.+.5)-.5);
        c+=vec3(.53,.42,.28)*lineAt(tick,.027,aa*20.)*step(.126-.013*lineAt(major,.03,.01),y);
    }
    c+=vec3(.46,.32,.18)*lineAt(y-.14,.00095,aa*.65);
    if(abs(p.x)>1.35)c=vec3(.009,.014,.019);
    return linearToSrgb(tonemapACES(max(c,vec3(0.))));
}

// Interpolate signed distances, never seed positions across a medial axis.
float atCell(ivec2 cell,ivec2 size,float pitch){
    cell=clamp(cell,ivec2(0),size-1);
    return jfaDistance2D(vec2(cell)+.5,texelFetch(iChannel0,cell,0),pitch);
}
float smoothField(vec2 xy,ivec2 size,float pitch){
    ivec2 i=ivec2(floor(xy-.5));
    vec2 w=fract(xy-.5);
    return mix(mix(atCell(i,size,pitch),atCell(i+ivec2(1,0),size,pitch),w.x),
               mix(atCell(i+ivec2(0,1),size,pitch),atCell(i+ivec2(1),size,pitch),w.x),w.y);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 jfaSize = textureSize(iChannel0, 0);
    vec2 fSize = vec2(jfaSize);
    float pxWorld = SLICE_SPAN / max(fSize.x, 1.0);

    // Map display canvas cleanly into the square slice domain (centered horizontally with a 16:9 viewport).
    vec2 aspectUV = (fragCoord - 0.5 * iResolution.xy) / iResolution.y + 0.5;
#if DEBUG_MODE == 0
    vec2 p=(fragCoord-.5*iResolution.xy)*1.60/iResolution.y+vec2(0.,.46);
    aspectUV=(p-SLICE_ORIGIN)/SLICE_SPAN;
#endif
    vec2 jfaCoord = clamp(aspectUV * fSize, vec2(0.5), fSize - 0.5);
    ivec2 cell = clamp(ivec2(floor(jfaCoord)), ivec2(0), jfaSize - 1);
    vec2 cellCenter = vec2(cell) + 0.5;

    vec4 jfaSample = texelFetch(iChannel0, cell, 0);
    float dJfa = jfaDistance2D(cellCenter, jfaSample, pxWorld);
    float dExact = exactSlice2D(slicePixelToWorld(cellCenter, fSize), SLICE_Z);
    float absErr = abs(dJfa - dExact);
    float pxErr = absErr / max(pxWorld, 1e-6);

    vec3 col;
#if DEBUG_MODE == 1
    col = debugDistance(dJfa);
#elif DEBUG_MODE == 2
    vec2 toSeed = jfaSample.xy - cellCenter;
    float lenS = length(toSeed);
    vec2 dir = (lenS > 1e-4) ? (toSeed / lenS) : vec2(0.0);
    col = vec3(0.5 + 0.5 * dir, clamp(lenS / (0.35 * fSize.x), 0.0, 1.0));
    if (jfaSample.z <= 0.5) col = vec3(1.0, 0.0, 0.4);
#elif DEBUG_MODE == 3
    // Compare stored JFA sign (.w) rather than dJfa < 0.0 so -0.0 on interior seed pixels keeps its negative sign.
    bool signBad = (jfaSample.w < 0.0) != (dExact < 0.0);
    bool missing = jfaSample.z <= 0.5;
    col = (dExact < 0.0) ? vec3(0.20, 0.48, 0.72) : vec3(0.14, 0.19, 0.23);
    if (signBad || missing) col = vec3(1.0, 0.12, 0.40);
    col = mix(col, vec3(1.0), 1.0 - smoothstep(0.0, 0.6 * pxWorld, abs(dExact)));
#elif DEBUG_MODE == 4
    col = debugHeat(clamp(pxErr / 2.5, 0.0, 1.0));
    col = mix(col, vec3(0.2, 1.0, 0.55), 0.65 * (1.0 - smoothstep(0.0, 0.7 * pxWorld, abs(dExact))));
#elif DEBUG_MODE == 5
    float subRidge = smoothstep(0.50, 0.90, pxErr);
    float over1px = smoothstep(0.95, 1.25, pxErr);
    col = mix(vec3(0.08, 0.11, 0.15), vec3(0.32, 0.18, 0.45), 0.85 * subRidge);
    col = mix(col, vec3(1.0, 0.22, 0.18), over1px);
    col = mix(col, vec3(0.15, 0.95, 0.55), 1.0 - smoothstep(0.0, 0.7 * pxWorld, abs(dExact)));
#else
    float dShow=p.x<0.?smoothField(jfaCoord,jfaSize,pxWorld):exactSlice2D(p,SLICE_Z);
    col=plate(p,dShow,pxErr,fragCoord);
#endif

    // Subtle letterbox frame outside [0, 1] square slice domain
    if (aspectUV.x < 0.0 || aspectUV.x > 1.0 || aspectUV.y < 0.0 || aspectUV.y > 1.0) {
        col = vec3(0.08, 0.10, 0.12);
    }
    fragColor = vec4(col, 1.0);
}
