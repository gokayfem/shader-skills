// NIGHT SCHOOL  /  beeswax on black rag paper
// @render time=0.14
#define DEBUG_MODE 0 // 3 diffuse picks | 6 illumination
#define AA 4
const float reach=1.35;
const float pitch=.972;
vec3 lacquer(float i){
    vec3 pick=i< -1.5 ? vec3(.038,.29,.68) : i<-.5 ? vec3(.024,.61,.58):
        i<.5 ? vec3(1.,.61,.04):i<1.5 ? vec3(.90,.065,.132):vec3(.61,.045,.34);
    return srgbToLinear(pick);
}
float tip(float i){
    return .82+.68*i+(i< -1.5?-.24:i<-.5?.05:i<.5?.46:i<1.5?-.22:.06);
}
float slope(float i){return .256+.025*sin(i*4.+.2);}
float widthAt(float i,float y){
    return y<0.?0.:min(.45,.027+y*slope(i));
}
// Disk light projected through the pencil axis, with a narrower contact lobe.
float occlusion(vec2 p,vec3 l){
    float shadow=1.;
    for(int j=-2;j<=2;j++){
        float i=float(j);
        vec2 q=vec2(p.x-i*pitch,p.y-tip(i));
        float dz=.39;
        vec2 t=q+dz*l.xy/l.z;
        float w=widthAt(i,max(-t.y,0.));
        float d=max(abs(t.x)-w,t.y-.01);
        float pen=.014+.32*dz;
        float nearD=max(abs(q.x)-widthAt(i,max(-q.y,0.)),q.y);
        shadow*=mix(.035,1.,smoothstep(-pen,pen,d))*(1.-.65*exp(-8.*max(nearD,0.)));
    }
    return shadow;
}
// The paper grain selectively accepts wax under the strokes.
vec3 rag(vec2 p,vec3 l,vec3 energy){
    float tooth=valueNoise(p*99.);
    float pulp=valueNoise(p*44.);
    float fiber=valueNoise(vec2(p.x+.6*p.y,p.y)*vec2(153,22));
    vec3 a=srgbToLinear(vec3(.17,.174,.195))*(.42+.48*tooth+.37*pulp+.27*fiber);
    for(int j=-2;j<=2;j++){
        float i=float(j);
        vec2 q=p-vec2(i*pitch,tip(i));
        float u=q.y-.48*q.x;
        float v=q.x+.16*q.y;
        float wax=0.;
        float fade=smoothstep(.035,.26,u)*(1.-smoothstep(.62,1.56,u));
        if(abs(v)<.63 && fade>0.){
            // Join successive turn points, including a little wrist bow.
            float s=u+.048*sin(4.*v+i)+.011*valueNoise(q*16.);
            float stepY=.069+.012*sin(7.*i);
            for(int m=-2;m<=2;m++){
                float row=floor(s/stepY)+float(m);
                vec2 a=hash22(vec2(i,row)),b=hash22(vec2(i,row+1.));
                float side=2.*mod(row,2.)-1.;
                vec2 from=vec2(side*(.21+.24*a.x),(row+.46*a.y)*stepY);
                vec2 to=vec2(-side*(.21+.24*b.x),(row+1.+.46*b.y)*stepY);
                vec2 d=to-from,f=vec2(v,s)-from;
                float t=clamp(dot(d,f)/dot(d,d),0.,1.);
                float dist=length(f-t*d);
                wax=max(wax,1.-smoothstep(.005,.025+.023*a.y,dist));
            }
            wax*=fade;
        }
        float deposit=smoothstep(.69,1.18,.55*tooth+.42*pulp+.68*wax);
        vec2 id=floor(q*22.);
        vec2 point=fract(q*22.)-.16-.68*hash22(id);
        float radius=.26*pow(hash12(id+16.),13.);
        float dust=(1.-smoothstep(.0,.095,length(point*vec2(1.34,.9))-radius+.065*(tooth-.5)))*smoothstep(.04,.32,radius)
                   *(1.-smoothstep(.12,.84,length(q)));
        a=mix(a,lacquer(i),max(.88*deposit*fade,dust));
    }
    float sh=occlusion(p,l);
    return a*(vec3(.09,.125,.19)+energy*sh);
}
vec3 study(vec2 p,float phase){
    float i=clamp(floor(p.x/pitch+.5),-2.,2.);
    float x=p.x-i*pitch,y=tip(i)-p.y;
    vec2 st=vec2(x,y)+i*11.;
    float rough=valueNoise(st*83.)-.5;
    float cut=valueNoise(st*vec2(8,35))-.5;
    float k=slope(i);
    float r=.027+k*y+.009*cut+.006*rough;
    float swing=sin(phase);
    vec3 L=normalize(vec3(-.84+.48*swing,.32+.39*cos(phase),1.));
    vec3 H=normalize(L+vec3(0,0,1));
    float pool=p.x-.38*p.y-reach*swing;
    vec3 energy=vec3(1.04,.9,.77)*(.18+1.54*exp(-.55*pool*pool-.077*dot(p,p)));
    if(abs(x)>min(.45,r)||y<.014*rough+1.1*x*x)return rag(p,L,energy);

    // Intersect a six-sided barrel with a scored sharpening cone.
    float z=sqrt(max(.000001,r*r-x*x));
    float edge=abs(x)-.225;
    float h=.38971-1.73205*max(0.,edge);
    float bevel=smoothstep(-.024,.024,edge);
    float theta=atan(x,z);
    float flutes=theta*13.+.54*sin(y*4.+i)+i;
    vec3 n=normalize(vec3(x,k*r,z));
    float stria=valueNoise(st*vec2(160,7))-.5;
    float pore=valueNoise(st*vec2(72,16))-.5;
    float blade=valueNoise(vec2(theta*2.+i,95.*y+theta*3.))-.5;
    float tooth=valueNoise(st*152.)-.5;
    float fault=valueNoise(st*vec2(17,5))-.5;
    float border=r-length(vec2(x,h))+.018*stria+.013*pore;
    bool paint=border>0.;
    bool lead=r<.162+.009*pore+.009*rough+.011*sin(i+theta);
    vec3 pigment=lacquer(i);
    vec3 a;
    float mirror,gloss;
    if(paint){
        float chip=smoothstep(.32,.52,pore+.38*rough)*exp(-24.*border);
        float angle=sign(x)*bevel*1.047+.043*stria+.048*fault+.24*x;
        n=normalize(vec3(sin(angle),.018*rough,cos(angle)));
        a=pigment*(.94+.09*stria+.07*pore+.045*rough);
        a=mix(a,vec3(.62,.31,.12),chip);
        mirror=.29+.13*pore+.10*stria;
        gloss=120.;
        // Paired rules and a small hot-stamped diamond.
        vec2 b=vec2(x,y-2.16-.06*i);
        float diamond=abs(b.x)+.64*abs(b.y);
        float foil=min(abs(diamond-.106)-.009,diamond-.047);
        foil=min(foil,max(abs(abs(b.x)-.087)-.005,.22-b.y));
        if(foil<.003*rough && tooth+.5*rough>-.51){
            a=vec3(.81,.411,.066)*(.52+.64*rough);
            mirror=.8;
            gloss=14.;
        }
    }else{
        float tilt=.124*(fract(flutes)-.5)+.14*stria+.1*pore;
        n=normalize(n+vec3(tilt*cos(theta),.15*blade+.08*cut,-tilt*sin(theta)));
        float grain=.83+.45*stria+.44*pore+.21*fault+.14*tooth+.17*blade;
        a=srgbToLinear(vec3(.91,.701,.486))*grain;
        a*=.82+.18*smoothstep(.0,.026,-border);
        mirror=.076;
        gloss=21.;
        if(lead){
            a=pigment*(.48+.3*rough+.18*tooth+.12*blade);
            n=normalize(n+vec3(.17*rough,.18*tooth,.0));
            mirror=.24+.23*rough;
            gloss=42.;
        }
    }
    float height=.39+min(h,z);
    // The next barrel can block a grazing light on the side facet.
    float rise=max(0.,.779-height);
    float across=pitch+x-.235-rise*(-L.x)/L.z;
    float block=smoothstep(-.13,.15,-across)*smoothstep(0.,.45,tip(i-1.)-p.y-1.26);
    if(i> -2.) energy*=1.-.92*block;
    float ao=1.-.91*pow(abs(x)/.45,5.);
    float lit=max(dot(n,L),0.);
    if(paint && abs(edge)<.024) mirror*=1.65;
    float glint=pow(max(dot(n,H),0.),gloss);
    vec3 R=reflect(vec3(0,0,-1),n);
    float strip=exp(-62.*pow(abs(R.x-.11-.22*sin(phase+.8)-.11*p.y),2.))
                 *smoothstep(.1,.94,R.z)*exp(-.53*pool*pool);
    vec3 fill=vec3(.067,.103,.175)*(.55+.64*n.x);
    vec3 col=a*(fill+energy*lit)+energy*mirror*glint;
    col+=vec3(.64,.81,1.)*mirror*(.63*strip+.33*pow(max(0.,n.x),12.));
#if DEBUG_MODE == 3
    return a;
#elif DEBUG_MODE == 6
    return vec3(lit);
#endif
    return col*ao;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 sum=vec3(0);
    for(int j=0;j<AA*AA;j++){
        vec2 off=(vec2(j%AA,j/AA)+.5)/float(AA)-.5;
        vec2 uv=(fragCoord-.5*iResolution.xy)/iResolution.y;
        float blur=1.+4.*smoothstep(.39,1.,abs(uv.x)+.46*abs(uv.y));
        uv+=(off*blur+(blur-1.)*.22*(hash22(fragCoord+float(j)*71.)-.5))/iResolution.y;
        vec2 p=mat2(.707107,.707107,-.707107,.707107)*uv*3.95;
        vec3 c=study(p,6.283185307*fract(iTime/3.));
        c*=1.14-.56*dot(uv,uv);
        vec3 hot=max(vec3(0),c-.64);
        sum+=min(c,.64)+.36*hot/(hot+.36);
    }
    fragColor=vec4(linearToSrgb(sum/float(AA*AA))+ditherTPDF(fragCoord,0),1.);
}
