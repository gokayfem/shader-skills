// FIRST LIGHT | dew on a butterfly wing
// @render time=1.2
#define SCALE 5.55
#define FLEX 0.43
#define RADIUS 0.201

float bell(float x){return exp(-x*x);}
float pos(float x){return max(x,0.0);}

// Inverse projection of a gently bowed wing. Each row covers the preceding one.
vec3 wing(vec2 uv,float t,float px){
    vec2 p=rot2(0.54)*uv*SCALE;
    p.y+=0.058*p.x*p.x+0.06*sin(1.4*p.x);
    p.x+=0.22*sin(p.y*0.84);
    float flex=FLEX*sin(t+uv.x*3.0+uv.y*1.56);
    vec3 col=vec3(0.002,0.004,0.009);
    for(int j=-2;j<=1;j++){
        float row=floor(p.y)+float(j);
        float shift=0.5*mod(row,2.0);
        for(int k=-1;k<=1;k++){
            vec2 id=vec2(floor(p.x-shift)+float(k),row);
            vec2 g=latticeGradient(id);
            vec2 seed=hash22(id+13.0);
            vec2 q=rot2(0.19*g.x+0.14*sin(row))*(p-id-vec2(shift+0.5,0.0)-0.16*(seed-0.5));
            float y=q.y;
            float x=(q.x+0.048*g.y*y*y)*(1.51+0.25*seed.y+0.18*y*y);
            float tooth=(11.0+floor(seed.x*8.0))*x+g.y*4.0+sin(7.0*x+g.x);
            float chip=0.105*bell((x-0.74*g.x)*17.0)*seed.y;
            float tip=y-chip+0.54-0.33*x*x+0.042*cos(tooth)+0.018*sin(1.97*tooth);
            float edge=min(0.5*(1.0-abs(x)),min(tip,1.45-y));
            if(edge < -0.38)continue;
            float aa=px*SCALE;
            col*=1.0-0.97*exp(8.0*min(edge,0.0))*smoothstep(-0.36,-0.19,edge);
            if(edge < -aa)continue;
            // A rib follows the taper and has its own height and bridge spacing.
            float u=x*(12.0+3.0*seed.x)+0.19*sin(5.0*y+x*3.0)+0.028*sin(19.0*y+g.x*5.0);
            vec2 r=hash22(vec2(floor(u)+id.x*41.0,row+23.0));
            float phase=TAU*fract(u);
            float rib=bell((fract(u)-0.5)*5.0);
            float bars=0.5+0.5*sin(y*(113.0+38.0*r.y)+r.x*12.0+2.0*sin(3.0*x+5.0*y));
            float resolved=1.0-smoothstep(0.012,0.037,aa);
            float textureLight=mix(0.71,0.10+rib*(0.61+1.19*r.x)+0.41*bars,resolved);
            // Fixed azimuth of the local normal perturbation, independent of flex.
            vec2 slope=vec2(0.46*x,-0.23*y)+0.32*g+vec2(flex,0.12*cos(t+uv.y*3.0));
            slope.x+=0.16*uv.x+0.04*sin(tooth)*exp(-pos(tip)*6.0);
            vec3 n=normalize(vec3(slope,1.0));
            float lobe=bell((slope.x+0.07)*3.4)*bell((slope.y-0.1)*2.2);
            float hue=0.5+0.5*sin(14.0*n.z+2.2*g.y+seed.x*2.0);
            vec3 film=mix(vec3(0.053,0.062,0.68),vec3(0.002,0.65,0.91),hue);
            vec3 c=vec3(0.006,0.014,0.031)+film*(0.009+2.5*lobe);
            float band=abs(id.x+shift+0.5-0.81*row-1.85+0.41*g.x);
            float gold=1.0-smoothstep(0.61,0.63,band);
            c=mix(c,vec3(1.0,0.19+0.20*seed.y,0.015)*(0.16+2.0*lobe),gold);
            c*=textureLight*(0.73+0.4*seed.y);
            c+=vec3(1.0,0.93,0.8)*bell((slope.x+0.21+0.085*sin(phase))*13.0)*bell((slope.y-0.19)*4.6)*mix(0.3,rib,resolved)*(0.65+2.0*bars);
            c*=exp(-0.92*pos(tip));
            c+=vec3(0.66,0.89,1.0)*exp(-pos(edge)*86.0)*(0.018+0.59*pos(-x)+rib*0.19);
            col=mix(col,c,smoothstep(-aa,aa,edge));
        }
    }
    return col;
}

// Broad skylight broken by out-of-focus foliage.
vec3 skyLight(vec3 r){
    float canopy=sin(9.0*r.x+4.0*r.z)+0.62*cos(17.0*r.y-8.0*r.z)+0.32*sin(31.0*r.x+r.y*14.0);
    float gap=smoothstep(-0.2,0.38,canopy+1.1*r.y);
    vec3 sky=mix(vec3(0.02,0.045,0.036),vec3(1.6,2.7,3.8),gap*smoothstep(-0.14,0.56,r.y));
    sky+=vec3(13.0,11.0,9.0)*bell((r.x+0.54)*3.5)*bell((r.y-0.65)*9.0)*smoothstep(0.0,0.3,r.z);
    return sky;
}

vec3 scene(vec2 uv,float t,float px){
    vec2 q=vec2(0.0);
    float d=100.0,rad=RADIUS;
    vec2 light=normalize(vec2(-0.74+0.16*sin(t),0.86));
    float transmission=1.0;
    float focus=0.0;
    // Anchored bead centers. The largest bead rocks in response to wing flex.
    for(int i=0;i<6;i++){
        vec3 bead=vec3(-0.133,0.045,RADIUS);
        if(i==1)bead=vec3(0.294,-0.139,0.087);
        if(i==2)bead=vec3(0.418,-0.096,0.021);
        if(i==3)bead=vec3(-0.435,0.182,0.049);
        if(i==4)bead=vec3(0.198,-0.248,0.029);
        if(i==5)bead=vec3(-0.383,0.241,0.012);
        vec2 a=(uv-bead.xy)/bead.z;
        float tilt=0.042*sin(t+bead.x*3.0-0.6)*bead.z/RADIUS;
        a*=vec2(0.962+tilt,1.041-tilt);
        a.y+=0.045*a.x*sin(3.0*a.y);
        float dist=length(a);
        transmission*=1.0-0.89*(1.0-smoothstep(0.60,1.32,length(a+light*0.56)));
        transmission*=1.0-0.84*exp(-16.0*abs(dist-1.0));
        focus+=7.2*bell((length(a+0.75*light)-0.51)*12.0)*bell(dot(a,vec2(light.y,-light.x))*2.6);
        if(dist<d){d=dist;q=a;rad=bead.z;}
    }
    vec2 sampleUV=uv;
    float z=sqrt(pos(1.0-d*d));
    vec3 n=vec3(q,z);
    if(d<1.0){
        // Trace through both surfaces of a spherical cap clipped by the wing.
        vec3 inside=refract(vec3(0,0,-1),n,0.75);
        float plane=(-0.77-z)/inside.z;
        float back=-2.0*dot(n,inside);
        vec3 hit=n+inside*min(back,plane);
        if(back<plane){
            vec3 outRay=refract(inside,-hit,1.0/0.75);
            hit+=outRay*min(1.4,(-0.77-hit.z)/min(-0.01,outRay.z));
        }
        sampleUV+=rad*(hit.xy-q);
    }
    vec3 c=wing(sampleUV,t,px);
    if(d<1.0){
        vec3 r=reflect(vec3(0,0,-1),n);
        float fr=0.021+0.979*pow(1.0-z,5.0);
        c*=0.039+0.63*z*z;
        c+=vec3(1.0,0.78,0.37)*bell((d-0.82)*7.0)*pow(pos(-dot(light,q)),5.0);
        c=mix(c,skyLight(r),fr);
        float spec=length(r-normalize(vec3(light,0.53+0.17*cos(t))));
        c+=vec3(1.0,0.91,0.76)*(26.0*bell(spec*18.0)+0.54*bell(spec*4.0));
    }else c*=transmission+focus;
    return c*exp(-2.25*dot(uv,uv)-0.76*uv.x+0.5*uv.y);
}
#define SAMPLES 24
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float t=TAU*fract(iTime/3.0);
    vec3 sum=vec3(0.0);
    float px=1.0/iResolution.y;
    vec2 uv=(fragCoord-0.5*iResolution.xy)*px;
    uv.y+=0.013*sin(t+uv.x*3.0);
    float defocus=abs(uv.y-0.24*uv.x-0.02)+0.28*dot(uv,uv);
    float aperture=0.59*px+0.014*defocus*defocus;
    for(int i=0;i<SAMPLES;i++){
        float angle=2.39996*float(i);
        vec2 offset=vec2(cos(angle),sin(angle))*sqrt((float(i)+0.5)/float(SAMPLES));
        vec3 c=scene(uv+offset*aperture,t,px);
        sum+=c/(0.52+c);
    }
    fragColor=vec4(linearToSrgb(sum/float(SAMPLES)),1.0);
}
