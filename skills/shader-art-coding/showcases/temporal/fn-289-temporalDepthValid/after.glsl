// Carillon | single-pass analytic macro
// @render time=0.25
#define DEBUG_MODE 0 // 1 ungated history | 5 rejected history
#define AA 2
float archB(float x){return .818-.292*(x-.14)*(x-.14)+.028*sin(x*4.);}
vec3 glade(vec2 p){
    vec2 q=p+vec2(1.15,-.72);
    float s=valueNoise(p*2.7)+.43*valueNoise(p*5.6)+.10*valueNoise(p*11.);
    float sun=exp(-dot(q,q)*1.34);
    vec3 c=vec3(.003,.019,.016)*(.4+2.*s*s)+sun*vec3(.96,.71,.31)*s*s;
    for(int i=0;i<28;i++){
        vec2 h=hash22(vec2(float(i),83.));
        vec2 f=p-(h-.5)*vec2(4.,2.4);
        float d=dot(f,f)/(.009+.094*hash12(h*87.));
        c+=(vec3(.015,.069,.054)*h.y+sun*vec3(.96,.84,.5))*(1.-smoothstep(.13,1.6,d));
    }
    return c;
}
vec4 garden(vec2 p,float t){
    vec4 hit=vec4(glade(p),-1.);
    for(int l=0;l<3;l++){
        float k=float(l);
        float leaf=p.y+.7+.21*k-(l==1?-.42:.48)*p.x-.12*p.x*p.x+.04*sin(3.*p.x+k);
        float rib=valueNoise(vec2(leaf*19.,k));
        vec3 blade=mix(vec3(.003,.017,.011),vec3(.116,.196,.048),smoothstep(-.77,.25,leaf));
        blade*=.36+.14*rib+.17*sin(leaf*8.+k)+.13*valueNoise(p*5.);
        blade+=vec3(.072,.124,.03)*exp(-abs(.18-leaf)*14.);
        hit.rgb=mix(hit.rgb,blade,1.-smoothstep(.071,.289,leaf));
        if(leaf<.18)hit.a=8.-k;
    }
    float x=p.x-.047*sin(t)*(p.y+1.);
    float y=p.y-archB(x);
    float w=.028-.012*x;
    if(abs(y)<w && x<1.38){
        float v=y/w;
        float grain=valueNoise(vec2(24.*x,6.*v));
        hit=vec4(vec3(.16,.28,.027)*(.6+.53*v+.13*grain+.09*sin(v*15.+grain))+
                 vec3(1.9,1.5,.48)*pow(max(0.,v),5.)*exp(-x-1.2),3.2);
    }
    // Attachment, radius, hanging length, lateral offset. Far to near.
    const vec4 stems[7]=vec4[7](
       vec4(1.37,.094,.105,.042),vec4(1.16,.122,.255,.038),
       vec4(.89,.174,.204,.035),vec4(.46,.226,.568,.032),
       vec4(.035,.258,.217,-.045),vec4(-1.026,.321,.405,-.113),
       vec4(-.525,.37,.616,.103));
    const float tilt[7]=float[7](.74,-.13,.47,-.25,.24,-.27,.31);
    const float aperture[7]=float[7](0.,0.,.044,.205,.081,.13,.362);
    for(int i=0;i<7;i++){
        float j=float(i);
        float a=stems[i].x,r=stems[i].y,len=stems[i].z;
        float bend=stems[i].w/len+.081*sin(t+.91*j);
        vec2 q=vec2(x-a,archB(a)-p.y);
        float u=clamp(q.y/len,0.,1.);
        float dx=q.x-len*(bend*u*u+(.27*cos(j*2.4)-.17)*u*(1.-u));
        if(i==0 && u>.88)dx+=(u-.88)*.11;
        float b=dx/((.007+.014*r)+(i<2?.009:.028)*pow(u,9.)+.012*pow(1.-u,9.));
        float depth=3.06-.083*j;
        if(abs(b)<1. && q.y>=-.009 && q.y<len+.025)
            hit=vec4(vec3(.147,.254,.025)*(.66-.5*b+.094*sin(9.*b)+1.7*pow(max(-b,0.),5.))*(1.-.56*pow(u,8.)),depth);
        q-=vec2(len*bend,len);
        float ang=tilt[i]+.088*cos(t+.49*j);
        q=mat2(cos(ang),-sin(ang),sin(ang),cos(ang))*q/r;
        if(abs(q.x)>1.15||q.y<0.||q.y>2.48)continue;
        bool bud=i<2;
        float h=q.y;
        float v=(h-.95)/.954;
        float belly=sqrt(max(.0001,1.-v*v));
        float waist=smoothstep(.89,1.62,h);
        float rad=mix(belly,.696,waist)+.143*smoothstep(1.52,1.94,h);
        if(bud)rad=.865*sqrt(max(0.,1.-v*v));
        float phi=asin(clamp(q.x/max(.839,rad),-1.,1.));
        float phase=6.*phi+j*2.4+.14*sin(h*4.+j);
        float flute=cos(phase);
        float rim=sqrt(max(0.,1.-q.x*q.x/.704));
        float opening=aperture[i];
        float hem=bud?2.:1.941+(.098*flute-opening)*rim;
        float back=1.941+(.088*cos(6.*phi-j*2.4)+opening)*rim;
        if(!bud && h>hem && h<back && abs(q.x)<rad){
            float edge=smoothstep(.0,.53,h-hem);
            vec3 inside=mix(vec3(.036,.029,.008),vec3(.55,.42,.13),edge)*(.94-.46*q.x);
            inside+=vec3(.84,.73,.42)*exp(-abs(h-back)*31.);
            for(int k=-2;k<=2;k++){
                float id=float(k);
                vec2 f=q-vec2(id*.181,1.855+.092*cos(j+id*2.));
                f.x-=.17*id*f.y;
                float g=length(vec2(abs(f.x)-.021,f.y*.31));
                if(abs(f.x)<.015 && f.y<0.)inside+=vec3(.27,.21,.09);
                inside*=1.-.53*exp(-133.*g*g);
                if(g<.034)inside=vec3(.68,.322,.034)*(.56-.32*f.x/.055+.28*edge+.48*valueNoise(f*95.));
            }
            hit=vec4(inside,depth+.05);
        }
        if(abs(q.x)>=rad||h>hem)continue;
        float z=sqrt(max(.0,rad*rad-q.x*q.x));
        vec2 uv=vec2(phi+.028*sin(4.*h+phi*2.),h)+j*7.;
        float vein=valueNoise(uv*vec2(59.,4.));
        float cell=valueNoise(uv*125.);
        float stria=.48*vein+.32*cell+.20*valueNoise(uv*vec2(23.,2.));
        float curl=bud?0.:smoothstep(1.51,1.97,h);
        vec3 N=normalize(vec3(q.x+(.12+.15*curl)*sin(phase)*z+.026*(vein-.5),
                    mix(v,.46,bud?0.:waist)-1.13*curl-.34*exp(-abs(h-hem)*22.),z));
        vec3 L=normalize(vec3(-.86,-.55,-.52));
        float light=dot(N,L)+.16*sin(j*4.2);
        float trans=pow(max(0.,.5+.5*light),2.3);
        float thin=exp(-4.*z)+exp(-abs(h-hem)*20.);
        vec3 c=vec3(.087,.112,.11)*(.83+.45*z)+vec3(5.35,4.17,2.65)*trans;
        c+=vec3(1.85,1.37,.66)*thin*(.38+trans*2.);
        c+=vec3(.81,.65,.39)*curl*(.71+.27*flute);
        c*=.84+.105*flute+.49*(stria-.5);
        c+=vec3(.28,.38,.44)*pow(max(0.,N.x),4.)*z;
        c*=1.-.34*exp(-8.*h);
        c*=1.-.24*smoothstep(.25,1.,q.x);
        c+=vec3(1.,.88,.7)*pow(max(0.,dot(N,normalize(vec3(-.72,-.56,.63)))),34.)*(.39+.64*cell);
        // The green attachment shades the crown, strongest beneath each rib.
        float cap=(bud?.36:.091)+.058*flute+.014*(vein-.5);
        c*=mix(vec3(.29,.46,.041),vec3(1.),smoothstep(.0,.22+cap,h));
        c*=1.-.29*exp(-abs(h-cap)*39.);
        c+=vec3(.36,.32,.17)*exp(-abs(h-cap+.017)*85.)*trans;
        c+=vec3(.11,.097,.061)*pow(.5+.5*flute,12.)*(.3+trans);
        c*=1.-.21*smoothstep(.98,1.52,h)*(1.-curl);
        // Dew lenses on the waxy cuticle. Small satellites cling near a larger bead.
        float raised=0.;
        float thread=valueNoise(vec2(uv.x*87.+.93*sin(h*5.+phi),uv.y*3.));
        c*=.89+.24*thread;
        if(bud)c*=mix(vec3(.38,.58,.086),vec3(.87,.92,.63),smoothstep(.12,1.48,h));
        if(i==5)c*=.33+.67*smoothstep(-.84,.12,-q.x+.24-.23*h);
        if(i==4)c*=.51+.49*smoothstep(-.42,.57,q.x-q.y*.25);
        if(i==2)c*=.46+.54*smoothstep(-.61,.41,q.x);
        if(i==3)c*=.69+.31*smoothstep(-.8,.44,q.x);
        for(int k=0;k<6;k++){
            vec2 seed=hash22(vec2(float(k)+7.,j+17.));
            vec2 center=vec2(.52,.91)+vec2(-.94,-.61)*seed;
            if(k==0)center=vec2(.03,1.12);
            center.x-=.34*sin(j*1.8);
            center.y+=.17*sin(j*4.);
            float radius=(k==0?(i==4?.047:.126):.014+.041*seed.x)*(.61+.41*cos(j*3.1));
            vec2 f=(q-center)/radius;
            f.x*=1.08;
            f.y-=.04*sin(t+j)*f.x;
            float d=dot(f,f);
            if(d>5.)continue;
            vec2 sh=f-vec2(.46,.49);
            c*=1.-.46*exp(-1.25*dot(sh,sh));
            if(d<1.){
                float height=sqrt(1.-d);
                vec3 lens=vec3(f,height);
                float focus=exp(-8.*dot(f-vec2(.38,.48),f-vec2(.38,.48)));
                float sky=pow(max(0.,dot(lens,normalize(vec3(-.46,-.63,.56)))),55.);
                float sun=pow(max(0.,dot(lens,normalize(vec3(-.46-.23*ang,-.42,.79)))),152.);
                vec3 refracted=refract(vec3(0.,0.,-1.),lens,.75);
                c*=.72+.39*valueNoise((uv+refracted.xy*radius)*vec2(59.,4.));
                c=c*(.34+.39*height+2.6*focus)+vec3(.68,.83,.94)*(.33*d*d+2.5*sky)+vec3(9.,8.,6.)*sun;
                raised=height*radius;
            }
        }
        hit=vec4(c,depth-r*(z+raised));
    }
    return hit;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 sum=vec3(0.);
    float t=6.283185307*iTime/3.;
    for(int m=0;m<AA;m++)for(int n=0;n<AA;n++){
        vec2 p=(2.*(fragCoord+(vec2(m,n)+.5)/float(AA)-.5)-iResolution.xy)/iResolution.y;
        // Fixed camera, zero motion vectors. Previous jitter is in pixel units.
        vec4 now=garden(p,t),old=garden(p+vec2(.48,-.35)/iResolution.y,t-6.283185307/180.);
        // Expected depth for the fixed ray is current view Z.
        bool valid=temporalDepthValid(now.a,old.a,.003,.003);
        vec3 c=mix(now.rgb,old.rgb,(valid||DEBUG_MODE==1)?.38:0.);
        if(DEBUG_MODE==5)c=valid?c*.12:vec3(4.,.08,.01);
        sum+=tonemapAgX(c*1.45);
    }
    fragColor=vec4(linearToSrgb(sum/float(AA*AA))+ditherTPDF(fragCoord,0),1.);
}
