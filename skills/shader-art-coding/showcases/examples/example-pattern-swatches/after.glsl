// Procedural material swatches: six texture-free patterns on one board.
// Shows: two-level domain warping (marble), exact Voronoi borders (cracked earth), hex tiles with bevels,
// Truchet weaves, smooth Voronoi (organic cells) and a box-filtered checker. Each tile uses explicit pixel-size
// filtering instead of fwidth, so it stays valid inside branches.
// @render time=2.0

#define DEBUG_MODE 0   // 0 final | 3 tile ids

// A sample tray under a swinging strip light. All dimensions below are
// fractions of a slot height, except inside the individual cell lattices.
vec3 key;
float swing;

float bell(float x) { return exp(-x*x); }
float strip(vec2 p) {
    float x = p.x + 0.44*p.y - swing;
    return bell(x*4.5) + 0.36*bell((x-0.25)*27.0);
}

vec3 marble(vec2 p, float px) {
    float reflection = strip(p);
    // Slow mineral ink advection, confined to the polished cut.

    p += 0.05*iTime + vec2(-0.04,0.19);
    vec2 q, r;
    vec2 stone = vec2(p.x + 0.6*p.y, p.y - 0.25*p.x);
    float f = warpedFbm(stone*1.55, 1.35, 5, q, r);
    // Folded dark inclusions with a much thinner seam of pyrite.
    float layer = q.x + 0.61*r.y + 0.24*f + 0.16*sin(3.0*stone.x);
    float w = 2.4*px;
    float ink = smoothstep(0.04,0.32,layer);
    vec3 col = mixOklab(srgbToLinear(vec3(0.99,0.95,0.86)),
                        srgbToLinear(vec3(0.09,0.145,0.18)),ink);
    col *= 0.89 + 0.38*f + 0.12*fbmLod(p*55.0,4,px*55.0);
    col *= 1.0-0.45*bell((layer+0.18)/(0.018+w));
    float seam = bell((layer-0.19)/(0.012+w))*0.022/(0.012+w);
    float ribbons = sin(79.0*layer+2.0*f);
    col *= 1.0+0.17*ribbons*exp(-55.0*px)*smoothstep(0.0,0.24,abs(layer));
    col += vec3(0.12,0.185,0.17)*bell((layer-0.39)*14.0);
    col *= 1.0-0.41*bell((layer+0.32)/(0.007+w));
    return mix(col,vec3(1.0,0.53,0.14)*(0.56+2.5*reflection),saturate(seam))
           + 0.074*reflection;
}

vec3 crackedEarth(vec2 p, float px) {
    vec2 u = p*4.4;
    float w = px*4.4;
    float dust = fbmLod(u*13.0,4,w*13.0);
    u += 0.13*vec2(fbmLod(u*2.3,5,w*2.3),fbmLod(u*2.3+12.7,5,w*2.3)) + 0.035*dust;
    vec3 v = voronoiBorder(u,0.9);
    float tint = hash12(floor(u+v.yz));
    float d = v.x - 0.022 - 0.016*dust;
    // A second border sample toward the lamp distinguishes the lit lip
    // from the wall in shadow. The crack bed stays deep in both cases.
    float toward = voronoiBorder(u+0.016*key.xy,0.9).x;
    float lip = clamp((v.x-toward)/0.016,-1.0,1.0);
    float pits = gradientNoise(u*39.0)*(1.0-smoothstep(0.6,1.9,w*39.0));
    float small = voronoiBorder(u*2.6,0.94).x;
    float hairline = fillAA(small-0.018,2.6*w)*smoothstep(-0.1,0.34,fbm(u*1.5,3));
    vec3 clay = mix(vec3(0.29,0.083,0.034),vec3(0.86,0.45,0.19),tint);
    clay *= max(0.12,0.88 + 0.68*dust + 0.34*pits + 0.33*fbm(u,4)-0.86*hairline);
    clay *= (0.38+0.62*smoothstep(0.0,0.115,d))*(1.0+0.86*lip*bell((d-0.022)*12.0));
    clay += vec3(0.46,0.29,0.13)*bell((d-0.019)/(0.012+0.4*w))*max(lip,0.0);
    return mix(vec3(0.018,0.006,0.004),clay,fillAA(-d,w*1.3));
}

vec3 hexTiles(vec2 p, float px) {
    vec4 h = hexGrid(p*5.05);
    float w = px*5.05;
    float edge = hexEdgeDistance(h.xy);
    float tint = hash12(h.zw+5.0);
    vec3 base = max(vec3(0.003),oklchToLinearSrgb(vec3(0.32+0.44*tint,0.094,3.24+0.95*tint)));
    vec2 a = abs(h.xy);
    vec2 side = sign(h.xy)*(a.x>dot(a,vec2(0.5,0.8660254)) ? vec2(1,0) : vec2(0.5,0.8660254));
    vec3 ripple = gradientNoiseD(p*19.0);
    float bevel = 1.0-smoothstep(0.01,0.105,edge);
    vec2 slope = 0.18*h.xy + side*0.84*bevel + ripple.yz*0.014;
    vec3 n = normalize(vec3(slope,1.0));
    float glaze = fbmLod(p*13.0,5,px*13.0);
    base *= 0.85+0.59*glaze+0.24*dot(n,key);
    base *= 1.0-0.56*bell((edge-0.086)*17.0);
    // Under-glaze crazing follows a warped, fine fracture network.
    vec2 crackUV=p*31.0+0.31*vec2(glaze,fbm(p*24.0+6.0,3));
    float craze=voronoiBorder(crackUV,0.96).x;
    float line=fillAA(craze-0.031,31.0*px);
    base*=1.0-0.38*line*smoothstep(-0.29,0.22,glaze+0.18*tint);
    base+=vec3(0.058,0.089,0.078)*bell((craze-0.061)*25.0)*smoothstep(0.0,0.34,glaze);
    base*=1.0-0.47*bell((edge-0.13)*20.0);
    float shine = strip(p+2.4*slope+0.09*(tint-0.5));
    base += vec3(0.78,0.96,1.0)*(0.23*shine + 1.4*pow(max(dot(n,normalize(key+vec3(0,0,1))),0.0),80.0));
    base += vec3(0.35,0.45,0.42)*bell((edge-0.044)*72.0)*max(0.0,dot(side,key.xy));
    return mix(vec3(0.014,0.021,0.025)*(1.0+glaze),base,fillAA(0.021-edge,w));
}

vec3 truchet(vec2 p, float px) {
    vec2 u = p*4.1+0.5;
    float w = px*4.1;
    float d = truchetArcs(u,0.15);
    float stripe = truchetArcs(u,0.036);
    // Goldwork thread couched on indigo twill. The distance gradient
    // gives a continuous cross section even when adjacent tiles flip.
    vec2 g = (vec2(truchetArcs(u+vec2(0.002,0),0.15),truchetArcs(u+vec2(0,0.002),0.15))-d)/0.002;
    float r = clamp((d+0.057)/0.057,-1.0,1.0);
    vec3 n = normalize(vec3(g*r,sqrt(max(0.001,1.0-r*r))));
    float shadow = truchetArcs(u+key.xy*0.061,0.155);
    float grain = fbmLod(u*23.0,3,w*23.0);
    vec3 cloth = srgbToLinear(vec3(0.09,0.17,0.24))*(0.94+grain);
    // Alternating warp and weft, with the yarn ends exposed at the cut.
    vec2 weave = p*vec2(93.0,89.0);
    float over = mod(floor(weave.x)+floor(weave.y),2.0);
    vec2 thread = sin(6.283185*weave);
    cloth *= 1.5+0.68*mix(thread.x,thread.y,over)*(1.0-smoothstep(0.31,0.75,px*93.0));
    // Unroll each quarter circle to get a fixed number of windings.
    vec2 f=fract(u)-0.5;
    if(hash12(floor(u))<0.5) f.x=-f.x;
    vec2 radius=abs(f-0.5*sign(f.x+f.y+0.000001));
    float arc=atan(radius.y,radius.x+0.00001);
    float phase=arc*56.0+2.5*r;
    float winding=sin(phase)*(1.0-smoothstep(0.024,0.052,w));
    vec3 halfDir = normalize(key+vec3(0,0,1));
    float spec = pow(max(0.0,dot(n,halfDir)),24.0);
    vec3 gold = vec3(0.96,0.51,0.12)*(0.13+0.67*max(dot(n,key),0.0)+0.22*grain+0.28*strip(p));
    gold += vec3(1.0,0.8,0.48)*(2.6*spec+0.53*bell((r+0.79)*8.0));
    vec3 enamel = vec3(0.33,0.039,0.012)*(1.0+grain+strip(p));
    gold*=0.83+0.42*winding+0.23*grain;
    gold+=vec3(1.0,0.84,0.48)*max(0.0,winding)*spec;
    enamel*=0.82+0.37*winding;
    vec3 braid=mix(cloth*(0.17+0.83*smoothstep(-0.03,0.095,shadow)),mix(gold,enamel,fillAA(stripe,w)),fillAA(d,w));
    float selvedge=max(abs(p.x)-0.439,abs(p.y)-0.37);
    braid=mix(braid,cloth*1.18,fillAA(-selvedge,w*0.27));
    float stitch=fillAA(abs(selvedge-0.014)-0.004,px);
    return braid+vec3(0.76,0.41,0.12)*stitch*smoothstep(-0.84,-0.12,sin(268.0*(p.x+p.y)));
}

vec3 organicCells(vec2 p, float px) {
    vec2 u = p*5.2;
    u += 0.09*vec2(sin(u.y*2.1+iTime),cos(u.x*1.6-iTime*0.8));
    // Difference between two soft minima isolates competing cell sites.
    // Use that competition to lift each aril clear of the dark interstices.
    float w=px*5.2;
    float s=smoothVoronoi(u,22.0);
    float seam=max(0.0,s-smoothVoronoi(u,7.0));
    vec2 dx=vec2(w,0.0);
    float sx=smoothVoronoi(u+dx,22.0);
    float sy=smoothVoronoi(u+dx.yx,22.0);
    vec2 grad=(vec2(sx,sy)-s)/w;
    vec2 bend=(vec2(sx-smoothVoronoi(u+dx,7.0),sy-smoothVoronoi(u+dx.yx,7.0))-seam)/w;
    vec3 n=normalize(vec3(grad*s*1.42+3.4*bend,1.0));
    vec3 col=mixOklab(srgbToLinear(vec3(0.97,0.18,0.19)),srgbToLinear(vec3(0.32,0.012,0.11)),smoothstep(0.01,0.64,s));
    float seed=length(grad*s+vec2(0.056,0.064));
    float pulp=fbmLod(15.0*u-2.0*n.xy,3,w*15.0);
    col*=0.61+0.55*dot(n,key)+0.43*pulp;
    col+=vec3(0.85,0.17,0.052)*bell(seed*5.2)*(0.7+pulp);
    col+=vec3(1.0,0.105,0.025)*pow(max(0.0,-dot(n.xy,key.xy)),3.0)*2.1;
    col*=0.15+0.85*(1.0-smoothstep(0.03,0.087,seam));
    vec3 h=normalize(key+vec3(0,0,1));
    float spec=pow(max(dot(h,n),0.0),155.0);
    col+=vec3(1.0,0.84,0.74)*(1.8*spec+0.13*strip(p+1.46*n.xy));
    col+=vec3(0.78,0.17,0.074)*bell((seam-0.072)*138.0)*max(0.0,dot(n,key));
    return col;
}

vec3 checker(vec2 p, float px) {
    float horizon = 0.417;
    float z = 1.0/max(horizon-p.y,0.012);
    vec2 floorUV = vec2(p.x*z*2.65,2.15*z+0.18*iTime);
    // Project the pixel along each axis separately before box filtering.
    vec2 w = px*z*vec2(2.65*(1.0+abs(p.x)*z),2.15*z);
    float c = filteredChecker(floorUV,w);
    float joint = filteredGrid(floorUV+0.009,w,55.0);
    vec3 stone = mix(vec3(0.018,0.028,0.04),vec3(0.84,0.76,0.6),c);
    stone *= (1.0-0.67*joint)*(0.91+0.24*fbmLod(floorUV*3.0,4,3.0*max(w.x,w.y)));
    // End grain alternates orientation with each marquetry square.
    float figure=fbmLod(floorUV*vec2(3,29),3,29.0*w.y);
    float darkFigure=fbmLod(floorUV*vec2(31,4),3,31.0*w.x);
    stone*=mix(vec3(1.0,0.65,0.39)*(1.6+1.4*darkFigure),vec3(1.0,0.91,0.72)*(0.96+0.54*figure),c);
    float window = strip(p);
    float grazing = smoothstep(-0.24,0.42,p.y);
    return mix(stone,vec3(0.18,0.16,0.14),smoothstep(4.0,18.0,z))
         + vec3(0.92,0.78,0.61)*(0.04+0.32*grazing)*window;
}

// Cut edges in tabletop coordinates. The same contour makes the top,
// lower rim and displaced penumbra. Units are one slot height.
float cutBox(vec2 p,vec2 b,float r) {
    vec2 a=abs(p)-b+r;
    return length(max(a,0.0))+min(0.0,max(a.x,a.y))-r;
}
float outline(vec2 p,float k,float px) {
    if (k<0.5) {
        vec2 q=p*vec2(0.88,1.0);
        return length(q)-0.451+0.089*fbmLod(q*3.9+7.6,5,px*3.9);
    }
    if (k<1.5) {
        float fracture=fbmLod(p*6.0,5,px*6.0);
        return max(cutBox(p,vec2(0.47,0.429),0.095),abs(p.x+0.84*p.y)-0.72)+0.073*fracture;
    }
    if (k<2.5) {
        vec4 h=hexGrid(p*5.055);
        vec2 a=abs(h.zw);
        // Two complete rings, retaining the natural stepped perimeter.
        if(max(a.y,(a.x+a.y)*0.5)>2.1) return 0.09;
        return (0.012-hexEdgeDistance(h.xy))/5.05;
    }
    if(k<3.5) {
        vec2 t=p*vec2(96.0,94.0);
        float ends=hash12(floor(abs(p.x)>abs(p.y)+0.07?t.yy:t.xx));
        return cutBox(p,vec2(0.489,0.421),0.025)+0.025*(ends-0.5)+0.013*sin(p.x*11.0+p.y*15.0);
    }
    if(k<4.5) return length(p)-0.467;
    return cutBox(p,vec2(0.49,0.436),0.024);
}

// Slate work surface, with two families of dragged tool marks.
vec3 slate(vec2 p,float px) {
    vec2 u=vec2(p.x+0.56*p.y,p.y-0.56*p.x);
    float lamina=fbmLod(u*vec2(3.0,29.0),5,px*29.0);
    float grit=fbmLod(p*136.0,3,px*136.0);
    float score=0.0;
    for(int i=0;i<2;i++){
        vec2 a=u*vec2(2.0,24.0);
        vec2 cell=floor(a);
        float seed=hash12(cell);
        float mark=abs(fract(a.y)-0.2-0.57*seed-0.14*(fract(a.x)-0.5));
        score+=bell(mark/(px*17.0))*sin(3.14159*fract(a.x))*smoothstep(0.56,1.0,seed);
        u=mat2(0.69,0.724,-0.724,0.69)*u;
    }
    return vec3(0.037,0.057,0.064)*(1.0+0.18*lamina+0.48*grit+0.62*score);
}

vec3 specimen(vec2 p,vec2 world,vec2 drop,float k,float px) {
    float height=0.064;
    if(k>2.5 && k<3.5) height=0.015;
    if(k>1.5 && k<2.5) height=0.041;
    float d=outline(p,k,px);
    vec2 down=drop*height;
    float foot=outline(p+down,k,px);
    float wallD=min(foot,outline(p+0.5*down,k,px));
    float castDist=outline(p+down+height*1.18*key.xy,k,px);
    float blur=height*0.53;
    float occ=(0.24+0.76*smoothstep(-blur,blur,castDist))*(0.24+0.76*smoothstep(0.0,0.035,foot));
    vec3 table=slate(world,px)*occ;
    if (min(wallD,d)>px) return table;
    vec2 g=vec2(outline(p+vec2(px,0),k,px),outline(p+vec2(0,px),k,px))-d;
    g/=max(length(g),0.00001);
    float facing=dot(g,key.xy);
    float chip=fbmLod(p*83.0,3,83.0*px);
    float scuff=gradientNoise(vec2(p.x*95.0,p.y*9.0));
    float width=0.013;
    vec3 col,wall;
    if(k<0.5){
        col=marble(p,px);
        wall=mix(vec3(0.14,0.086,0.042),col,0.4)*(0.9+0.62*scuff);
    }else if(k<1.5){
        col=crackedEarth(p,px);
        wall=col*(0.76+0.86*chip);
        width=0.012+0.008*chip;
    }else if(k<2.5){
        col=hexTiles(p,px);
        wall=vec3(0.037,0.17,0.151)*(1.0+0.7*scuff);
        width=0.003;
    }else if(k<3.5){
        col=truchet(p,px);
        wall=vec3(0.012,0.038,0.059);
        width=0.004;
    }else if(k<4.5){
        col=organicCells(p+vec2(0,0.03*iTime),px);
        float turn=gradientNoise(vec2(d*240.0,p.x*8.0));
        float glint=bell((facing-0.35)*9.0)+0.61*bell((facing+0.72)*18.0);
        vec3 brass=vec3(1.0,0.47,0.15)*(0.13+0.32*facing*facing+1.75*glint)*(1.0+0.42*turn);
        brass*=1.0-0.85*bell((d+0.023)*285.0);
        wall=brass*(0.56+0.41*glint);
        col*=0.21+0.79*smoothstep(0.024,0.051+0.03*max(facing,0.0),-d);
        col=mix(col,brass,fillAA(-d-0.028,px));
        width=0.009;
    }else{
        col=checker(p,px);
        float grain=fbmLod(vec2(p.x*6.0,p.y*133.0),3,133.0*px);
        wall=vec3(0.23,0.085,0.029)*(1.0+0.83*grain);
        float border=fillAA(-d-0.044,px);
        col=mix(col,wall,border);
        col=mix(col,vec3(0.85,0.51,0.17)*(0.72+strip(p)),fillAA(abs(d+0.034)-0.003,px));
    }
    float bevel=1.0-smoothstep(0.0,width,-d);
    col*=1.0+bevel*(1.1*facing-0.16);
    if(k<0.5 || k>3.5) col+=vec3(1.0,0.9,0.73)*bell((d+width*0.58)/(0.002+0.32*px))*max(0.0,facing);
    wall*=max(0.08,0.32+0.31*facing)*mix(0.23,1.0,smoothstep(0.0,height*0.85,-foot));
    return mix(mix(table,wall,fillAA(wallD,px)),col,fillAA(d,px));
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 grid = vec2(3.0,2.0);
    vec2 slot = fragCoord/iResolution.xy*grid;
    vec2 id = floor(slot);
    float k = id.x+3.0*(1.0-id.y);
#if DEBUG_MODE == 3
    vec3 col = debugIdColor(k);
#else
    vec2 size = iResolution.xy/grid;
    float px = 1.0/size.y;
    vec2 world = (slot-0.5*grid)*size*px;
    vec2 p = (fract(slot)-0.5)*size*px;
    p.y = (p.y-0.023)*1.16;
    float angle=0.103*sin(1.7+3.85*k);
    mat2 rot=mat2(cos(angle),sin(angle),-sin(angle),cos(angle));
    swing = 0.37*sin(iTime*0.91-1.5);
    key = normalize(vec3(rot*vec2(-0.87+swing,0.88),0.64));
    float scale=min(0.975,size.x/size.y*0.833);
    // Four fixed subpixel rays stabilize cut edges, filament highlights
    // and small enamel facets. Analytical filtering remains per sample.
    vec3 col=vec3(0.0);
    for(int j=0;j<4;j++){
        vec2 offset=(vec2(j%2,j/2)-0.5)*px*0.5;
        col+=0.25*specimen(rot*(p+offset*vec2(1,1.16))/scale,world+offset,rot*vec2(-0.1,1.0),k,0.65*px/scale);
    }
    float light=world.x+world.y*0.68-swing;
    float falloff=max(0.32,1.0-0.135*dot(world,world));
    col*=falloff*(vec3(0.41,0.53,0.64)+vec3(0.97,0.84,0.66)*(1.0-smoothstep(0.42,1.99,abs(light))));
    vec3 high = max(col-0.65,0.0);
    col = clamp(col,0.0,0.65)+0.35*high/(0.35+high);
#endif
    fragColor = vec4(linearToSrgb(col)+ditherTPDF(fragCoord,iFrame),1.0);
}
