// Upper discharge • orbital telephoto, coordinates in km
// @render time=1.2
const float R = 6360.0;
// Vertical framing, then depth toward the camera of the primary storm.
const float SPAN = 193.0;
const float STORM = 555.0;
float sqrD(float x){return x*x;}
float bell(float x){return exp(-x*x);}
// Midpoint optical depth on both the view path and the path to the sun.
vec3 skyPath(vec2 p, float stopZ, out vec3 T) {
    vec3 sun=normalize(vec3(1.1,-.088,-1.));
    float z=sqrt(max(0.,sqrD(R+100.)-dot(p,p)));
    float ds=(z-stopZ)/48.;
    vec3 L=vec3(0); T=vec3(1);
    for(int i=0;i<48;i++){
        vec3 q=vec3(p,z-(float(i)+.5)*ds);
        float h=length(q)-R;
        vec3 rho=atmosphereDensity(max(h,0.));
        vec3 tau=atmosphereExtinction(rho)*ds;
        float b=dot(q,sun);
        float dl=(sqrt(max(0.,b*b+sqrD(R+100.)-dot(q,q)))-b)/14.;
        vec3 col=vec3(0);
        for(int j=0;j<14;j++){
            float alt=length(q+sun*((float(j)+.5)*dl))-R;
            col+=atmosphereDensity(max(0.,alt));
        }
        float clearance=length(q-sun*min(b,0.))-R;
        vec3 light=exp(-atmosphereExtinction(col)*dl)*smoothstep(-2.,2.,clearance);
        vec3 scatter=vec3(.0058,.01356,.0331)*rho.x+.004*rho.y;
        L+=T*exp(-.5*tau)*scatter*ds*(light*6.+vec3(.008,.018,.05));
        T*=exp(-tau);
    }
    return L;
}
vec3 heavens(vec2 p){
    vec2 id=floor(p/5.);
    vec2 d=fract(p/5.)-.15-.7*hash22(id);
    float s=pow(hash12(id+89.),45.);
    float rad=dot(d,d);
    return vec3(.002,.004,.009)+mix(vec3(.44,.68,1.),vec3(1.,.76,.56),hash12(id))
          *s*(exp(-rad*365.)+.022*exp(-rad*30.));
}
// Rounded convective heads rise through a lower, sheared deck.
float head(vec3 q){
    vec2 x=q.xz;
    float field=fbm(x*.014,3);
    float up=exp(-length((x-vec2(-56.,STORM))/44.));
    float crest=3.0+9.*up+21.*field;
    vec3 a=q*.121;
    float n=valueNoise(a)+.54*valueNoise(a*2.13)+.29*valueNoise(a*4.47)+.16*valueNoise(a*9.2);
    return crest-abs(q.y-6.)*1.12+4.6*(n-1.)-3.;
}
float strike(float a,float t,float width){
    return bell(sin(.5*(a-t))*2./width);
}
vec3 weather(vec2 p,float flash,float echo){
    float g=dot(p,p);
    float z=sqrt(max(0.,sqrD(R+20.)-g));
    float end=sqrt(max(0.,sqrD(R+1.)-g));
    float stepZ=min(1.9,(z-end)/128.);
    // Keep strata registered to the world, including along the tangent.
    z=floor(z/stepZ)*stepZ;
    vec3 sum=vec3(0.);
    float tr=1.;
    for(int i=0;i<128;i++){
        float t=z-(float(i)+.5)*stepZ;
        vec3 q=vec3(p.x,length(vec3(p,t))-R,t);
        float n=head(q);
        if(n<0.)continue;
        float alpha=1.-exp(-smoothstep(0.,2.7,n)*stepZ*.56);
        float shadow=head(q+vec3(1.4,1.3,-.9));
        float sun=exp(-max(0.,shadow)*1.2);
        float occlusion=exp(-.34*n);
        vec3 ambient=vec3(.004,.011,.028)*occlusion+vec3(.055,.11,.165)*sun*occlusion;
        float dist=length(q-vec3(-56.,8.,STORM));
        float farDist=length(q-vec3(93.,7.,732.));
        float fire=flash*exp(-dist*.065)+echo*.65*exp(-farDist*.075);
        vec3 light=vec3(.42,.6,1.)*fire*(8.+19.*occlusion);
        sum+=tr*alpha*(ambient+light);
        tr*=1.-alpha;
        if(tr<.006)break;
    }
    // Gaps in the lower deck expose a network of coastal settlements.
    vec2 land=vec2(p.x,end);
    float coast=fbm(land*.008,6);
    float hubs=fbm(land*.033,5);
    float roads=bell(gradientNoise(land*.16)*14.);
    float pop=exp(-abs(coast)*17.)*smoothstep(.01,.32,hubs)*smoothstep(165.,680.,end);
    float lamps=pop*(.18+.74*roads+1.4*pow(valueNoise(land*.91),6.));
    return sum+tr*(vec3(.002,.006,.013)+vec3(2.,.94,.32)*lamps);
}
// Individually delayed heads, then forked descending tendrils.
vec3 jelly(vec2 p,float a){
    vec3 c=vec3(0);
    for(int i=0;i<14;i++){
        vec2 r=hash22(vec2(i,43));
        float dx=(r.x-.5)*50.;
        float y=p.y-76.+r.y*19.+.38*abs(dx);
        float x=p.x-dx-.13*y*(r.y-.5);
        float age=a-1.82-.013*abs(dx)-.34*r.y;
        float pulse=strike(age,.58,.89)*smoothstep(-.22,.13,age);
        float reach=1.-smoothstep(2.,9.,abs(y)-max(0.,age)*67.);
        float seed=float(i)*9.;
        float wob=fbm(vec2(.19*y,seed),4);
        float offset=x-1.18*wob;
        float tuft=bell(offset/(1.3+.09*max(y,0.)))*bell((y-4.)/9.);
        float hot=bell(offset/.51)*bell(y/6.);
        float threads=0.;
        for(int j=0;j<5;j++){
            float f=float(j)-2.;
            float fork=max(0.,abs(y)-1.-r.y*8.);
            float bent=fbm(vec2(y*.31,seed+f+8.),4);
            float d=offset-fork*(.14*f+.013*dx)-min(1.,fork*.25)*bent*3.;
            threads+=(bell(d/.26)+.12*bell(d/1.1))*bell(y/(9.+21.*hash12(vec2(i,j))));
        }
        vec3 red=vec3(1.,.009,.022);
        vec3 tint=mix(vec3(.24,.12,1.),red,smoothstep(36.,56.,p.y));
        c+=pulse*reach*(red*(.41*tuft+.8*hot+.105*bell(x/7.)*bell(y/13.))
              +tint*threads*.76);
    }
    return c*smoothstep(23.,38.,p.y)*(1.-smoothstep(82.,95.,p.y));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float a=6.2831853*mod(iTime,3.)/3.;
    float flash=.035+strike(a,1.79,.45)+.44*strike(a,2.57,.44);
    float echo=.018+strike(a,4.91,.54);
    vec2 uv=(fragCoord-.5*iResolution.xy)/iResolution.y;
    vec2 p=mat2(.9677,.252,-.252,.9677)*uv*SPAN+vec2(0.,R+9.);
    float h=length(p)-R;
    float z=sqrt(max(0.,sqrD(R+10.)-dot(p,p)));
    float horizon=smoothstep(-3.,13.,h);
    vec3 T;
    vec3 c=skyPath(p,mix(z,-sqrt(max(0.,sqrD(R+100.)-dot(p,p))),horizon),T);
    vec3 back=heavens(p);
    if(h<13.)back=mix(weather(p,flash,echo),back,horizon);
    c+=T*back;
    vec2 loc=vec2(p.x+56.,length(vec3(p,STORM))-R);
    if(abs(loc.x)<72.&&loc.y>20.) c+=jelly(loc,a)*(1.-smoothstep(5.45,6.25,a));
    c+=vec3(.12,.22,.65)*flash*bell(loc.x/39.)*bell((loc.y-10.)/13.);
    c+=vec3(.07,.12,.36)*echo*bell((p.x-93.)/40.)*bell((length(vec3(p,732.))-R-9.)/12.);
    c*=max(.2,1.-.41*dot(uv,uv));
    fragColor=vec4(linearToSrgb(tonemapAgXPunchy(c))+ditherTPDF(fragCoord,0),1.);
}
