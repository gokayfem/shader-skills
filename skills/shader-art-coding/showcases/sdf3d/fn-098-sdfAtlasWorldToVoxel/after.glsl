// Pyrite tide | a virtual lapidary section
// @render time=0.48
const float cycle=6.283185307;
const vec3 boxSize=vec3(1.5,1.5,0.5);
const vec3 grid=vec3(601,601,201);
const float pitch=0.155;
const float lipAngle=0.15;
const float radius=1.32;
const float span=0.3112;
float sat(float x){return clamp(x,0.0,1.0);}
float square(float x){return x*x;}
float bell(float x){return exp(-x*x);}
float polar(vec2 p){return atan(p.y,p.x+1e-7)-lipAngle;}
float softMax(float a,float b,float k){
    return max(a,b)+0.25*k*square(max(1.0-abs(a-b)/k,0.0));
}
// Analytic outer casing. The last chamber ends in an oblique rolled lip.
float casing(vec3 p){
    float a=polar(p.xy);
    a-=cycle*floor((a+cycle-0.38)/cycle);
    float r=length(p.xy);
    float outer=radius*exp(a*pitch);
    float d=1.0;
    for(int i=0;i<3;i++){
        float w=outer*span;
        float u=(outer-r)/w-1.0;
        float ridge=sin(49.0*a+2.7*u+0.9*sin(13.0*a)+1.6*p.z/w);
        float shellD=length(vec2(u*0.976,p.z/w)) - 1.0-0.042*ridge*smoothstep(0.38,1.0,-u);
        if(i==0) shellD=softMax(shellD,2.05*a+0.31*u+0.28*u*u,0.105);
        d=min(d,shellD*w);
        a-=cycle;
        outer*=0.3776;
    }
    // Sediment remains in the umbilicus and between the inner coils.
    return min(d,length(vec3(p.xy,2.1*p.z))-0.427);
}
// Virtual volume. Evaluate only the eight texels touched by this sample.
vec3 mineralVoxel(vec3 id){
    vec3 p=(2.0*id/(grid-1.0)-1.0)*boxSize;
    float r=max(length(p.xy),0.0001);
    float a=polar(p.xy);
    a-=cycle*floor((a+cycle-0.38)/cycle);
    float outer=radius*exp(a*pitch);
    float turns=max(0.0,floor(log(outer/r)/(pitch*cycle)));
    a-=turns*cycle;
    outer=radius*exp(a*pitch);
    float w=outer*span;
    float u=(outer-r)/w-1.0;
    float z=p.z/w;
    float wall=1.0-length(vec2(u,z));
    float phase=a*3.42+0.48*u*u+0.16*u+0.39*z+0.12*sin(4.0*u+a*3.0+3.0*z)+0.09*sin(9.0*a);
    float septum=abs(fract(phase+0.18)-0.5)*0.55;
    float lip=-(2.05*a+0.31*u+0.28*u*u);
    float cavity=min(min(wall,lip),septum)-0.024;
    return vec3(cavity*w,phase,w);
}
vec3 scan(vec3 p){
    vec3 v=sdfAtlasWorldToVoxel(p,-boxSize,boxSize,grid);
    vec3 a=floor(v),b=min(a+1.0,grid-1.0),f=v-a;
    return mix(mix(mix(mineralVoxel(a),mineralVoxel(vec3(b.x,a.yz)),f.x),
                   mix(mineralVoxel(vec3(a.x,b.y,a.z)),mineralVoxel(vec3(b.xy,a.z)),f.x),f.y),
               mix(mix(mineralVoxel(vec3(a.xy,b.z)),mineralVoxel(vec3(b.x,a.y,b.z)),f.x),
                   mix(mineralVoxel(vec3(a.x,b.yz)),mineralVoxel(b),f.x),f.y),f.z);
}
float relief(vec3 p,float cut){
    return softMax(casing(p),p.z-cut,0.018);
}
float stone(vec2 p){
    return 0.48*valueNoise(p)+0.29*valueNoise(p*2.21)+0.15*valueNoise(p*5.18)+0.08*valueNoise(p*11.45);
}
vec3 slate(vec3 p,vec3 l,float cut){
    float sha=1.0;
    float h=0.009;
    for(int i=0;i<35;i++){
        float d=relief(p+l*h,cut);
        sha=min(sha,5.0*d/h);
        h+=clamp(d,0.008,0.09);
        if(h>1.1||sha<0.001)break;
    }
    vec2 q=mat2(0.91,-0.415,0.415,0.91)*p.xy;
    float grain=stone(q*vec2(3.8,9));
    float fissure=abs(sin(q.y*9.0+stone(q*3.4)*3.0+grain*0.42));
    float mica=valueNoise(q*vec2(87,214));
    float ao=sat(2.8*casing(p));
    vec3 rock=mix(vec3(0.009,0.014,0.017),vec3(0.042,0.059,0.063),grain*grain);
    rock*=0.76+0.38*mica;
    rock+=vec3(0.022,0.027,0.027)*bell(fissure*37.0)*grain;
    return rock*(0.065+0.22*ao+sat(sha)*0.88)*(0.5+0.5*ao);
}
// Fractured calcite. Each cell has an individual crystal axis and
// bevelled boundaries, with a second population of smaller crystallites.
vec3 druse(vec2 p,vec3 lamp){
    vec2 cell=floor(p);
    float d=8.0,second=8.0;
    vec2 local=vec2(0),key=cell;
    for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){
        vec2 id=cell+vec2(x,y);
        vec2 delta=id+0.15+0.7*hash22(id)-p;
        float h=dot(delta,delta);
        if(h<d){second=d;d=h;key=id;local=delta;}
        else second=min(h,second);
    }
    vec2 axis=hash22(key+83.0)-0.5;
    float a=atan(local.y,local.x+1e-6);
    float facet=floor((a+axis.x*3.0)*0.955)*1.0472-axis.x*3.0;
    vec2 plane=vec2(cos(facet),sin(facet));
    vec3 n=normalize(vec3(1.6*axis-0.51*plane,1.0));
    float bevel=smoothstep(0.0,0.17,second-d);
    float bright=pow(sat(dot(n,lamp)),48.0);
    return vec3(0.115,0.25,0.30)*(0.075+0.84*sat(dot(n,normalize(vec3(-1,1,0.3)))))*bevel
         +vec3(1.4,1.1,0.72)*(bright*2.7+0.17*(1.0-bevel)*sat(axis.y));
}
vec3 photo(vec2 uv,float t){
    vec3 rd=normalize(vec3(0,0.83,-1));
    float cut=-0.024+0.021*cos(t);
    vec3 p=vec3(uv.x+0.25,uv.y*1.3-0.18-0.83*cut,cut);
    vec3 l=normalize(vec3(-0.8+0.4*sin(t),0.85,0.77));
    float h=0.0;
    for(int i=0;i<85;i++){
        h=relief(p,cut);
        if(h<0.00032||p.z< -0.403)break;
        p+=rd*h*0.53;
    }
    if(p.z< -0.403||h>0.001){
        return slate(p+rd*((-0.403-p.z)/rd.z),l,cut);
    }
    vec2 e=vec2(0.002,0);
    vec3 n=normalize(vec3(relief(p+e.xyy,cut)-relief(p-e.xyy,cut),
        relief(p+e.yxy,cut)-relief(p-e.yxy,cut),relief(p+e.yyx,cut)-relief(p-e.yyx,cut)));
    float face=smoothstep(0.82,0.999,n.z);
    vec3 v=scan(p);
    float grain=stone(p.xy*12.0);
    float chip=valueNoise(p.xy*194.0);
    float frost=valueNoise(p.xy*77.0);
    float d=v.x+(grain-0.5)*0.017+(frost-0.5)*0.003;
    float inside=smoothstep(-0.001,0.003,d);
    float id=floor(v.y+0.68);
    float seed=hash12(vec2(id,4));
    float band=d*330.0+grain*6.0;
    float lines=0.5+0.32*sin(band)+0.18*sin(2.15*band+frost);
    vec3 amber=mix(vec3(0.032,0.005,0.002),vec3(0.85,0.26,0.033),
         sat(grain*1.65-0.46+0.28*lines+0.4*(seed-0.5)));
    vec3 quartz=mix(vec3(0.009,0.023,0.033),vec3(0.38,0.54,0.52),square(grain)*lines);
    vec3 core=mix(amber,quartz,smoothstep(0.54,0.68,seed));
    core*=0.32+0.68*smoothstep(0.002,0.017,d);
    core+=vec3(0.48,0.26,0.082)*bell((d-0.008)*425.0);
    vec3 pearl=mix(vec3(0.29,0.101,0.027),vec3(1.23,1.03,0.68),sat(1.6*grain-0.29+0.29*chip));
    vec3 body=mix(pearl,core,inside);
    body=mix(vec3(0.22,0.083,0.027)*(0.24+grain+chip*0.45),body,face);
    float ao=sat((p.z+0.403)*3.2);
    float diffuse=max(dot(l,n),0.0);
    vec3 col=body*(vec3(0.19,0.21,0.25)+vec3(1.58,1.32,1.15)*diffuse)*ao;
    // Variations in polish break up the reflected strip near the calcite veins.
    vec2 slope=vec2(valueNoise(p.xy*56.0),valueNoise(p.xy*72.0+33.0))-0.5;
    n=normalize(n+vec3(slope,0.0)*(0.055+0.14*(1.0-inside)+0.2*(1.0-face)));
    vec3 refl=reflect(rd,n);
    float spec=dot(refl,l);
    col+=vec3(1.0,0.81,0.52)*3.0*pow(sat(spec),54.0);
    float strip=p.x+0.43*p.y+0.65*sin(t)+0.68*refl.x;
    col+=vec3(0.89,0.94,1.0)*face*(0.17*bell(strip*7.5)+0.038*bell(strip*1.9)+0.075*bell((strip+0.2)*45.0));
    vec3 halfVec=normalize(l-rd);
    float pocket=smoothstep(0.57,0.63,seed)*face;
    float depth=d-0.021-0.013*grain;
    vec2 crystalPos=p.xy+vec2(0.0,0.012*smoothstep(-0.006,0.021,depth));
    vec3 crystals=druse(mat2(26,-14,14,26)*crystalPos,halfVec)*0.78+druse(crystalPos*84.0,halfVec)*0.28;
    float rim=smoothstep(0.0,0.026,depth);
    // Occlusion by the upstream edge of the chamber.
    float clear=scan(p+vec3(l.xy*0.022,0.0)).x;
    crystals*=(0.07+rim)*(0.15+0.9*smoothstep(0.015,0.055,clear));
    crystals*=mix(vec3(0.36,0.59,0.8),vec3(1.3,1.2,1.0),smoothstep(0.26,0.69,grain));
    col=mix(col,crystals,pocket*smoothstep(-0.005,0.004,depth));
    col+=vec3(1.0,0.87,0.52)*pocket*bell((depth+0.006)*290.0)*frost;
    col+=vec3(0.78,0.42,0.17)*pow(sat(dot(refl,normalize(vec3(0.5,-0.72,0.42)))),9.0);
    vec3 bounce=normalize(vec3(-0.84,-0.58,0.07));
    float ridges=0.4+0.6*stone(vec2(polar(p.xy)*65.0,p.z*7.0));
    col+=vec3(0.29,0.17,0.075)*(1.0-face)*ao*ridges*sat(dot(bounce,n));
    col+=vec3(0.31,0.47,0.59)*pow(sat(dot(refl,bounce)),19.0)*ao;
    col+=vec3(0.005,0.009,0.011)*(1.0-face)*ao;
    return col;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 c=vec3(0);
    for(int i=0;i<4;i++){
        vec2 jitter=vec2(i%2,i/2)-0.5;
        c+=0.25*photo((uv+jitter/iResolution.y)*0.91,cycle*fract(iTime/3.0));
    }
    fragColor=vec4(linearToSrgb(tonemapAgXPunchy(c*1.38*exp(-0.35*dot(uv,uv))))+ditherTPDF(fragCoord,0),1);
}
