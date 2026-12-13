// The garden upside down
// @render time=0.35
#define DEBUG_MODE 0
const float bend=0.13;
const float breath=0.052;
const vec3 amber=vec3(1.0,0.64,0.27);
float px, phase;
vec2 A,B,C;
float sq(float v){return v*v;}
float bell(vec2 v){return exp(-dot(v,v));}
vec2 pointAt(float x){
    float u=0.25*x+0.5;
    return mix(mix(A,B,u),mix(B,C,u),u);
}
vec3 grove(vec2 p){
    float l=bell((p-vec2(-1.12,0.91))*vec2(1.2,1.7));
    float m=valueNoise(p*2.4)+0.27*valueNoise(p*5.0);
    vec3 c=vec3(0.002,0.018,0.014)*exp(3.1*m)+vec3(0.002,0.008,0.016);
    c+=amber*l*(1.0+m);
    c+=vec3(0.002,0.098,0.13)*bell((p-vec2(1.5,-0.27))*1.8);
    return c;
}
vec3 garden(vec2 p){
    vec3 c=grove(p);
    for(int i=0;i<50;i++){
        vec2 s=hash22(vec2(float(i),4.0));
        vec2 a=s*vec2(4.4,2.6)-vec2(2.2,1.3);
        a.x+=0.034*sin(phase+5.0*a.y);
        float u=hash12(s*13.0);
        float r=length(p-a)/(0.046+0.21*u);
        float w=0.08+0.22*u;
        c+=(1.0-smoothstep(1.0-w,1.0+w,r))*(0.6+0.6*r*r)
          *(amber*2.4*bell((a-vec2(-1.04,0.82))*1.8)+vec3(0.064,0.17,0.16)*sq(u));
    }
    vec2 f=p-vec2(-0.94+0.08*sin(phase-0.6),-0.56);
    for(int i=0;i<11;i++){
        float t=float(i)*0.571;
        vec2 v=vec2(cos(t),sin(t));
        vec2 q=vec2(dot(f,v),dot(f,vec2(-v.y,v.x)));
        c=mix(c,vec3(0.87,0.021,0.084)*(0.73+0.58*v.y),0.54*bell((q-vec2(0.43,0.0))*vec2(2.46,4.0)));
    }
    // Soft out-of-focus capture threads, each with a different depth of field.
    for(int i=0;i<3;i++){
        float k=float(i);
        vec2 a=vec2(-2.0,1.47-0.45*k);
        vec2 b=vec2(-0.13,0.34-0.93*k+0.09*sin(phase+k));
        vec2 e=vec2(2.0,0.91-0.62*k);
        float dist=sdQuadraticBezier(p,a,b,e);
        float width=0.013+0.007*k;
        float light=0.36+0.34*sin(8.0*p.x+k);
        c+=vec3(0.7,0.86,0.83)*exp(-sq(dist/width))*0.068*light;
        float u=p.x*3.5+k+0.23*sin(5.0*p.x+k);
        float flare=hash12(vec2(floor(u),k));
        c+=amber*0.36*flare*flare*(1.0-smoothstep(0.43,1.13,length(vec2((fract(u)-0.5)*0.31,dist))/(width*(1.3+1.15*flare))));
    }
    return mix(c,vec3(0.84,0.25,0.018),0.84*bell(f*4.0));
}
// Two staggered whorls with fluted petals and a raised disk of florets
vec3 cosmos(vec2 p,float w){
    vec3 c=grove(p);
    p-=vec2(-0.16+0.15*sin(phase-0.6),-0.07);
    p.y+=0.13*p.x;
    float r=length(p);
    float a=atan(p.y,p.x+1e-7);
    c=mix(c,vec3(0.09,0.19,0.022),smoothstep(0.0,0.06,-p.y)*(1.0-smoothstep(0.019,0.024+w,abs(p.x+0.15*p.y+0.11*p.y*p.y))));
    for(int j=0;j<2;j++){
        float t=a*1.4323945+0.43*float(j)+0.06*sin(a*3.0);
        float id=floor(t+0.5);
        float h=0.5+0.5*sin(id*4.18879+float(j));
        float u=fract(t+0.5)-0.5;
        float v=r/(0.77+0.25*h-0.12*float(j));
        float edge=length(vec2((v-0.49)*1.98,u*(1.49+0.75*v)))-1.0+0.038*cos(u*31.0+h*7.0)+0.01*cos(69.0*u);
        float folds=0.5+0.5*cos(20.0*u+v*2.0+h);
        vec3 petal=mix(vec3(0.31,0.001,0.043),vec3(2.9,0.15,0.47),smoothstep(0.14,0.89,v+0.086*folds));
        petal+=vec3(1.9,0.83,0.61)*pow(v,5.0)*0.52;
        petal*=(0.37+0.64*float(j))*(0.47+0.38*folds+0.28*h+0.13*cos(61.0*u+v*4.0)+0.14*sin(a*3.0+v));
        petal+=vec3(1.6,0.46,0.22)*exp(-abs(edge)*26.0)*max(0.0,-sin(a))*v;
        petal*=0.5+0.5*smoothstep(0.21,0.34,v);
        c=mix(c,petal,1.0-smoothstep(-w*2.0,w*2.0,edge));
    }
    vec2 cell=p*51.0;
    cell.x+=0.5*mod(floor(cell.y),2.0);
    float pollen=hash12(floor(cell));
    float cap=bell((fract(cell)-vec2(0.4,0.6))*3.6);
    vec3 disk=mix(vec3(0.24,0.039,0.003),vec3(4.7,1.63,0.035),(0.07+0.93*smoothstep(0.025,0.13,r))*(0.14+0.54*pollen+0.49*cap));
    disk+=vec3(2.9,1.32,0.24)*cap*cap*(0.2+0.8*pollen);
    return mix(c,disk,1.0-smoothstep(0.215-w,0.215+w,r+0.026*pollen));
}
vec3 bead(vec3 bg,vec2 p,float x,float R){
    vec2 s=pointAt(x);
    float weight=smoothstep(0.0,0.4,R);
    float lean=0.115*sin(phase-1.05)*weight;
    vec2 q=(p-s)/R;
    if(R<0.015){
        q.y+=0.23;
        float soft=px/R;
        vec3 glint=vec3(0.007,0.025,0.018)+amber*7.0*bell((q-vec2(-0.34,0.46))/(0.29+0.22*soft));
        return mix(bg,glint,1.0-smoothstep(1.0-0.62*soft,1.0+0.62*soft,length(q)));
    }
    if(abs(q.x)>1.5||abs(q.y)>2.35)return bg;
    q.y+=0.29+0.53*weight;
    q.x-=lean*(0.82-q.y);
    q.y/=1.0+0.075*weight;
    q.x*=1.0+weight*(0.29*q.y+0.14*q.y*q.y);
    float r=length(q),w=px/R;
    if(r>1.0+w)return bg;
    float z=sqrt(max(0.0,1.0-r*r));
    vec3 n=normalize(vec3(q.x*(1.0+weight*0.29*q.y),q.y+weight*0.2*q.x*q.x,z));
    vec2 ray=-q*(1.51/(z+0.32))+vec2(0.78*(x-0.43)-lean,0.12*s.y-0.14);
    vec3 water=grove(ray);
    if(R>0.053) water=cosmos(ray,w);
    vec2 refl=2.0*n.xy*n.z;
    float fres=0.022+0.97*pow(1.0-z,4.0);
    water*=1.0-0.94*smoothstep(0.59,0.91,r);
    water=mix(water,grove(refl*1.8)*2.1,fres);
    water+=amber*(19.0*bell((refl-vec2(-0.68,0.68))*18.0)+0.85*bell((refl-vec2(-0.67,0.7))*5.0));
    water+=vec3(0.64,0.94,1.0)*exp(-sq((r-0.96)/0.017))*smoothstep(0.33,0.96,-q.y+q.x*0.46)*2.9;
    water+=amber*exp(-sq((r-0.986)/0.011))*smoothstep(-0.28,0.87,q.y-q.x)*3.0;
    // The wet strand is seen through the near face, bowed by refraction.
    float thread=(pointAt(p.x).y-p.y)/R-0.198*weight*z*z;
    float contact=exp(-sq(thread/(0.006+w*0.62)));
    water=mix(water,vec3(0.002,0.007,0.012),0.83*contact);
    water+=vec3(1.0,0.82,0.55)*exp(-sq((thread+0.012)/(0.004+w*0.5)))*(0.14+2.3*sq(q.x)+2.0*pow(r,12.0));
    water+=amber*bell((q-vec2(-0.40,0.48))*42.0)*18.0;
    water+=vec3(0.54,0.81,1.0)*bell((q-vec2(0.70,-0.47))*vec2(33.0,17.0))*1.9;
    return mix(bg,water,1.0-smoothstep(1.0-0.65*w,1.0+0.65*w,r));
}
vec3 scene(vec2 p){
    vec3 c=garden(p);
    // The same unsigned field determines silk coverage, dark underside and sunlit filament.
    float d=sdQuadraticBezier(p,A,B,C);
    if(DEBUG_MODE==1)return vec3(exp(-18.0*d));
    float side=sign(p.y-pointAt(p.x).y);
    c*=1.0-0.85*exp(-sq((side*d+0.002)/0.003));
    c+=amber*0.14*exp(-sq(d/0.018))*sq(sin(5.3*p.x+0.4*sin(phase)));
    c+=vec3(1.0,0.88,0.65)*(0.46+3.7*sq(sin(p.x*4.1+0.35*sin(phase))))*exp(-sq((side*d-0.001)/max(px*0.61,0.0013)));
    for(int i=0;i<83;i++){
        float k=float(i);
        float x=-1.75+0.042*k+0.01*hash12(vec2(k,2.0));
        float R=0.002+0.011*pow(hash12(vec2(k,7.0)),3.0);
        if(abs(x+1.12)<0.05||abs(x+0.80)<0.061||abs(x+0.243)<0.046||abs(x-0.925)<0.067||abs(x-1.55)<0.05)continue;
        if(abs(x-0.43)<0.39||abs(x+0.52)<0.19||abs(x+1.31)<0.10||abs(x-1.26)<0.135)continue;
        c=bead(c,p,x,R);
    }
    c=bead(c,p,-1.12,0.030);
    c=bead(c,p,-0.80,0.042);
    c=bead(c,p,-0.243,0.024);
    c=bead(c,p,0.925,0.046);
    c=bead(c,p,1.55,0.026);
    c=bead(c,p,-1.31,0.074);
    c=bead(c,p,-0.52,0.152);
    c=bead(c,p,1.26,0.104);
    c=bead(c,p,0.43,0.385);
    return c*exp(-0.36*dot(p,p));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    px=2.0/iResolution.y;
    phase=6.2831853*fract(iTime/3.0);
    A=vec2(-2.0,1.08); C=vec2(2.0,0.44);
    B=vec2(0.0,0.76-8.0*bend+2.0*breath*sin(phase));
    vec3 c=vec3(0.0);
    for(int i=0;i<4;i++){
        vec2 jitter=vec2(0.25)*vec2(i%2,i/2)*2.0-0.25;
        vec2 p=(2.0*(fragCoord+jitter)-iResolution.xy)/iResolution.y;
        c+=0.25*tonemapAgXPunchy(scene(p));
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.0);
}
