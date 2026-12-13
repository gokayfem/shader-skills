// Pelagia — one stroke in three seconds
// @render time=0.55
const float bellWidth=0.85, contraction=0.079;
const float bellHeight=0.79, lift=0.092;
const float cycle = 6.2831853;
float bellCurve(float x){return exp(-x*x);}
float cover(float d,float aa){return 1.0-smoothstep(-aa,aa,d);}
vec3 sea(vec2 uv,float t){
    vec2 q=uv+vec2(0.03*sin(t),0.02*cos(t));
    float light=exp(-1.3*length(q-vec2(0.6,1.32)));
    float rays=fbm(vec2(7.0*(q.x-0.45*q.y),q.y*0.45),4);
    vec3 c=vec3(0.001,0.006,0.014)+vec3(0.017,0.26,0.43)*light*(0.85+0.45*rays);
    for(int j=0;j<4;j++){
        float k=float(j);
        vec2 v=uv*(4.0+4.0*k)+vec2(sin(t+k),cos(t+k))*0.24;
        vec2 id=floor(v)+31.0*k;
        float r=hash12(id);
        float d=length(fract(v)-0.2-0.6*hash22(id));
        c+=vec3(0.45,0.94,1.0)*pow(r,8.0)*(0.065+k*0.037)*bellCurve(d/(0.085-0.021*k));
    }
    return c;
}
// Pigment islands in surface space. Different diameter and density per cell.
float islands(vec2 p,float scale){
    vec2 g=floor(p);
    float m=0.0;
    for(int j=-1;j<=1;j++) for(int i=-1;i<=1;i++){
        vec2 o=vec2(i,j);
        float r=hash12(g+o);
        vec2 v=fract(p)-o-0.15-0.7*hash22(g+o);
        m+=smoothstep(0.36,0.88,r)*cover(length(v)-(0.046+0.19*r*r)*scale,0.059);
    }
    return m;
}
vec3 medusa(vec2 p,float t,float aa,vec3 c){
    float w=bellWidth+contraction*cos(t);
    float h=bellHeight-lift*cos(t);
    float tilt=0.165;
    vec3 blue=vec3(0.16,0.73,1.0), gold=vec3(1.0,0.235,0.047);
    float x=p.x/w;
    float rim=sqrt(max(0.0,1.0-x*x));
    float rise=h*rim*rim;
    c+=blue*0.052*bellCurve(length(p-vec2(0.0,0.34))/0.7);
    c+=gold*0.43*bellCurve(length(p*vec2(0.85,1.6)-vec2(0.0,0.43))/0.36);
    // Rear edge seen through the cavity
    float back=p.y-tilt*rim;
    c+=blue*rim*(0.47*bellCurve(back/0.021)+0.18*bellCurve(back/0.09));
    for(int i=0;i<50;i++){
        float k=float(i), seed=hash12(vec2(k,13.0));
        float a=k*2.4;
        float s=-p.y-(tilt-0.038)*sin(a);
        float l=0.53+0.92*seed-0.46*abs(cos(a));
        float f=clamp(s/l,0.0,1.0);
        float u=cos(a)*(bellWidth+contraction*cos(t-3.0*s))*(1.0-0.52*f);
        u+=s*(0.099*sin(7.0*s-t+k)+0.029*sin(15.0*s-2.0*t+a)-0.33*s);
        float d=abs(p.x-u);
        float radius=(0.0013+0.005*seed)*(1.0-f);
        float defocus=aa+0.004*(1.0-sin(a));
        float thread=cover(d-radius,defocus)*min(1.0,radius/defocus);
        c+=mix(blue,gold,seed*seed)*(0.07*bellCurve(d/0.017)*(1.0-f)+1.1*thread)*smoothstep(-0.06,0.0,s)*cover(s-l,aa);
    }
    // Six oral arms, each a central cord and a stack of translucent ruffles
    for(int i=0;i<6;i++){
        float k=float(i);
        float s=0.23-p.y, l=1.15+0.27*sin(k*4.0);
        float f=clamp(s/l,0.0,1.0);
        float u=0.114*(k-2.5)*(0.76+0.45*f)-0.24*s*s+0.081*sin(k+6.0*s-t);
        float r=0.14*sqrt(1.0-f)*(0.82+0.18*sin(12.0*s+k-t));
        float v=p.x-u;
        if(abs(v)<2.1*r && s>0.0 && s<l){
            float fade=smoothstep(0.0,0.16,s)*smoothstep(0.0,0.06,l-s);
            float n=fbm(vec2(v*23.0+13.0*k,s*23.0),3);
            float wave=31.0*s+4.0*sin(6.0*s+k)+k;
            vec3 dye=mix(gold,blue,0.18+0.17*sin(k*1.4));
            c*=1.0-0.51*fade*bellCurve((v-0.33*r)/(r+0.008))*cover(abs(v)-1.55*r,0.5*r+0.00001);
            c=mix(c,dye*0.096,0.7*fade*cover(abs(v)-r*0.56,0.014));
            for(int j=0;j<4;j++){
                float b=float(j);
                float phase=(wave-t)*2.0+1.7*b+1.45*n+v*29.0;
                float fold=sin(phase);
                float edge=v-r*(0.64*cos(wave*0.5+b*1.5 + 0.31*sin(t-5.0*s))+0.27*fold+0.19*n);
                float d=abs(edge)-r*(0.32+0.12*cos(phase));
                float side=bellCurve((d+0.003)/0.006);
                float light=0.55+0.38*cos(phase)+0.26*n;
                vec3 tissue=dye*(0.052+1.48*light*light+0.45*side)+vec3(0.68,0.43,0.34)*side*light;
                c=mix(c,tissue,fade*0.61*cover(d,0.005));
            }
        }
    }
    // Project y = h(1-x^2-z^2) - tilt*z by completing the square.
    // Extend the SDF base to below the cavity to isolate the curved edge, then trim.
    float offset=0.5*tilt/h;
    float crown=h*(1.0+offset*offset);
    float base=h+tilt;
    float extent=crown+base;
    float curve=sdParabolaSegment(p+vec2(0.0,base),w*sqrt(extent/h),extent);
    float ang=acos(clamp(x,-1.0,1.0));
    float skirt=p.y+rim*(tilt+0.022*cos(24.0*ang)+0.008*sin(48.0*ang));
    float d=max(curve,-skirt);
    if(d>0.16) return c;
    float z0=sqrt(max(0.0,(rise-p.y)/h+offset*offset));
    float z=z0-offset;
    float r=length(vec2(x,z));
    float a=r<0.00001 ? 0.0 : atan(z,x);
    vec2 st=vec2(x,z);
    float n=fbm(st*13.0,4);
    float ribs=a*12.0+0.27*sin(8.0*r)+0.32*n;
    float rib=sin(ribs)*r;
    float groove=bellCurve(rib/0.077);
    float fine=bellCurve((abs(rib)-0.065)/0.017);
    float spots=islands(st*15.0+0.39*n,0.93)+0.55*islands(st*32.0+0.42*n,0.82);
    vec3 normal=normalize(vec3(2.0*h*x/w,1.0,2.0*h*z0/w)
        +0.24*sin(2.0*ribs)*vec3(z,0.0,-x)+0.10*n);
    vec3 key=normalize(vec3(-0.46,0.72,0.4));
    float diffuse=max(0.0,dot(normal,key));
    float fres=pow(1.0-clamp(normal.z,0.0,1.0),3.0);
    float spec=pow(max(0.0,dot(normal,normalize(key+vec3(0,0,1)))),78.0);
    float depth=max(0.0,-curve);
    // Inner amber lobes, set back from the transparent outer cap
    float inner=depth-0.112-0.012*n;
    float lobes=0.5+0.5*cos(a*8.0+0.5*n);
    float organ=bellCurve((inner-0.18+0.11*lobes)/0.142)*smoothstep(-0.02,0.06,inner)*smoothstep(0.02,0.22,skirt);
    vec3 tissue=gold*organ*(0.35+1.83*lobes+0.48*n)+gold*0.39*bellCurve(inner/0.016);
    // Diffuse light scattered through the stomach behind the clear skirt.
    vec2 gut=p/vec2(w,h)-vec2(0.0,0.21);
    float core=bellCurve(length(gut*vec2(2.65,5.1)));
    tissue+=gold*core*(0.84+0.6*lobes+0.45*n);
    // Branches diverge from the radial canals as they approach the lip.
    float split=smoothstep(0.4,1.0,r);
    float branches=abs(rib)-0.66*split-0.085*n;
    float capillary=bellCurve(branches/0.023)+0.45*bellCurve((branches+0.36*split)/0.018);
    float cells=fbm(st*54.0,3);
    tissue*=0.88+0.38*cells+0.18*sin(a*72.0+6.0*n);
    vec3 gel=blue*(0.012+0.09*diffuse+0.08*n+0.72*fres+0.33*groove+0.22*fine);
    gel+=blue*(capillary*0.49*split+0.24*cells*cells);
    gel+=vec3(0.62,0.91,1.0)*(spots*(0.36+1.58*diffuse)+spec*1.46);
    gel+=blue*(0.64*bellCurve((curve+0.019)/0.015)+0.48*bellCurve(skirt/0.041));
    float fringe=sin(ang*93.0+3.0*n);
    gel+=vec3(0.8,0.57,0.38)*(1.0+fringe)*bellCurve((skirt-0.016)/0.015);
    c=mix(c,c*vec3(0.6,0.51,0.44)*(1.0-0.64*core)+gel+tissue,cover(d,aa));
    return c+blue*(0.37*bellCurve(d/0.004)+0.09*bellCurve(d/0.045));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t=cycle*fract(iTime/3.0);
    float a=0.79+0.035*sin(t);
    vec2 p=mat2(cos(a),sin(a),-sin(a),cos(a))*(uv-vec2(0.36,0.02));
    p.y+=0.06*sin(t);
    vec3 water=sea(uv,t);
    vec3 c=vec3(0.0);
    for(int j=0;j<4;j++){
        vec2 sub=vec2(float(j%2),float(j/2))-0.5;
        c+=0.25*tonemapAgXPunchy(medusa(p+sub/iResolution.y,t,1.15/iResolution.y,water));
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.0);
}
