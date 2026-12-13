// Ocellus | reflected-light microscopy
// @render time=1.2
#define DEBUG_MODE 0
#define SAMPLES 24
const float cycle = 6.28318530718;
const float field = 9.6;
float gauss(float x){return exp(-x*x);}

// Curved vein and the fold of membrane on its right bank
float bank(float y){return -5.4+.055*y+.67*sin(.28*y+.6);}
vec3 wing(vec2 uv,float t,float fp){
    float rock=sin(t-.5);
    vec2 p=mat2(.89,.456,-.456,.89)*uv*field;
    p/=1.+.017*p.y;
    p.y*=1.09+.05*rock;
    p.x+=.22*rock+.003*p.y*p.y;
    float wave=sin(t+.16*p.x+.09*p.y);
    p.y+=.32*wave;
    float vein=p.x-bank(p.y);
    vec2 natural=p;
    float slope=.44*sin(p.x*.32+.13*p.y)+.25*cos(.42*p.y)+.78*vein*gauss(vein*.76);
    float tilt=.56*rock+.23*wave+slope;
    // Bend the files of scales as they grow across the membrane.
    p.x+=.62*sin(.34*p.y+.13*p.x)+.24*sin(.47*p.x-.23*p.y);
    p.y+=1.03*sin(.29*p.x)+.28*cos(.61*p.x+.32*p.y);
    float lamp=.38+1.34*gauss(.071*(p.x+2.)-.046*p.y+.38*cos(t));
    vec3 col=vec3(.003,.002,.004);
    for(int j=0;j<3;j++){
        float row=floor(p.y)-float(j);
        float shift=.5*mod(row,2.)+.28*sin(row*7.);
        // A cover scale and a recessed ground scale share each follicle pair.
        for(int k=0;k<2;k++){
            float origin=shift+.48*float(k);
            for(int i=-1;i<=1;i++){
                vec3 cell=vec3(floor(p.x-origin+.5)+float(i),row,k);
                float a=hash13(cell);
                float b=hash13(cell+vec3(0,0,11));
                float c=hash13(cell+vec3(0,0,23));
                float e=hash13(cell+vec3(0,0,38));
                vec2 q=p-cell.xy-vec2(origin,0.);
                q.x+=(a-.5)*.31*q.y+.045*sin(3.*q.y+b*6.);
                float h=q.y/(1.91+.49*c+.29*float(k));
                float w=(.37+.135*b)*(.66+.34*sin(2.22*h));
                float x=q.x/w;
                if(abs(x)>1.85)continue;
                float flute=(x*(3.1+floor(3.*a))+b)*3.14159;
                float nick=.15*gauss((x-.7+1.4*a)*12.)*step(.82,e);
                float tip=(h-1.)*2.3+.23*x*x+.06*cos(flute)+.022*sin(52.*x+7.*e)+nick;
                float side=abs(q.x)-w+.006*sin(31.*q.y+a*41.);
                float d=max(side,tip*.65);
                float shade=max(side+.027,tip*.62-.13);
                if(h<.22)continue;
                col*=1.-.84*exp(-max(0.,shade)*14.)*smoothstep(.22,.39,h)*(1.-smoothstep(2.86,3.,q.y));
                if(d>0.||h<.35)continue;

                vec2 v=cell.xy+vec2(origin,1.6)-vec2(3.2,2.1);
                float r=length(vec2(.86*v.x-.12*v.y,1.04*v.y))+.52*(e-.5)+.19*sin(v.x*1.3);
                float gold=smoothstep(3.35,4.24,r)*(1.-smoothstep(5.1,5.68,r));
                float pearl=1.-smoothstep(.91,1.62,length(v+vec2(.52,-.42))+.48*(b-.5));
                float blue=smoothstep(5.96,6.95,r);
                float normal=.53*x+.75*(a-.5)+tilt+.13*cos(flute)+.36*(h-.75);
                float flash=gauss((normal-.23)*3.4);
                float hue=.5+.5*sin(2.87*normal+2.*b+.25*p.y);
                vec3 pigment=vec3(.018,.009,.015);
                pigment=mix(pigment,vec3(.81,.68,.46),pearl);
                pigment=mix(pigment,mix(vec3(.69,.127,.012),vec3(.99,.57,.095),c*c),gold);
                vec3 iridescent=mix(vec3(.011,.068,.42),vec3(.009,.47,.39),hue);
                pigment=mix(pigment,iridescent*(.31+1.58*gauss(normal*1.47)),blue);
                // Longitudinal lamellae and the shorter ties between them
                float rib=x*(5.+floor(3.*c))+.085*sin(flute)+.035*sin(19.*h+e);
                float ridge=cos(cycle*rib)*(1.-smoothstep(.29,.88,fp*6./w));
                float tie=cos(cycle*(q.y*13.+.09*ridge+.15*sin(x*23.)));
                tie*=1.-smoothstep(.42,.92,13.*fp);
                float textureLight=(.77+.38*ridge+.08*tie)*(1.-.14*cos(flute));
                float lip=exp(37.*d);
                vec3 shine=vec3(.69,.87,1.)*(.009+.23*flash)*(.37+.63*e);
                col=(pigment*(.43+.7*e)+shine)*textureLight*(1.-.51*x*x);
                col+=lip*(.07*pigment+shine*.52);
                col*=mix(.38,1.,float(k))*(.58+.42*smoothstep(.46,.94,h));
                if(DEBUG_MODE==3)col=vec3(a,b,c);
            }
        }
    }
    // Raised costal branch, with a shadow cast to the right.
    float y=natural.y;
    float width=.25+.044*cos(.59*y)+.013*sin(4.4*y);
    float u=vein/width;
    col*=1.-.82*gauss((vein-.21)*1.28);
    if(abs(u)<1.){
        float stria=.5+.5*sin(32.*u+.41*sin(4.*y));
        float n=u+.047*stria+.12*tilt;
        vec3 cuticle=vec3(.031,.017,.011)*(.7+.3*stria)*(1.-u*u);
        cuticle+=vec3(.23,.24,.23)*gauss(6.*(n+.48))*(.34+.66*stria);
        cuticle+=vec3(.04,.053,.06)*gauss(11.*(n-.82));
        col=cuticle;
    }
    // Fine tapered setae. Each root casts a displaced contact shadow.
    if(abs(vein)<1.55){
        for(int j=0;j<11;j++){
            float index=floor(y*6.)-float(j);
            float signX=mod(index,2.)*2.-1.;
            float seed=hash13(vec3(index,4,61));
            float gain=hash13(vec3(index,-5,62));
            float v=(y-index/6.)/(.65+.94*seed);
            if(v>=1.)continue;
            float center=signX*(.10+.082*gain+v*(.19+.77*gain)-.19*v*v)+.054*sin(5.*v+seed*6.)
                         +.068*v*v*sin(t-.19*index-.91*v);
            float delta=vein-center;
            float radius=(.031+.026*gain)*(1.-v*v);
            col*=1.-.7*gauss((delta-.049-.12*v)/(.05+.11*v))*(1.-v);
            if(abs(delta)<radius+.4*fp){
                float f=delta/max(radius,.0001);
                vec3 seta=(vec3(.047,.027,.014)+vec3(.41,.33,.23)*gauss((f+.4)*3.))*(.21+gain)*(.55+v);
                float cover=1.-smoothstep(radius-.4*fp,radius+.4*fp,abs(delta));
                col=mix(col,seta,cover*min(1.,radius/fp*2.));
            }
        }
    }
    col*=lamp;
    return col;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 sum=vec3(0.);
    float phase=cycle*fract(iTime/3.);
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float fp=2.*field/iResolution.y;
    float focus=uv.y+.27*uv.x-.14;
    float blur=.006*focus*focus/(1.+.69*focus*focus);
    for(int i=0;i<SAMPLES;i++){
        float a=2.39996323*float(i);
        vec2 disc=vec2(cos(a),sin(a))*sqrt((float(i)+.5)/float(SAMPLES));
        vec3 light=wing(uv+disc*(blur+1.05/iResolution.y),phase,fp+.85*blur*field);
        sum+=tonemapACES(light*1.56*exp(-.24*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(sum/float(SAMPLES)),1.);
}
