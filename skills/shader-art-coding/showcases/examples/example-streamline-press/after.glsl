// Two-ink relief print of potential flow around a circular cylinder. No simulated wake.
// @render time=2.0
// @variant DEBUG_MODE=2
// @variant QUALITY=1
#define DEBUG_MODE 0 // 2 velocity direction and speed
#define QUALITY 2    // 1 eight taps per side, 2 sixteen
const float RADIUS=0.37;
const vec2 CENTER=vec2(-0.37,0.06);

vec2 flow(vec2 p) {
    float r2=max(dot(p,p),RADIUS*RADIUS);
    float scale=RADIUS*RADIUS/(r2*r2);
    return vec2(1.0,0.0)-scale*vec2(p.x*p.x-p.y*p.y,2.0*p.x*p.y);
}
vec2 direction(vec2 p) {
    vec2 v=flow(p);
    return v/max(length(v),0.0001);
}
float paperNoise(vec2 p,float frequency) {
    return valueNoiseD(rot2(0.61)*p*frequency).x;
}
float streaks(vec2 p,float px) {
#if QUALITY == 1
    const int TAPS=8;
#else
    const int TAPS=16;
#endif
    float h=0.105/float(TAPS), freq=min(132.0,0.60/px);
    float total=paperNoise(p,freq), weights=1.0;
    for(int signIndex=0;signIndex<2;signIndex++){
        vec2 s=p;
        float stepSize=signIndex==0?h:-h;
        for(int j=1;j<=TAPS;j++){
            vec2 mid=s+0.5*stepSize*direction(s);
            s+=stepSize*direction(mid);
            if(dot(s,s)<RADIUS*RADIUS) break;
            float w=0.5+0.5*cos(PI*float(j)/float(TAPS+1));
            total+=w*paperNoise(s,freq);
            weights+=w;
        }
    }
    return total/weights;
}

// Pigment reflectances on warm mulberry paper, in linear light.
const vec3 PAPER=vec3(0.93,0.791,0.548);
const vec3 BLUE=vec3(0.005,0.028,0.054);
const vec3 RED=vec3(0.79,0.043,0.009);
float noiseAt(vec2 p){return valueNoiseD(p).x-0.5;}
float cut(float d,float w){return 1.0-smoothstep(-0.65*w,0.65*w,d);}
float ridge(float x){
    return 0.12*noiseAt(vec2(8.0*x,1.2))+0.052*noiseAt(vec2(23.0*x,3.6))
         +0.023*noiseAt(vec2(68.0*x,7.8));
}

// A second block: sunset, snow ravines cut radially from the summit,
// distant foothills and the dark near shore.
vec3 landscape(vec2 q,float w,float tooth){
    float x=q.x+0.12,y=q.y;
    vec3 col=mix(PAPER,RED,smoothstep(-0.67,0.73,y)*0.48+0.52);
    float cloud=noiseAt(q*vec2(3.0,29.0))+0.46*noiseAt(q*vec2(7.0,93.0));
    col=mix(col,PAPER,0.75*smoothstep(0.36,0.51,cloud-0.38*abs(y-0.1)));
    float slope=abs(x)*0.94-0.28*x*x+0.056*x;
    float peak=0.34-max(0.0,slope-0.082)+0.36*ridge(x);
    float u=x/max(0.095,0.52-y);
    float flute=ridge(u)*2.5+0.1*noiseAt(vec2(18.0*u,5.0*y));
    float snow=cut(0.225-0.42*slope-y+flute+0.035*tooth,w*1.8);
    float shade=smoothstep(-0.12,0.1,x+0.09+flute);
    vec3 rock=mix(BLUE,mix(BLUE,RED,0.32),shade*0.6);
    rock=mix(rock,PAPER,0.36*smoothstep(0.13,0.42,-y+0.11*cloud));
    rock=mix(rock,PAPER,snow*(0.39+0.61*shade));
    col=mix(col,rock,cut(y-peak,w));
    for(int i=0;i<3;i++){
        float k=float(i);
        float bank=-0.36-0.155*k+0.17*sin(3.3*x+3.0*k)+ridge(x+3.4*k);
        float trees=(x+0.026*ridge(x*2.0))*(34.0-6.0*k);
        float tree=1.0-2.0*abs(fract(trees)-0.5);
        float branch=noiseAt(vec2(12.0*trees,78.0*y));
        float h=hash12(vec2(floor(trees),k));
        bank+=max(0.0,tree+0.37*branch)*(0.02+0.17*h*h)*k*0.5;
        float mist=0.36*smoothstep(0.0,0.23,bank-y+0.08*cloud);
        col=mix(col,mix(BLUE,PAPER,(0.12+mist)*(1.0-0.5*k)),cut(y-bank,w));
    }
    return col;
}

// Approximate travel time. In potential coordinates dt/dphi = 1/speed^2.
// The inverse cylinder map contributes x/2, phi/4 and a remaining integral
// with two sharp peaks. Soften the peaks by streamline offset near stagnation.
float travel(vec2 p,float phi,float psi){
    float a=2.0*RADIUS;
    float b=max(abs(psi),0.018);
    float delay=asinh((phi-a)/b)+asinh((phi+a)/b);
    return 0.5*p.x+0.5*phi+0.125*a*(delay-2.0*atan(phi/a));
}

vec3 impression(vec2 p,float px,float tooth){
    float r2=max(dot(p,p),RADIUS*RADIUS);
    float psi=p.y*(1.0-RADIUS*RADIUS/r2);
    float phi=p.x*(1.0+RADIUS*RADIUS/r2);
    float speed=length(flow(p));
    float width=px*max(speed,0.05);
    float lines=streaks(p,px);
    float grain=clamp(0.5+4.6*(lines-0.5),0.0,1.0);

    // Ink load changes slowly along a cut. Thin, nested gouges expose paper.
    float t=travel(p,phi,psi)-0.24*iTime;
    float s=psi+0.0014*tooth;
    float band=noiseAt(vec2(1.45*phi,14.0*s));
    float wash=noiseAt(vec2(0.76*phi,5.0*s));
    float load=1.28-1.68*abs(s)+0.38*band+0.34*wash+0.32*(grain-0.5);
    float stripe=filteredStripes(29.0*s,29.0*width);
    float chisel=abs(fract(14.5*s+0.5)-0.5);
    float lip=cut(chisel-0.072-0.085*band,14.5*width);
    float trail=noiseAt(vec2(3.4*t,49.0*psi));
    float density=smoothstep(0.04,0.84,load+0.16*stripe+0.23*trail);
    density*=1.0-lip*(0.54+0.55*band);
    vec3 col=mix(PAPER,BLUE*(1.0+1.3*grain+0.65*band),density);
    float foam=smoothstep(0.28,0.44,trail+0.17*(grain-0.5));
    col=mix(col,PAPER,foam*(0.36+0.63*stripe));

    // Reserve a paper keyline around the vermilion tracer.
    float d=abs(s-0.151);
    col=mix(col,PAPER,cut(d-0.064,width));
    float glint=smoothstep(0.18,0.43,noiseAt(vec2(3.0*t,96.0*psi)));
    vec3 ribbon=mix(RED,PAPER,0.095*grain+0.84*glint);
    col=mix(col,ribbon,cut(d-0.046-0.007*band,width));
    return col;
}

// Invert w = z + R^2/z on the exterior branch. On the lower streamlines
// the square root has negative imaginary part, including at phi = 0.
vec2 lowerPoint(float phi,float psi){
    float a=phi*phi-psi*psi-4.0*RADIUS*RADIUS;
    float b=2.0*phi*psi;
    float m=length(vec2(a,b));
    return 0.5*(vec2(phi,psi)+vec2(-sign(b),-1.0)*sqrt(max(vec2(m+a,m-a)*0.5,vec2(0.0))));
}

// A few moving stencils make the tangent at a point easy to see.
vec3 carp(vec3 base,vec2 p,float px,float psi,float start,float size,float beat){
    // Wrap beyond the frame even for a wide canvas or edited center.
    float span=max(2.1,0.76*iResolution.x/iResolution.y+0.45+RADIUS);
    float target=mod(start+0.24*iTime+span+CENTER.x,2.0*span)-span-CENTER.x;
    // Invert the travel coordinate with a damped speed-squared update.
    float phi=target;
    for(int j=0;j<5;j++){
        vec2 point=lowerPoint(phi,psi);
        vec2 v=flow(point);
        phi-=(travel(point,phi,psi)-target)*clamp(dot(v,v),0.45,1.55);
    }
    vec2 center=lowerPoint(phi,psi);
    vec2 tangent=direction(center);
    vec2 q=(p-center)*mat2(tangent,vec2(-tangent.y,tangent.x))/size;
    if(max(abs(q.x),abs(q.y))>1.55)return base;
    // Resolve into the print near the margins before the stencil is clipped.
    vec2 camera=rot2(0.20)*center+CENTER;
    vec2 clearance=vec2(0.76*iResolution.x/iResolution.y,1.02)-abs(camera);
    float reveal=smoothstep(1.27*size,1.27*size+0.19,min(clearance.x,clearance.y));
    vec3 sheet=base;
    float w=px/size;
    float x=q.x;
    float wave=beat+6.7*iTime+0.46*sin(2.1*iTime+beat);
    q.y+=0.14*sin(wave+3.8*x)*smoothstep(-0.32,1.22,-x);
    float y=abs(q.y);
    float body=length(vec2((x-0.09)*1.22,q.y/(0.25+0.115*x)))-1.0;
    float d=body*0.31;
    float lift=1.0-smoothstep(0.0,1.0,body+1.0);
    vec2 across=vec2(-tangent.y,tangent.x);
    vec3 fishN=normalize(vec3(across*q.y*2.75+tangent*x*0.23,1.0));
    vec3 lightDir=normalize(vec3(-0.85,0.56,0.74));
    vec3 viewDir=normalize(vec3(0.0,-0.82,1.0));
    float spec=pow(max(dot(fishN,normalize(lightDir+viewDir)),0.0),55.0);
    float tail=max(abs(x+0.9)-0.32,max(y+0.56*(x+0.58),-x-0.98-0.93*y));
    float fin=length(vec2((x-0.1+0.75*y)*1.3,(y-0.24)*0.72))-0.137;
    d=min(d,min(tail,fin));
    float spot=noiseAt(q*vec2(3.6,4.3)+beat)+0.15*noiseAt(q*11.0);
    vec3 paint=mix(PAPER,RED,smoothstep(-0.11,0.0,spot+0.21*x));
    float scaleRow=9.0*q.y;
    vec2 cell=vec2(7.0*x+0.5*floor(scaleRow),scaleRow);
    float arc=abs(length(fract(cell)-0.5)-0.46);
    paint*=1.0-0.21*cut(arc-0.072,7.0*w)*cut(x-0.42,w);
    vec3 finInk=mix(PAPER,RED,0.34+0.23*sin(54.0*y+18.0*x));
    paint=mix(finInk,paint,cut(body*0.3,w));
    float gill=abs(length(vec2(x-0.81,0.72*y))-0.387);
    paint*=1.0-0.39*cut(gill-0.013,w)*smoothstep(0.04,0.17,y);
    float eye=length(vec2(x-0.638,y-0.139));
    paint=mix(paint,vec3(0.97,0.54,0.12),cut(eye-0.057,w));
    paint=mix(paint,BLUE*0.15,cut(eye-0.040,w));
    paint+=0.6*cut(length(vec2(x-0.627,y-0.152))-0.013,w);
    // Embossed body, gilded edges, and a soft shadow under the cutout.
    vec2 under=q-vec2(0.073,-0.079);
    float shadow=length(vec2((under.x-0.09)*1.22,under.y/(0.25+0.115*x)))-1.0;
    base*=1.0-0.67*cut(shadow,0.48);
    paint*=0.41+0.87*max(dot(fishN,lightDir),0.0);
    paint+=vec3(0.39,0.32,0.18)*spec*lift;
    paint=mix(paint,vec3(0.95,0.51,0.12)*(0.3+0.7*spec),cut(-d-0.019,w));
    float exposure=smoothstep(-0.5,0.41,0.81-abs(dot(rot2(0.20)*p+CENTER,vec2(1.0,0.86))-0.07));
    paint*=mix(vec3(0.41,0.49,0.63),vec3(1.0),exposure);
    base=mix(base,BLUE*0.31,cut(d-0.038,w));
    return mix(sheet,mix(base,paint,cut(d,w)),reveal);
}

// A broad window and a narrow strip of reflected sky in the lacquer.
float windowLight(vec3 r){
    vec2 a=vec2(dot(r.xy,vec2(0.8,0.6)),dot(r.xy,vec2(-0.6,0.8)));
    return cut(abs(a.y-0.63)-0.063,0.14)*cut(abs(a.x)-0.52,0.11)
         +0.44*cut(abs(a.y-0.80)-0.013,0.043);
}

vec3 inlay(vec2 q,float px,float tooth){
    float r=length(q);
    vec2 n=q/max(r,0.0001);
    float d=RADIUS-r;
    vec3 view=normalize(vec3(0.0,-0.82,1.0));
    vec3 key=normalize(vec3(-0.85,0.56,0.74));
    // Curved varnish over the two ink impression.
    vec3 normal=normalize(vec3(0.38*q/RADIUS,1.0));
    vec3 reflection=reflect(-view,normal);
    vec3 art=landscape(q/RADIUS,px/RADIUS,tooth);
    art*=0.68+0.54*dot(normal,key)+0.12*tooth;
    art*=0.36+0.64*smoothstep(0.029,0.054,d);
    art+=vec3(0.35,0.41,0.48)*windowLight(reflection)*0.29;
    art+=vec3(0.27,0.072,0.009)*exp(-abs(d-0.041)*120.0);
    // Turned lip with two rolled beads. The specular lobe follows the bevel.
    float profile=clamp((0.015-d)/0.014,-1.0,1.0);
    if(d>0.025)profile=clamp((0.031-d)/0.005,-1.0,1.0);
    float scratch=noiseAt(vec2(r*520.0,12.0*n.y));
    vec3 metalN=normalize(vec3(n*(profile+0.045*scratch),0.79));
    vec3 ray=reflect(-view,metalN);
    float lobe=pow(max(0.0,dot(ray,key)),26.0);
    float sky=0.12+0.49*smoothstep(-0.3,0.6,ray.z+0.56*ray.y);
    sky+=0.73*cut(abs(ray.x+0.36*ray.z)-0.21,0.18);
    float env=0.045+0.58*sky+1.6*windowLight(ray)+2.8*lobe;
    vec3 brass=vec3(0.98,0.54,0.17)*env*(1.0+0.24*tooth+0.28*scratch);
    brass*=1.0-0.84*cut(abs(d-0.025)-0.0019,px);
    return mix(brass,art,cut(0.036-d,px));
}

void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 screen=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec2 uv=screen*vec2(0.76,1.02);
    vec2 q=uv-CENTER;
    vec2 p=rot2(-0.20)*q;
    float px=1.80/iResolution.y;
    float dist=length(q)-RADIUS;
#if DEBUG_MODE == 2
    vec2 v=flow(p);
    vec3 col=mix(vec3(0.5+0.22*v,0.28*length(v)),vec3(0.03),cut(dist,px));
#else
    float fiber=hash12(fragCoord)-0.5;
    float tooth=noiseAt(uv*217.0)+0.62*noiseAt(uv*64.0);
    float pulp=noiseAt(rot2(0.65)*uv*vec2(32.0,315.0))
              +noiseAt(rot2(-1.19)*uv*vec2(25.0,266.0));
    vec3 col=PAPER;
    if(dist>-px)col=impression(p,px,tooth);
    col=mix(col,PAPER,cut(dist+0.003*tooth-0.012,px));
    // Pressed paper height and a grazing source from camera left.
    float ink=1.0-dot(col,vec3(0.25,0.65,0.1));
    float relief=-0.0033*ink+0.00042*(pulp+tooth);
    vec3 normal=normalize(vec3(-dFdx(relief),-dFdy(relief),px));
    float sun=max(0.0,dot(normal,normalize(vec3(-0.85,0.56,0.74))));
    float shade=cut(length(q-vec2(0.087,-0.062))-RADIUS,0.113);
    float ao=1.0-0.79*exp(-max(dist,0.0)*41.0);
    float pool=smoothstep(-0.45,0.41,0.81-abs(uv.x+uv.y*0.86-0.07)+0.36*noiseAt(uv*2.3));
    vec3 light=vec3(0.095,0.135,0.205)+vec3(1.68,1.46,1.16)*sun*pool*(1.0-shade);
    col*=light*ao*(1.0+0.11*tooth+0.12*fiber+0.07*noiseAt(uv*7.0));
    // Broken leaf catches on the pressed edges where pigment has pooled.
    float fleck=smoothstep(0.448,0.59,noiseAt(uv*124.0)+0.51*noiseAt(uv*51.0));
    col+=vec3(0.60,0.36,0.097)*fleck*ink*ink*pool*ao*sun;
    col=carp(col,p,px,-0.35,0.46,0.208,2.3);
    col=carp(col,p,px,-0.19,1.02,0.142,4.1);
    col=carp(col,p,px,-0.56,0.045,0.123,1.6);

    // A lone fish follows in the gap between shoals.
    col=carp(col,p,px,-0.285,2.20,0.164,7.6);
    // The visible wall is the union of the projected cylinder cross sections.
    vec2 top=q-vec2(0.0,0.057);
    float wall=length(vec2(q.x,q.y-clamp(q.y,0.0,0.057)))-RADIUS;
    float glint=pow(max(0.0,1.0-abs(q.x/RADIUS+0.71)),13.0);
    float height=top.y+sqrt(max(RADIUS*RADIUS-q.x*q.x,0.0));
    float groove=cut(abs(height+0.044)-0.002,px);
    vec3 side=vec3(0.21,0.026,0.005)*(0.14+glint*2.2+0.07*tooth);
    side+=vec3(0.89,0.44,0.09)*groove*(0.14+glint);
    side*=smoothstep(-0.061,-0.027,height);
    col=mix(col,side,cut(wall,px));
    vec3 front=vec3(0.0);
    float rim=length(top)-RADIUS;
    if(rim < px){
        if(rim < -0.042)front=inlay(top,px,tooth);
        else {
            // Integrate the narrow specular highlights across the lip.
            vec2 radial=top/max(length(top),0.001);
            for(int i=0;i<5;i++)
                front+=0.2*inlay(top+radial*(float(i)-2.0)*px*0.2,px*0.6,tooth);
        }
    }
    col=mix(col,front,cut(length(top)-RADIUS,px));
    col*=1.04-0.074*dot(screen,screen);
#endif
    fragColor=vec4(linearToSrgb(col),1.0);
}
