// BROCADE • Siamese fighting fish, five inks on midnight stock.
// Single-pass study of the 2D SDF poster template. All animation derives
// from one periodic phase. Palette controls below are linear reflectances.
// @render time=3.0
#define DEBUG_MODE 0   // 0 final | 1 distance field | 5 layer masks
const vec3 ink = vec3(0.006,0.007,0.014);
const vec3 milk = vec3(0.98,0.887,0.679);
const vec3 red = vec3(0.91,0.034,0.009);
const vec3 gold = vec3(0.83,0.46,0.105);
const vec3 blue = vec3(0.008,0.076,0.65);
float oval(vec2 p,float a,float b,float r) {
    return sdEllipse(rot2(-r)*p,vec2(a,b));
}
void put(inout vec3 c,vec3 paint,float d,float px) {
    c=mix(c,paint,fillAA(d,px));
}
// Distances are measured in screen-height units. The fan has its own
// curved polar grid. Radius delays the wave from root to split tip.
float fan(inout vec3 col,vec2 v,vec2 span,float opening,float phase,
          float count,float seed,float px) {
    vec2 q=v/span;
    float r=length(q);
    float a=dot(q,q)<1e-12 ? 0.0 : atan(q.y,q.x);
    float bend=0.127*sin(phase-3.5*r+seed)+0.063*sin(a*4.0+phase-5.0*r);
    a += r*(bend+0.059*sin(a*2.0-4.0*r+seed));
    float u=a/opening;
    float rays=(u*0.5+0.5)*count;
    float id=floor(rays);
    float roll=fract(rays);
    vec3 variation=hash32(vec2(id,seed));
    float radius=1.0-0.19*u*u+0.143*sin(4.0*a+seed+0.34*sin(phase))
                 +0.042*sin(12.0*a-0.5*cos(phase)+seed);
    float flute=sin(roll*3.14159265);
    float tip=radius+0.052*flute+0.064*variation.y*flute;
    float unit=min(span.x,span.y);
    tip-=0.26*smoothstep(0.76,1.0,abs(u));
    float d=max(r-tip,(abs(u)-1.0)*r*opening)*unit;
#if DEBUG_MODE == 1
    // Polar distance is local. Fold the angular error into a chord
    // near the back of the fan and fade fine cuts outside their support.
    float angleError=max(abs(a)-opening,0.0);
    float chord=r*sin(min(angleError,1.5707963));
    float bound=max(r-1.05,chord)*unit;
    float fade=max(smoothstep(1.31,1.8,r),smoothstep(0.04,0.68,angleError));
    return mix(d,bound,fade);
#endif
    if(d>0.008+px*2.0) return d;
    float rayWidth=unit*r*(2.0*opening/count);
    float rib=abs(roll-0.5)*rayWidth;
    float split=abs(abs(roll-0.5)-0.24*smoothstep(0.42,1.0,r))*rayWidth;
    float fold=0.5+0.5*sin(8.5*a-5.0*r+seed+0.7*sin(phase-3.0*r));
    float stain=r+0.12*sin(5.0*a+seed)+0.04*flute+0.09*variation.x;
    vec3 dye=mixOklab(blue,red,smoothstep(0.27,0.79,stain));
    dye*=0.19+0.81*fold;
    dye*=0.59+0.41*flute;
    dye=mix(dye,milk,smoothstep(0.988,1.21,stain)*0.96);
    dye=mix(dye,ink,0.81*fillAA(rib-0.0029,px));
    dye=mix(dye,gold,fillAA(split-0.0016,px)*smoothstep(0.26,0.69,r));
    dye*=0.83+0.17*filteredStripes(rays*4.0,px*4.0/max(px,rayWidth));
    // Broken metallic edging where two branch rays meet the trailing silk.
    float flake=gradientNoise(vec2(rays*3.7,r*47.0+seed));
    dye=mix(dye,gold,smoothstep(0.31,0.53,flake)*smoothstep(0.65,0.93,r)*0.55);
    dye=mix(ink,dye,smoothstep(0.015,0.28,r));
    put(col,ink,d-0.005,px);
    put(col,dye,d,px*1.7);
    return d;
}

// Rows follow the changing girth of the body. Choose the visible
// shingle from two staggered ranks, using the same cell for its pigment.
vec3 scales(vec2 p,float height,float px) {
    vec2 grid=vec2(p.x*16.0,p.y*18.0/(0.62+height));
    grid.x+=-4.6*p.y*p.y+0.34*sin(p.x*4.0)+0.19*sin(7.0*p.y+p.x*3.0);
    grid.x=-grid.x;
    vec2 id=floor(grid+vec2(0.46,0));
    float d=1.0;
    vec2 local=vec2(0);
    vec2 tile=vec2(0);
    for(int j=0;j<2;j++){
        float x=id.x-float(j);
        float y=floor(grid.y-0.5*mod(x,2.0)+0.5)+0.5*mod(x,2.0);
        vec2 s=grid-vec2(x,y);
        float edge=length(s*vec2(0.76,1.0))-0.705;
        if(edge<0.0||j==0){d=edge;local=s;tile=vec2(x,y);}
    }
    vec3 h=hash32(tile);
    float storm=fbm(p*vec2(2.4,4.4),4);
    float tone=p.y+0.23+0.14*storm;
    vec3 pigment=mix(ink,blue,smoothstep(0.02,0.36,tone));
    pigment=mix(pigment,milk,smoothstep(0.09,0.24,storm+p.y*0.61));
    pigment=mix(pigment,red,smoothstep(0.22,0.36,p.x-0.43*p.y+storm*1.24));
    pigment*=0.56+0.36*h.x+0.18*local.y;

    pigment=mix(ink,pigment,fillAA(d+0.031,px*13.0));
    vec3 glint=mix(vec3(0.018,0.28,0.63),gold,smoothstep(0.3,0.88,h.z));
    pigment+=glint*fillAA(abs(d+0.112)-0.046,px*14.0)*smoothstep(-0.19,0.28,local.y);
    return pigment*(0.32+0.68*smoothstep(-0.58,-0.29,p.x));
}

vec3 printFish(vec2 p,float px,float t) {
    vec3 col=mixOklab(ink,vec3(0.012,0.021,0.039),smoothstep(-1.35,1.68,p.x));
    // Small pieces of lifted foil follow two loose eddies.
    for(int i=0;i<34;i++){
        float id=float(i);
        vec3 h=hash32(vec2(id,41));
        vec2 center=i<16 ? vec2(1.08,-0.50) : vec2(-0.89,0.714);
        float a=t+6.283185*h.z;
        center+=vec2(0.88*(h.x-0.5),0.22*(h.y-0.5)+0.35*(h.x-0.5));
        center+=vec2(0.058*cos(a),0.032*sin(a));
        vec2 shard=rot2(1.3+0.3*sin(a)+h.x)*(p-center);
        float size=0.009+0.041*h.z*h.z*h.z;
        float flake=sdVesica(shard,1.34*size,1.24*size);
        put(col,gold*(0.78+0.49*sin(a)),flake,px);
    }
    vec2 q=rot2(-0.177-0.028*sin(t))*(p-vec2(0.054+0.022*cos(t),0.083+0.022*sin(t)));
    q*=1.061;
    px*=1.061;
    float lag=smoothstep(-0.61,0.93,-q.x);
    q.y-=lag*0.081*sin(t-3.5*lag);

    // Dorsal, anal and caudal membranes, back to front.
    float fins=fan(col,rot2(-0.46)*(vec2(-q.x,q.y)-vec2(-0.27,0.14)),
                   vec2(1.08,0.56),1.15,t,22.0,8.0,px);
    fins=min(fins,fan(col,rot2(0.51)*(vec2(-q.x,q.y)-vec2(-0.48,-0.11)),
                   vec2(1.085,0.515),1.15,t,24.0,4.0,px));
    fins=min(fins,fan(col,vec2(-q.x-0.405,q.y),vec2(1.046,0.789),1.66,t,33.0,1.0,px));

    // Paired pelvic streamers trail below the pectoral hinge.
    for(int i=0;i<2;i++){
        float h=float(i);
        vec2 v=q-vec2(0.642+0.112*h,-0.218);
        float w=smoothstep(0.0,0.87,length(v));
        vec2 tip=vec2(-0.832+0.17*h,-0.507-0.052*h+0.078*sin(t*2.0-h));
        float streamer=sdQuadraticBezier(v,vec2(0),vec2(-0.125,-0.55),tip);
        float width=0.037*(1.0-w)+0.002;
        fins=min(fins,streamer-width);
        put(col,ink,streamer-width-0.006,px);
        put(col,mix(red,milk,smoothstep(0.68,0.97,w)),streamer-width,px);
        put(col,gold,streamer-0.002,px);
    }
    float u=clamp((q.x+0.59)/1.82,0.0,1.0);
    float height=0.101+0.246*smoothstep(0.01,0.69,u);
    height*=1.0-0.83*smoothstep(0.74,1.049,u);
    float body=abs(q.y)-height;
    if(q.x < -0.43) body=sdEllipse(vec2(q.x+0.43,q.y),vec2(0.204,0.111));
    body=max(body,(q.x-1.194)*0.85+abs(q.y)*0.41-0.019);
    float jaw=oval(q-vec2(1.144,0.0),0.11,0.094,0.36);
    body=min(body,jaw);
    vec3 flank=ink;
    if(body<px) flank=scales(q,height,px);
    vec3 base=col;
    put(col,ink,body-0.009,px);
    put(col,flank,body,px);
    col=mix(base,col,smoothstep(-0.635,-0.342,q.x+0.024*sin(q.y*108.0)));

    // The gill cover hinges just behind the cheek. Thin nested arcs print
    // along its free edge. The jaw opens on the same respiratory beat.
    float breath=0.5+0.5*sin(t*2.0);
    vec2 g=q-vec2(0.819,0);
    vec2 oper=rot2(-0.046*breath)*(g-vec2(0,0.2))+vec2(0.021*breath,0.2);
    float plate=max(body,oval(oper,0.307,0.393,0.19));
    float stain=fbm(g*vec2(9,14),4);
    float light=smoothstep(-0.29,0.19,g.y+0.15*stain);
    vec3 enamel=mix(vec3(0.052,0.007,0.021),red,light);
    enamel=mix(enamel,milk,smoothstep(0.17,0.26,stain+0.37*g.y-0.42*g.x));
    put(col,ink,plate-0.006,px);
    put(col,enamel,plate,px);
    for(int k=0;k<6;k++){
        float j=float(k);
        float arc=oval(oper-vec2(j*0.025,0.05),0.313-j*0.014,0.38-j*0.016,0.33);
        float line=max(abs(arc)-0.0028,max(g.x+0.018,plate));
        put(col,j==1.0?gold:ink,line,px);
    }
    float cheek=oval(g-vec2(0.179,0.079),0.298,0.322,0.55);
    put(col,ink,max(body,cheek),px);
    put(col,enamel*0.91,max(body,cheek+0.011),px);
    float lip=sdQuadraticBezier(g,vec2(0.234,-0.062),vec2(0.29,-0.08-0.021*breath),vec2(0.448,0.048));
    put(col,ink,max(body,lip-0.009),px);
    put(col,gold,max(body,lip-0.002),px);
    put(col,ink,oval(g-vec2(0.319,0.074),0.018,0.007,0.51),px);

    vec2 eye=g-vec2(0.158,0.054);
    float theta=dot(eye,eye)<1e-12 ? 0.0 : atan(eye.y,eye.x);
    put(col,ink,sdCircle(eye,0.104),px);
    put(col,milk,sdCircle(eye,0.092),px);
    vec3 iris=gold*(0.54+0.34*sin(theta)+0.16*filteredStripes(5.7*theta,px*71.0));
    put(col,iris,sdCircle(eye,0.084),px);
    put(col,ink,sdCircle(eye-vec2(0.008+0.004*sin(t),0),0.057),px);
    put(col,milk,sdCircle(eye-vec2(0.033,0.034),0.014),px);
    put(col,milk,sdCircle(eye+vec2(0.017,0.046),0.005),px);

    float nearFin=fan(col,rot2(0.64+0.16*sin(t*2.0))*(vec2(-q.x,q.y)-vec2(-0.679,-0.083)),
                 vec2(0.55,0.213),0.88,t,12.0,6.0,px);
#if DEBUG_MODE == 1
    return debugDistance(min(fins,nearFin));
#elif DEBUG_MODE == 5
    return vec3(fillAA(body,px),fillAA(fins,px),fillAA(nearFin,px));
#else
    return tonemapNeutral(col);
#endif
}

void mainImage(out vec4 fragColor,in vec2 fragCoord) {
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float px=2.0/iResolution.y;
    float t=6.28318530718*fract(iTime/3.0);
#if DEBUG_MODE == 0
    // Fixed rotated grid keeps the moving scale seams and fine rays stable.
    vec3 col=vec3(0.0);
    vec2 offset=vec2(0.375,0.125);
    for(int i=0;i<4;i++){
        col+=0.25*printFish(uv+px*offset,px*0.63,t);
        offset=vec2(-offset.y,offset.x);
    }
    // Fixed paper tooth and dither preserve an exact three-second cycle.
    col=filmGrain(col,0.028,hash12(fragCoord)*2.0-1.0);
    fragColor=vec4(linearToSrgb(col)+ditherTPDF(fragCoord,0),1);
#else
    fragColor=vec4(printFish(uv,px,t),1);
#endif
}
