// Night crossing | orbital civil twilight. Units are km.
// @render time=1.2
const float altitude = 420.0;
const float focal = 2.65;
const float roll = 0.235;
const float powerSun = 20.0;
const float radius = 6360.0;

mat2 spin(float a) {
    return mat2(cos(a),sin(a),-sin(a),cos(a));
}
float weather(vec2 p, float pixel) {
    float n=0.0, gain=0.53;
    for(int j=0;j<9;j++) {
        n+=gain*(valueNoise(p)-0.5)*(1.0-smoothstep(0.32,1.25,pixel));
        gain*=0.56;
        p=mat2(1.63,1.23,-1.23,1.63)*p+13.7;
        pixel*=2.04;
    }
    return n;
}
// Tangential advection winds a broken front around the clear eye.
const vec2 eye=vec2(-196.,690.);
float vapor(vec2 p, float px) {
    vec2 q=p-eye;
    float r=length(q);
    q=spin(4.7*exp(-r/192.))*q;
    vec2 warp=vec2(weather(q/83.,px/83.),weather(q/98.+31.,px/98.));
    q+=warp*52.;
    float w=weather(q/105.+9.,px/105.);
    float curl=weather(q*vec2(.008,.024),px*.019);
    float bands=.105*cos(q.y*.105+warp.x*3.+q.x*.024);
    float front=mix(curl*.53-.079,.415+bands+curl*.48,exp(-r*r/37600.));
    float eyeWall=.235*exp(-abs(r-38.)/13.);
    return smoothstep(0.,.52,w*.94+front+eyeWall)*smoothstep(14.,29.,r+warp.y*9.);
}
// Roads follow branching contours at several scales. Integrate unresolved lights into haze.
vec3 network(vec2 p,float px) {
    float field=weather(p/420.+1.,px/420.);
    field=min(field,(length(p-eye)-135.)*.003+weather(p/87.+3.,px/87.)*.41);
    float land=smoothstep(-.009,.009,field);
    float towns=weather(p/67.,px/67.);
    float cities=land*exp(-abs(field)*8.)*smoothstep(-.058,.29,towns);
    vec3 col=mix(vec3(.002,.012,.024),vec3(.003,.006,.012),land);
    float roads=0.;
    vec2 q=p*.032;
    for(int j=0;j<3;j++){
        float v=abs(valueNoise(q)-.5);
        float width=.014+px*(.018+.013*float(j));
        roads+=exp(-v/width)*.024/width;
        q=mat2(1.71,1.26,-1.26,1.71)*q+37.;
    }
    float lamps=valueNoise(spin(.65)*p*.54)*valueNoise(p*.33+11.);
    float nodes=smoothstep(.06,.31,weather(p/14.,px/14.));
    float lights=(.035+roads+nodes*1.4)*(.048+13.*lamps*lamps*lamps);
    lights=mix(lights,.18,smoothstep(1.7,5.,px));
    vec3 sodium=mix(vec3(1.,.27,.042),vec3(1.,.71,.37),smoothstep(.28,.8,lamps));
    return col+cities*(sodium*lights*2.12+vec3(.098,.022,.004));
}
float flash(float phase,float offset) {
    return pow(.5+.5*cos(phase-offset),90.)+.49*pow(.5+.5*cos(phase-offset-.42),180.);
}
vec3 surface(vec3 ro, vec3 rd, vec3 sun, float t, float pixel, float phase) {
    vec3 point=ro+t*rd;
    float elevation=dot(normalize(point),sun);
    float incidence=max(.025,-dot(normalize(point),rd));
    float px=t*pixel/sqrt(incidence);
    vec3 col=network(point.xz,px);
    // Back-to-front cloud slabs with separate source depths and lateral extinction.
    vec2 base=point.xz;
    vec2 top=(ro+rd*iSphere(ro,rd,vec3(0),radius+13.).x).xz;
    float dawn=smoothstep(-.17,.04,elevation);
    float strike=flash(phase,2.31);
    float second=flash(phase,5.3);
    for(int k=0;k<9;k++) {
        float h=(float(k)+.5)/9.;
        vec2 c=mix(base,top,h);
        float cover=vapor(c,px);
        if(cover<h-.22) continue;
        vec3 cell=vec3(c,13.*h);
        float lumps=valueNoise(cell*.21)+.55*valueNoise(cell*.51);
        float density=smoothstep(.01,.17,cover)*smoothstep(-.15,.16,cover-h+.24*(lumps-.78));
        float shadow=vapor(c+sun.xz*7.,px);
        float rim=smoothstep(-.18,.21,h-shadow);
        vec3 deck=mix(vec3(.006,.012,.027),vec3(.084,.162,.27),rim)*(.23+.77*h);
        deck+=vec3(.95,.26,.064)*dawn*(.12+rim)*h;
        float bolt=strike*exp(-length(cell-vec3(eye+vec2(-39.,-18.),5.))/21.)
                  +second*exp(-length(cell-vec3(eye+vec2(38.,48.),6.))/18.);
        deck+=vec3(.22,.45,1.)*bolt*4.;
        deck*=.58+.54*lumps;
        col=mix(col,deck,1.-exp(-density*.68/incidence));
    }
    // Thin outflow above the convective tops.
    vec2 outflow=top-eye;
    float dist=length(outflow);
    outflow=spin(3.8*exp(-dist/215.))*outflow;
    float silk=weather(outflow*vec2(.009,.046)+71.,px*.025);
    float veil=smoothstep(-.18,.26,silk)*smoothstep(17.,66.,dist)*exp(-dist*dist/62000.);
    col=mix(col,vec3(.058,.103,.18)*(1.+strike*exp(-dist/98.)),veil*.53);
    return col*exp(-vec3(.145,.167,.2)/incidence)
         + vec3(.002,.009,.027)*exp(-incidence*4.);
}
vec3 stars(vec2 p) {
    float b=hash12(p);
    vec2 d=fract(p)-.15-.7*hash22(p+31.);
    return vec3(.65,.8,1.)*exp(-dot(d,d)*360.)*pow(b,54.)*.23;
}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float phase=6.2831853*fract(iTime/3.);
    float pixel=2./(iResolution.y*focal);
    vec3 ro=vec3(0,radius+altitude,0);
    float dip=acos(radius/ro.y);
    vec3 rd=normalize(vec3(spin(roll)*uv,focal));
    rd.zy=spin(-dip-.075)*rd.zy;
    float a=-dip+.009-.017*cos(phase);
    float az=.245+.026*sin(phase);
    vec3 sun=vec3(sin(az)*cos(a),sin(a),cos(az)*cos(a));
    vec3 air=atmosphereSky(rd,sun,altitude,powerSun);
    float t=iSphere(ro,rd,vec3(0),radius).x;
    vec3 col=air*vec3(1.12,1.45,2.25);
    if(t>0.) col+=surface(ro,rd,sun,t,pixel,phase);
    else col+=stars(uv*29.)*smoothstep(-dip+.008,-dip+.045,asin(rd.y));
    float d=length(rd-sun);
    float visible=smoothstep(-.004,.011,a+dip);
    if(t<0.) col+=visible*visible*vec3(90.,39.,10.)*sunDisk(rd,sun,.005,pixel);
    // Sensor bloom and six aperture rays centered on the projected sun.
    vec3 lens=sun;
    lens.zy=spin(dip+.075)*lens.zy;
    vec2 delta=uv/focal-spin(-roll)*(lens.xy/lens.z);
    float spike=0.;
    for(int j=0;j<3;j++) {
        spike+=exp(-abs(delta.y)*650.-abs(delta.x)*31.);
        delta=spin(1.04719755)*delta;
    }
    col+=visible*vec3(1.,.38,.086)*(.004/(.00022+d*d*21.)+.66*spike+.091*exp(-d*12.));
    col*=1.6/(1.+.14*dot(uv,uv));
    fragColor=vec4(linearToSrgb(tonemapAgX(col))+ditherTPDF(fragCoord,0),1);
}
