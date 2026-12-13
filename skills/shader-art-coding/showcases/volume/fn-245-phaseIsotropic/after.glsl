// First light on the brook
// @render time=1.2
const float EXTINCTION=0.235;
const float SUN=32.0;
float timeAngle, pixel;
float sat1(float x){return clamp(x,0.0,1.0);}
float sq(float x){return x*x;}
float alpha(float d){return 1.0-smoothstep(-pixel*0.69,pixel*0.69,d);}
mat2 turn(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}
float stroke(vec2 p,vec2 a,vec2 b,float r,float s){
    vec2 v=b-a;
    float u=sat1(dot(p-a,v)/dot(v,v));
    return length(p-a-u*v)-mix(r,s,u);
}
// Orthographic woodland. z indexes successive slabs behind the glade.
float opening(vec2 p,float z){
    float u=p.x+0.84*p.y-74.+5.*z;
    float breeze=6.*sin(timeAngle+0.011*u)+3.*sin(2.*timeAngle+z*0.3);
    float canopy=fbm(vec2((u+breeze)*0.015,3.+z*0.135),4);
    return exp(-sq(u/247.))*smoothstep(-0.36,0.33,canopy+0.08);
}
vec3 mist(vec2 p,vec3 behind,float z,float weight){
    vec2 drift=vec2(0.26*cos(timeAngle+z),0.14*sin(timeAngle+z));
    float cloud=fbm(p*0.008+drift+vec2(z*11.,0.),3);
    float low=exp(-sq((p.y-91.)/82.));
    float density=EXTINCTION*(0.73+0.49*low+0.48*cloud);
    float trans=exp(-density*weight);
    float beams=opening(p,z);
    vec3 skylight=vec3(0.26,0.68,1.04)*(0.6+0.12*z);
    vec3 lit=SUN*vec3(1.,0.566,0.225)*(0.62+0.48*cloud)*beams;
    return behind*trans+(1.-trans)*phaseIsotropic()*(skylight+lit);
}
vec3 grove(vec2 p){
    float glow=exp(-sq((p.x+205.)/157.)-sq((p.y-380.)/290.));
    vec3 c=vec3(0.27,0.44,0.51)+glow*vec3(6.5,3.7,1.25);
    float rough=fbm(p*0.024,4);
    for(int i=9;i>=1;i--){
        float z=float(i);
        float cell=650./(0.82+z);
        float bend=32.*sin(0.006*p.y+z*7.3)+p.y*0.12*cos(z*5.);
        float x=p.x+bend+cell*z*7.71;
        float id=floor(x/cell);
        vec2 rnd=hash22(vec2(id,z));
        float u=(fract(x/cell)-0.28-0.44*rnd.y)*cell;
        float radius=cell*(0.045+0.13*rnd.x);
        float y0=38.+10.*z+37.*sin(id+z*3.);
        if(i<=2){
            float side=p.x<0.?-1.:1.;
            float center=i==1?side*413.-11.:side*323.+19.;
            u=p.x-center+0.57*bend+0.046*p.y*side;
            radius=i==1?58.+14.*side:25.-9.*side;
            y0=i==1?112.+11.*side:131.-18.*side;
        }
        float h=p.y-y0;
        float r=radius*(0.98-0.00052*h+1.32*exp(-max(0.,h)*0.021));
        float d=abs(u)-r+3.*rough;
        float blur=1.4+z*1.19;
        float branch=1.e3;
        if(i>=3){
            float b=p.y-0.68*abs(u)+z*83.+id*137.;
            float tier=floor(b/156.);
            float m=hash12(vec2(tier,id));
            branch=max(abs(mod(b,156.)-78.+18.*rough)-radius*(0.41-abs(u)/cell),abs(u)-cell*m*0.49);
        }
        float wood=max(min(d,branch),-h+13.*rough);
        float crown=fbm(p*0.012+z*14.,4)+0.42*rough+0.0014*(p.y-390.);
        float leafMass=max(abs(u)-0.68*cell,31.*(0.23-crown));
        if(i>2)wood=min(wood,leafMass+4.);
        float face=sat1(-sign(p.x)*u/r);
        vec3 bark=vec3(0.018,0.023,0.025)*(0.62+0.7*rough);
        if(i<3){
            float split=fbm(vec2(u*0.065+rough*0.7,p.y*0.013+id),4);
            float grain=fbm(vec2(u*0.29+split,p.y*0.04),3);
            float moss=smoothstep(-0.2,0.31,split+rough-h*0.007);
            bark=mix(bark,vec3(0.078,0.098,0.023),moss);
            bark+=vec3(0.2,0.094,0.032)*sq(face)*max(0.,0.63+split+grain)*smoothstep(-11.,30.,h);
            bark*=max(0.13,0.81+0.6*split+0.38*grain);
        }
        c=mix(c,bark,smoothstep(-blur,blur,-wood));
        float soil=58.+6.*z+39.*sin(0.009*p.x+z*1.7)+28.*rough;
        vec3 humus=vec3(0.045,0.041,0.015)*max(0.,0.7+rough);
        c=mix(c,humus,smoothstep(-blur,blur,soil-p.y));
        c=mist(p,c,z,i==1?0.32:1.);
    }
    return c;
}
vec3 floorBed(vec2 p,vec3 bg){
    float rough=fbm(p*vec2(0.016,0.038),5);
    float rise=0.00009*p.x*p.x+11.*rough;
    float y=p.y-rise;
    float horizon=133.+17.*sin(p.x*0.013)+8.*rough;
    vec2 q=vec2(p.x,p.y*2.8+14.*rough);
    float soil=fbm(q*0.056,4);
    float fleck=gradientNoise(q*0.42);
    float light=smoothstep(-0.27,0.4,fbm(q*0.006,4)+0.27*rough);
    vec3 mulch=mix(vec3(0.055,0.021,0.007),vec3(0.098,0.104,0.022),smoothstep(-0.1,0.26,rough+soil*0.31));
    mulch*=max(0.1,0.63+0.74*soil+0.43*fleck);
    for(int j=0;j<3;j++){
        vec2 uv=q/(14.+8.*float(j))+float(j)*9.37;
        vec2 id=floor(uv);
        vec2 rnd=hash22(id+19.);
        vec2 v=turn(rnd.y*6.28)*(fract(uv)-0.31-0.38*(rnd-0.5)-0.17);
        float d=length(v*vec2(0.56,1.68))-0.12*rnd.x-0.036;
        vec3 litter=mix(vec3(0.07,0.021,0.008),vec3(0.43,0.209,0.061),rnd.y);
        litter*=0.51+0.22*sign(v.y)+0.32*fleck;
        mulch=mix(mulch,litter,1.-smoothstep(-0.057,0.052,d));
    }
    mulch*=vec3(0.26,0.36,0.49)+vec3(1.38,0.79,0.38)*light;
    mulch+=vec3(0.009,0.012,0.014)*smoothstep(4.,90.,y);
    mulch+=vec3(0.43,0.38,0.21)*pow(sat1(fleck*1.26+0.05),9.)*light;
    return mix(bg,mulch,smoothstep(-4.,5.,horizon-y));
}
// Local rows of irregular bracken, flowering grasses and short sedges.
vec3 undergrowth(vec2 p,vec3 bg,float row){
    float width=89.+row*11.;
    float id=floor(p.x/width);
    for(int i=-1;i<=1;i++){
        float tile=id+float(i);
        vec2 rnd=hash22(vec2(tile,row+19.));
        float x=(tile+0.18+0.64*rnd.y)*width;
        float base=86.+x*x*0.00012+9.*sin(0.016*x+row)+8.*rnd.y;
        if(row==1.) base=-55.+0.00025*x*x+17.*sin(x*0.04);
        if(row==2.) base=13.+x*x*0.00024+13.*cos(x*0.011);
        float scale=(0.33+0.68*rnd.x)*(row==1.?1.15:1.);
        if(abs(x)<171.) scale*=0.62;
        vec2 v=(p-vec2(x,base))/scale;
        if(abs(v.x)>91. || v.y< -1. || v.y>113.)continue;
        float sun=smoothstep(-0.4,0.6,fbm(p*0.016,3)+0.35*rnd.y);
        for(int j=0;j<10;j++){
            vec2 k=hash22(vec2(float(j)+tile*21.,row+1.));
            float tilt=(float(j)-4.6)*0.271+0.59*(k.y-0.5);
            float len=28.+k.x*62.;
            vec2 t=turn(tilt+0.031*sin(timeAngle+x*0.1)*v.y*0.012)*v;
            float u=t.y/len;
            if(u<=0. || u>=1.) continue;
            t.x-=tilt*len*u*u*0.25;
            float d=abs(t.x)-0.84*(1.-u);
            float fold=0.52;
            if(k.x>0.49 && u>0.15 && rnd.y>0.23){
                float side=sign(t.x);
                float frond=t.y-abs(t.x)*(0.31+0.53*u)-side*0.97;
                float l=floor(frond/4.8);
                vec2 rand=hash22(vec2(l,tile+float(j)*77.));
                float span=sin(PI*u)*(2.5+10.*rand.x);
                float y=mod(frond,4.8)-2.4+0.65*sin(t.x*0.71);
                float w=1.63*(1.-sat1(abs(t.x)/max(span,0.1)))+0.33*rand.y;
                d=min(d,max(abs(t.x)-span,abs(y)-w));
                fold=0.68-0.33*sign(y);
            }
            vec3 green=mix(vec3(0.054,0.063,0.014),vec3(0.27,0.123,0.024),k.y*k.y);
            vec3 leaf=green*(0.09+u*fold*(0.51+1.19*sun))*(0.59+0.64*k.x);
            if(row==0.)leaf+=vec3(0.011,0.015,0.013);
            bg=mix(bg,leaf,1.-smoothstep(-1.1,1.2+abs(row-2.)*0.3,d*scale));
        }
    }
    return bg;
}
// Grass at several depths softens the edge of the bank.
vec3 sedges(vec2 p,vec3 bg){
    for(int j=0;j<6;j++){
        float row=float(j);
        float v=p.x+13.7*row;
        float cell=floor(v/16.);
        vec2 rnd=hash22(vec2(cell,row));
        float base=109.-row*19.+p.x*p.x*0.0001+14.*sin(p.x*0.016+row*4.)+18.*rnd.x;
        float h=p.y-base;
        if(h<0. || h>48.)continue;
        float tuft=fbm(vec2(p.x*0.019,row*31.),3);
        float size=(7.+16.*rnd.y)*(0.74+tuft);
        if(rnd.y<0.35 || (row>1. && abs(p.x)<150.)) continue;
        for(int i=0;i<7;i++){
            vec2 r=hash22(vec2(cell+float(i)*71.,row*97.));
            float t=h/max(1.,size*(0.48+0.76*r.x));
            float blade=mod(v,16.)-8.-(rnd.x-0.5)*3.-(r.y-0.5)*(3.+11.*t);
            float d=max(abs(blade)-0.57*(1.-t),h-size);
            vec3 grass=mix(vec3(0.042,0.04,0.009),vec3(0.117,0.097,0.021),rnd.x)*sat1(0.21+t*0.72);
            bg=mix(bg,grass,0.71*(1.-smoothstep(-0.72,0.94,d))*(1.-smoothstep(0.75,1.,t)));
        }
    }
    return bg;
}
vec3 deadwood(vec2 p,vec3 bg){
    vec2 q=turn(0.26)*(p-vec2(-256.,53.));
    float r=20.+3.*sin(q.x*0.035);
    float coarse=fbm(q*vec2(0.027,0.14),4);
    float detail=fbm(q*vec2(0.12,0.44),3);
    float top=q.y-r-7.*coarse-3.*detail;
    float edge=max(q.x-4.*coarse,max(top,-q.y-r+3.*coarse));
    edge=min(edge,stroke(q,vec2(-68.,9.),vec2(-98.,49.),9.,2.8)+1.2*detail);
    edge=min(edge,stroke(q,vec2(-124.,8.),vec2(-151.,35.),5.,1.4)+1.4*detail);
    vec3 wood=vec3(0.068,0.029,0.011)*(0.67+coarse+0.54*detail);
    vec3 moss=vec3(0.15,0.172,0.032)*(0.78+coarse+0.78*detail);
    wood=mix(wood,moss,smoothstep(8.,22.,q.y+9.*coarse)*(1.-smoothstep(19.,24.,q.y))*(1.-smoothstep(-19.,-1.,q.x)*0.38));
    wood+=vec3(0.12,0.15,0.069)*smoothstep(0.54,0.84,detail)*smoothstep(1.,18.,q.y);
    float ring=length((q+vec2(1.,0.))*vec2(2.18,1.))+coarse;
    wood=mix(wood,vec3(0.12,0.056,0.028)*(0.76+0.16*sin(ring*2.)+detail),alpha(ring-r+1.));
    edge=min(edge,ring-r);
    wood*=0.42+0.72*smoothstep(-15.,17.,q.y);
    float soilLine=p.y-17.-0.00021*p.x*p.x+4.*detail+4.*coarse;
    float contact=exp(-sq((q.y+r)/10.))*smoothstep(-19.,0.,-q.x);
    bg*=1.-0.86*contact;
    wood*=0.35+0.65*smoothstep(-3.,13.,soilLine);
    return mix(bg,wood,alpha(edge)*smoothstep(-5.,1.,soilLine));
}
// Width and meander are functions of projected distance from the far bank.
vec2 channel(float y){
    float t=sat1((123.-y)/282.);
    float x=-107.+146.*t+(38.+105.*t)*sin(11.3*t-0.94);
    return vec2(x,9.+302.*pow(t,1.26));
}
float bank(vec2 p){
    vec2 c=channel(p.y);
    return abs(p.x-c.x)-c.y+fbm(p*vec2(0.019,0.061),4)*19.;
}
vec3 brook(vec2 p,vec3 ground){
    float d=bank(p);
    if(p.y>124. || d>8.)return ground;
    float t=sat1((123.-p.y)/282.);
    vec2 uv=p*vec2(0.045,0.39)/(0.52+t);
    float phase=timeAngle;
    float eddy=fbm(uv*0.27+vec2(cos(phase),sin(phase))*0.32,3);
    float slope=0.56*sin(uv.y+eddy*5.+phase*2.)+0.36*sin(uv.y*1.79+uv.x+eddy*6.+phase*3.);
    slope+=0.53*gradientNoise(uv+vec2(0.3*sin(phase),0.52*cos(phase)));
    vec2 mirror=vec2(p.x+(8.+24.*t)*eddy,122.+t*261.+(13.+43.*t)*slope);
    vec3 reflected=grove(mirror);
    float fresnel=0.17+0.54*pow(1.-0.71*t,5.);
    vec3 bed=vec3(0.012,0.036,0.032)*(0.7+0.61*eddy);
    vec3 water=mix(bed,reflected,fresnel);
    float trail=exp(-sq((p.x+104.+slope*21.+eddy*56.)/(46.+t*112.)));
    water+=vec3(2.8,1.56,0.57)*trail*smoothstep(0.43,1.1,slope+0.24*eddy);
    water*=0.22+0.78*smoothstep(0.,22.+40.*t,-d);
    water+=vec3(0.62,0.76,0.84)*smoothstep(0.86,1.19,slope)*(0.12+0.88*trail);
    ground*=0.46+0.54*smoothstep(0.,8.,d);
    return mix(ground,water,(1.-smoothstep(-1.,1.,d))*smoothstep(0.,0.065,t));
}
// Rounded, partly submerged rock with a damp lichen cap and a dark waterline.
vec3 stone(vec2 p,vec3 bg,vec2 pos,float size,float seed){
    vec2 q=(p-pos)/size;
    if(abs(q.x)>1.65 || abs(q.y)>1.3)return bg;
    float wet=fbm(p*0.22+seed,3);
    float lump=fbm(q*1.9+seed,4);
    q.x+=0.17*q.y;
    q.y*=1.78+0.46*sin(seed);
    float edge=pow(pow(abs(q.x),2.44)+pow(abs(q.y),2.44),1./2.44)+0.28*lump+0.049*wet-1.;
    float base=q.y+0.16+0.06*wet;
    bg*=1.-0.76*exp(-sq(q.x*0.92)-sq((q.y+0.13)*3.));
    if(base<0.){
        float wake=sin(0.57*p.y+timeAngle*2.+lump*4.);
        float mirror=exp(-sq(q.x*1.34)-sq(base*1.6));
        bg*=1.-(0.64+0.21*wake)*mirror;
        bg+=vec3(0.16,0.125,0.069)*exp(-sq((base+0.075)*27.))*smoothstep(0.01,0.77,wake)*mirror;
        return bg;
    }
    vec3 n=normalize(vec3(q+0.23*vec2(lump,wet),sqrt(max(0.,1.-dot(q,q)))+0.04));
    float diffuse=max(0.,dot(n,normalize(vec3(-0.64,0.83,0.23))));
    float moss=smoothstep(0.52,0.87,q.y+0.65*lump+0.21*wet+0.29*sin(seed*5.));
    vec3 albedo=mix(vec3(0.059,0.052,0.043),vec3(0.079,0.099,0.019),moss);
    vec3 c=albedo*(0.78+0.46*lump+0.55*wet)*(vec3(0.21,0.31,0.4)+vec3(1.47,0.97,0.41)*diffuse);
    c+=vec3(0.21,0.185,0.145)*pow(max(0.,dot(n,normalize(vec3(-0.41,0.52,0.73)))),34.)*(1.-moss);
    c*=smoothstep(0.,0.28,base)*0.77+0.23;
    return mix(bg,c,alpha(edge*size));
}
vec3 roots(vec2 p,vec3 bg){
    float side=sign(p.x);
    vec2 q=vec2(abs(p.x)-410.,p.y-87.);
    if(abs(q.x)>210. || abs(q.y)>115.)return bg;
    for(int i=0;i<5;i++){
        float f=float(i);
        float u=sat1((q.x+175.)/200.);
        float y=q.y+63.-f*12.-84.*u*u+12.*sin(5.*u+side+f*3.);
        float g=fbm(vec2(p.x*0.042,y*0.21),4);
        float r=2.+u*(10.+f*1.9);
        float d=abs(y)-r+2.8*g;
        float mask=smoothstep(0.05,0.4,u)*(1.-smoothstep(0.55,0.85,u));
        vec3 c=mix(vec3(0.045,0.02,0.009),vec3(0.052,0.068,0.017),smoothstep(0.16,0.96,y/r+g));
        c*=max(0.11,0.48+0.5*y/r+g);
        bg*=1.-mask*0.72*exp(-sq((y+r)*0.14));
        bg=mix(bg,c,mask*alpha(d));
    }
    return bg;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    pixel=578./iResolution.y;
    timeAngle=2.*PI*fract(iTime/3.);
    vec2 p=(fragCoord-0.5*iResolution.xy)*pixel+vec2(-24.,135.);
    vec3 col=floorBed(p,grove(p));
    col=roots(p,col);
    col=sedges(p,col);
    col=undergrowth(p,col,0.);
    col=deadwood(p,col);
    col=undergrowth(p,col,2.);
    col=brook(p,col);
    for(int i=0;i<42;i++){
        float f=float(i);
        vec2 k=hash22(vec2(f,8.2));
        float y=111.-f*6.74+9.*(k.x-0.5);
        vec2 c=channel(y);
        float x=c.x+sign(k.x-0.5)*c.y*(0.66+0.77*k.y);
        col=stone(p,col,vec2(x,y),(5.+f*0.9)*(0.28+0.9*fract(k.x*7.)),f);
    }
    col=stone(p,col,vec2(-83.,-46.),39.,37.);
    col=stone(p,col,vec2(-47.,-54.),17.,32.);
    col=stone(p,col,vec2(149.,-112.),51.,11.);
    col=stone(p,col,vec2(-306.,-134.),81.,43.);
    if(bank(p)>10.)col=undergrowth(p,col,1.);
    float veil=smoothstep(-60.,138.,p.y)*(1.-smoothstep(150.,231.,p.y));
    col=mist(p,col,1.6,veil*0.65);
    col*=1.47*exp(-0.69*dot((p-vec2(-47,130))/510.,(p-vec2(-47,130))/510.));
    fragColor=vec4(linearToSrgb(tonemapAgX(max(vec3(0),col)))+ditherTPDF(fragCoord,0),1.);
}
