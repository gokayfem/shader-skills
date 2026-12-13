// FIRST LIGHT | dew on a butterfly's wing
// @render time=0.25
const float ROW=.73;
const float MAG=4.15; // horizontal cells per half image height
const int SAMPLES=24;
float sq(float x){return x*x;}
float lobe(float x){return exp(-x*x);}

vec3 wing(vec2 pos,float t,float px){
    vec2 p=mat2(.84,-.543,.543,.84)*pos*MAG;
    float fold=.28*p.x+.17*p.y;
    p.y+=.034*p.x*p.x+.15*sin(p.x*.85);
    p.x+=.32*sin(.65*p.y+.25*p.x)+.12*sin(p.y*1.3);
    p+=.18*(valueNoise(p*.87)-.5);
    float tilt=.45*sin(t+fold)+.18*sin(2.*fold+.3*sin(t));
    float row=floor(p.y/ROW+.5);
    vec3 col=vec3(.002,.003,.005);
    // Back to front. The row offset is applied BEFORE the centered fold.
    for(int j=1;j>=-1;j--){
        float y=row+float(j);
        vec2 pitch=vec2(1.,ROW);
        vec2 grid=p-vec2(.5*mod(y,2.)+.22*sin(y*1.3),0.);
        vec2 local=domRepeat(grid,pitch)-vec2(0.,float(j)*ROW);
        for(int i=-1;i<=1;i++){
            vec2 q=local-vec2(float(i),0.);
            if(abs(q.x)>1.26)continue;
            vec2 id=floor(grid/pitch+.5)+vec2(i,j);
            vec3 h=hash33(vec3(id,12.));
            vec2 center=p-q;
            q+=.17*(h.xy-.5);
            q.x+=((h.z-.5)*.34-.055)*q.y+.035*q.y*q.y;
            float x=q.x/(.535+.09*h.y-.09*sq(q.y-.23));
            float u=x*(1.+.06*q.y)+.008*sin(7.*q.y+h.y*10.);
            float f=u*(54.+h.z*13.)+h.x*12.;
            float tip=q.y-.62+.23*sq(x)+.14*sq(sq(x))+.21*(h.x-.5)+.13*x*(h.y-.5);
            tip+=.046*cos(f*(.22+.085*h.y))+.013*cos(f*.71)+.009*sin(f*1.8);
            float side=(abs(x)-1.)*.5;
            float d=max(side,tip);
            float shadow=max(side-.042,tip-.075);
            col*=.13+.87*smoothstep(-.065,.136,shadow);
            if(d>px)continue;
            // Thin ridges flare on one face, with cross-ribs between.
            float rib=.5+.5*cos(f);
            float bridge=.5+.5*cos(111.*q.y+2.*sin(f*.5)+h.x*8.);
            float grit=valueNoise(vec2(u*43.,q.y*32.)+id*11.);
            float angle=.35*x+.23*q.y+tilt+.52*(h.z-.5)+.08*(grit-.5);
            vec3 blue=mix(vec3(.068,.028,.37),vec3(.006,.28,.74),smoothstep(-.65,.04,angle));
            blue=mix(blue,vec3(.014,.64,.48),smoothstep(.02,.65,angle));
            float r=length((center-vec2(1.,-1.))*vec2(.8,1.))+.6*h.x+.33*sin(center.y*.85);
            vec3 base=mix(blue,vec3(.008,.004,.009),smoothstep(2.6,3.15,r));
            float amber=smoothstep(3.68,4.25,r)*(1.-smoothstep(4.45,5.18,r));
            base=mix(base,mix(vec3(.66,.21,.027),vec3(1.,.65,.22),h.z),amber);
            base=mix(base,blue,smoothstep(5.65,6.55,r));
            float gain=(.16+1.65*lobe(angle*2.75))*(.45+.88*h.y);
            vec3 c=base*gain*(.31+.39*rib+.19*bridge+.54*grit);
            float rim=lobe((d+.016)*66.);
            c+=vec3(.65,.88,1.)*(.006+.33*lobe(7.*angle))*
                (rim*.66+sq(sq(rib))*(.14+1.6*grit*grit));
            // Narrow, broken specular trace on the steep flank of each ridge.
            float facet=angle+.21*sin(f)+.09*(grit-.5);
            c+=vec3(.68,.9,1.)*lobe(facet*15.)*sq(rib)*sq(grit)*1.6;
            c+=base*rim*(.17+.8*grit);
            col=mix(col,c,1.-smoothstep(-px,px,d));
        }
    }
    return col*(.39+1.7*lobe((pos.y-.3*pos.x+.22*sin(t))*1.65));
}

vec3 photo(vec2 uv,float t,float px){
    vec2 p=uv+vec2(.026*sin(t),.04*cos(t));
    // Accumulate every shadow, including where two penumbrae meet.
    vec2 sun=normalize(vec2(-.73+.17*sin(t),.75));
    float light=1.;
    vec3 cap=vec3(0.,0.,1.);
    bool inside=false;
    for(int i=0;i<5;i++){
        vec3 drop=vec3(.36,.086,.306);
        if(i==1)drop=vec3(-.29,-.22,.093);
        if(i==2)drop=vec3(-.126,-.26,.037);
        if(i==3)drop=vec3(.886,.12,.059);
        if(i==4)drop=vec3(-.79,.06,.035);
        vec2 delta=(p-drop.xy)/drop.z;
        float m=length(delta);
        if(m<1.){cap=drop;inside=true;}
        if(m<2.2){
            float occl=smoothstep(.98,1.19,m);
            float shade=smoothstep(.72,1.67,length(delta+.48*sun));
            float focus=lobe((m-1.17)*10.)*lobe(length(delta+1.17*sun)*2.8);
            light*=(.07+.93*occl)*(.15+.85*shade+4.8*focus);
        }
    }
    if(!inside)return wing(p,t,px)*light;
    vec2 q=(p-cap.xy)/cap.z;
    float r=length(q);
    // Trace through the water-air interface down to the wing plane.
    float z=sqrt(max(0.,1.-r*r));
    vec3 n=vec3(q,z);
    vec3 v=reflect(vec3(0.,0.,-1.),n);
    vec3 tr=refract(vec3(0.,0.,-1.),n,1./1.333);
    // The cap center sits a little above the contact plane.
    vec3 c=wing(p-cap.z*(z+.21)*tr.xy/tr.z,t,px);
    float fres=.021+.979*pow(1.-z,5.);
    float sky=smoothstep(.035,.165,v.y+.27*v.x+.04*sin(13.*v.x));
    vec3 env=mix(vec3(.052,.082,.139),vec3(1.3,2.5,4.2),sky);
    vec2 a=v.xy-.78*sun;
    a.y+=.29*a.x;
    float windowLight=(1.-smoothstep(.03,.075,abs(a.y)))*(1.-smoothstep(.17,.26,abs(a.x)));
    windowLight*=.32+.68*smoothstep(.008,.018,abs(a.x-.06));
    env+=vec3(185.,162.,136.)*(windowLight+2.*lobe(length(a)*23.)+.12*lobe(length(a)*4.))*smoothstep(.0,.26,v.z);
    env+=vec3(12.,23.,38.)*lobe((v.x-.87+.28*v.y)*34.)*lobe(v.y*2.4)*smoothstep(.04,.43,v.z)
        +vec3(36.,44.,58.)*lobe(length(v.xy-vec2(-.72,.22))*29.)*smoothstep(.1,.42,v.z);
    float bounce=lobe(length(q+.77*sun)*3.8);
    return mix(c*(.025+.62*z*z+4.3*bounce)*smoothstep(.01,.33,z),env,fres);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float t=6.2831853*fract(iTime/3.);
    float blur=max(.0021,1.1/iResolution.y)+.014*min(1.,sq(uv.y-.29*uv.x));
    vec3 sum=vec3(0.);
    for(int k=0;k<SAMPLES;k++){
        float a=float(k)*2.39996;
        vec2 off=vec2(cos(a),sin(a))*sqrt((float(k)+.5)/float(SAMPLES));
        vec3 c=photo(uv+off*blur,t,MAG/iResolution.y);
        sum+=tonemapAgXPunchy(c*exp(-.34*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(sum/float(SAMPLES))+ditherTPDF(fragCoord,0),1.);
}
