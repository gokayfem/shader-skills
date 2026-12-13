// Inrush | tungsten, nickel and a darkened reflector
// @render time=1.05
const float peakK = 2950.0;
const float roll = 0.285;
const float wireR = 0.045;
const float windings = 8.0;
const float halfWidth = 1.115;
const float socketX = 1.435;
const float pitch = 2.0*halfWidth/windings;
const float steps = 48.0;
float heat, sag, phase;
vec3 lamp;

float sqrF(float x){return x*x;}
float bell(float x){return exp(-x*x);}

// The cold leads conduct heat away. A small draw variation leaves a hot spot.
vec3 radiance(float u){
    float profile = 1.0-exp(-7.5*max(0.0,min(u,1.0-u)));
    float k = 1000.0 + profile*(420.0+(peakK-1420.0)*heat)
        *(0.96+0.06*bell((u-0.42)*7.0)+0.018*sin(31.0*u));
    return blackbody(k)*12.5*pow(k/peakK,8.0);
}

// Orthographic yaw. The free span bows between the two fixed welds.
vec3 winding(float t){
    float u = t/windings;
    float a = TAU*t;
    float x = (2.0*u-1.0)*halfWidth;
    float r = 0.292+0.006*sin(11.0*u)+0.004*sin(28.0*u);
    float z = r*sin(a);
    float y = r*(1.0-cos(a))-sag*sin(PI*u);
    return vec3(x+0.47*z,y,0.883*z-0.532*x);
}

vec3 reflector(vec2 p){
    vec3 blue = vec3(0.14,0.39,0.46);
    vec3 col = blue*(0.016+0.115*bell(2.1*(p.y+0.4*p.x-0.9)));
    float arc = length((p-vec2(-0.22,-0.55))*vec2(0.7,1.0));
    col += blue*(0.12*bell((arc-1.38)*12.0)+0.05*bell((arc-1.53)*24.0));
    col += lamp*0.019*bell((arc-1.18)*8.0)*bell(p.x);
    for(int i=0;i<24;i++){
        vec3 h = hash32(vec2(float(i),32.0));
        vec2 v = (h.xy-0.5)*vec2(4.0,2.5);
        float d = length((p-v)*vec2(1.0,0.88))/(0.028+0.185*h.z);
        vec3 tint = h.x<0.6?blue*0.23:vec3(0.18,0.075,0.025);
        col += tint*h.z*h.z*(0.31*bell(d)+0.20*(1.0-smoothstep(0.81,1.1,d))+0.14*bell((d-0.97)*11.0));
    }
    return col;
}

// Lathed terminal with upset head, neck, and ferrule.
float profileR(float y) {
    float r = 0.068+0.062*smoothstep(-0.175,-0.115,y);
    r -= 0.013*bell((y+0.077)*115.0);
    r += 0.014*bell((y-0.068)*62.0);
    r += 0.069*smoothstep(0.385,0.416,-y)+0.024*bell((y+0.44)*57.0);
    return r*sqrt(max(0.0,1.0-sqrF(max(0.0,y-0.078)/0.053)));
}
vec3 terminal(vec2 p,vec3 bg){
    float x = abs(p.x)-socketX;
    float y = p.y;
    if(abs(x)>0.18 || y>0.132) return bg;
    float r = profileR(y);
    float z = sqrt(max(0.0,r*r-x*x));
    float edge = abs(x)-r;
    float slope = (profileR(y-0.001)-profileR(y+0.001))*500.0;
    vec2 grainUV = vec2(x+0.03*z,y+0.16*z);
    float brush = valueNoise(grainUV*vec2(29.0,227.0))-0.5;
    float pits = valueNoise(grainUV*170.0)-0.5;
    vec3 n = normalize(vec3(x,r*slope,z)+vec3(0.006*pits,0.008*brush,0.0001));
    vec3 ref = reflect(vec3(0,0,-1),n);
    float a = atan(ref.x,ref.z+0.00001);
    vec3 alloy = y < -0.397?vec3(0.83,0.43,0.15):vec3(0.5,0.59,0.68);
    float strip = 0.48*bell((a-0.82)*2.5)+1.6*bell((a-1.12)*13.0)+0.5*bell((a+2.13)*5.0);
    vec3 metal = alloy*(vec3(0.52,0.8,1.0)*(0.026+strip+1.7*max(0.0,ref.y))*smoothstep(-0.85,0.0,ref.y));
    metal += lamp*alloy*bell((y-0.08)*1.8)*(0.17*bell((a+1.25)*3.0)+0.05*max(0.0,-n.x)+0.008);
    metal *= (1.0+0.46*brush+0.35*pits)*(1.0-0.79*bell((y+0.17)*18.0));
    metal *= 1.0-0.88*bell(y*12.0)*smoothstep(-0.03,0.11,-x);
    return mix(metal,bg,smoothstep(-0.002,0.002,edge));
}

// Frontmost ray/capsule hit. For oblique segments the closest point moves
// along the wire as the camera ray climbs from centerline depth to the skin.
vec3 study(vec2 p){
    vec3 col = terminal(p,reflector(rot2(roll)*p));
    float depth = -5.0, tHit = 0.0;
    vec3 normal = vec3(0), tangent = vec3(1,0,0);
    if(abs(p.x)<1.34 && abs(p.y-0.22)<0.53){
        float start = floor((p.x+halfWidth)/pitch*steps)-36.0;
        vec3 a = winding(start/steps);
        for(int j=0;j<73;j++){
            float t = (start+float(j))/steps;
            vec3 b = winding(t+1.0/steps);
            if(t>=0.0 && t<windings){
                vec3 e = b-a;
                float l2 = dot(e.xy,e.xy);
                float f = dot(p-a.xy,e.xy)/l2;
                vec3 c = a+clamp(f,0.0,1.0)*e;
                float d = length(p-c.xy);
                if(d<wireR){
                    float h = sqrt(max(0.0,(wireR*wireR-dot2(p-a.xy-f*e.xy))*dot(e,e)/l2));
                    float g = clamp(f+h*e.z/dot(e,e),0.0,1.0);
                    c = a+g*e;
                    float z = c.z+sqrt(max(0.0,wireR*wireR-dot2(p-c.xy)));
                    if(z>depth){
                        depth=z;
                        normal=(vec3(p,z)-c)/wireR;
                        tHit=t+g/steps;
                        tangent=normalize(e);
                    }
                }
            }
            a=b;
        }
    }
    if(abs(p.x)>halfWidth && abs(p.x)<socketX-0.117+0.014*bell(p.y*38.0) && abs(p.y)<wireR){
        float leadZ=-0.532*sign(p.x)*halfWidth+sqrt(wireR*wireR-p.y*p.y);
        if(leadZ>depth){
            depth=leadZ;
            normal=vec3(0,p.y,sqrt(wireR*wireR-p.y*p.y))/wireR;
            tHit=step(0.0,p.x)*windings;
            tangent=vec3(1,0,0);
        }
    }
    if(depth>-4.0){
        float u=tHit/windings;
        float ridge=TAU*77.0*tHit+1.4*normal.y+0.68*normal.x;
        float resolve=smoothstep(0.0,1.0,length(tangent.xy)*iResolution.y/410.0);
        float wound=smoothstep(0.0,0.18,min(tHit,windings-tHit));
        float relief=resolve*wound;
        vec3 n=normalize(normal+0.32*relief*tangent*sin(ridge));
        float tail=smoothstep(0.0,0.08,min(tHit,windings-tHit));
        vec3 leadN=vec3(0.0,clamp(p.y/wireR,-1.0,1.0),sqrt(max(0.0,1.0-sqrF(p.y/wireR))));
        n=normalize(mix(leadN,n,tail)+vec3(0,0,0.0001));
        vec3 ref=reflect(vec3(0,0,-1),n);
        float sky=bell((ref.y-0.63)*5.0)+0.42*bell((ref.x+0.7)*8.0);
        vec3 hot=radiance(u);
        float scale=0.81+relief*(0.21*cos(ridge)-0.07*cos(ridge*2.0));
        float oxide=valueNoise(vec2(tHit*182.0,normal.y*9.0));
        scale*=0.86+0.24*oxide;
        col=scale*(hot*(0.33+0.67*normal.z)+vec3(0.15,0.25,0.36)*(sky+0.045));
        col+=lamp*0.012*bell((ref.x+sign(p.x)*0.85)*4.0);
        col*=1.0-0.9*smoothstep(socketX-0.19,socketX-0.105,abs(p.x));
    }
    // Swaged sleeves. Rolled lips catch the narrow strip reflection.
    float dx=abs(p.x)-1.263;
    float lip=abs(dx)-0.037;
    float sleeveR=0.062+0.006*bell(165.0*lip)-0.009*smoothstep(0.0,0.009,lip);
    if(abs(dx)<0.046 && abs(p.y)<sleeveR){
        float y=p.y/sleeveR+0.1*bell(140.0*lip)*sign(dx);
        float glint=bell((y-0.44)*7.0)+0.42*bell((y+0.86)*14.0);
        float grain=valueNoise(p*vec2(240,85));
        vec3 silver=vec3(0.36,0.45,0.56)*(0.06+1.9*glint);
        silver+=lamp*(0.025+0.07*bell(8.0*(y-0.79)))*smoothstep(-0.041,0.047,-dx);
        col=silver*(0.65+0.6*grain)*(0.6+0.78*bell(170.0*lip));
    }
    return col;
}

// Integrate the soft lens halo over the emitting length. Separate near
// and broad kernels keep the individual windings readable.
vec3 scatter(vec2 p){
    vec3 bloom=vec3(0);
    for(int j=0;j<128;j++){
        float t=(float(j)+0.5)/16.0;
        vec2 v=p-winding(t).xy;
        float r2=dot(v,v);
        bloom+=radiance(t/windings)*(0.017*exp(-106.0*r2)+0.0011*exp(-9.0*r2)+0.00019*exp(-1.8*r2));
    }
    // Secondary, defocused reflection from the envelope.
    vec2 ghost=p-vec2(-0.16,-0.64);
    ghost.y+=0.23*ghost.x*ghost.x;
    for(int i=0;i<36;i++){
        float t=(float(i)+0.5)/4.5;
        vec2 delta=ghost+vec2(0.68,0.21)*(winding(t).xy-vec2(0,0.13));
        bloom+=0.00083*radiance(t/windings)*exp(-180.0*dot2(delta));
    }
    return bloom;
}

void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=TAU*fract(iTime/3.0);
    heat=0.5-0.5*cos(phase+0.36*sin(phase));
    sag=0.078+0.084*(0.5-0.5*cos(phase-0.32));
    lamp=radiance(0.5);
    vec2 center=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 glow=scatter(rot2(-roll)*center+vec2(0,0.1));
    vec3 col=vec3(0);
    for(int i=0;i<4;i++){
        vec2 offset=rot2(0.46)*(vec2(i%2,i/2)-0.5)*0.5;
        vec2 p=(2.0*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        vec3 light=study(rot2(-roll)*p+vec2(0,0.1));
        col+=0.25*tonemapAgXPunchy((light+glow)/(1.0+0.22*dot(p,p)));
    }
    fragColor=vec4(linearToSrgb(col)+ditherTPDF(fragCoord,0),1);
}
