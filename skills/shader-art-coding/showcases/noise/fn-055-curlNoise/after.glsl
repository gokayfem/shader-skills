// BLACK BATH | a raft on a dark reflecting tray
// @render time=0.35
const float STIR = 0.108;
const float EXPOSURE = 1.0;
const int STEPS = 18;

// Projected cap centers and wet radii in half-frame heights.
const int COUNT = 158;
const vec3 caps[COUNT] = vec3[](
    vec3(-0.34500, 0.02600, 0.87500),
    vec3(1.06500, 0.27600, 0.54800),
    vec3(0.79300, -0.58600, 0.33000),
    vec3(-1.40800, -0.48200, 0.29000),
    vec3(-1.43000, 0.56600, 0.31800),
    vec3(-0.95529, 0.70136, 0.02826),
    vec3(-1.69400, -0.70498, 0.05686),
    vec3(1.42492, -0.32109, 0.10669),
    vec3(-1.60847, -0.85906, 0.11237),
    vec3(-1.46105, -0.96251, 0.03149),
    vec3(1.38511, 0.76946, 0.02778),
    vec3(0.54802, 0.66345, 0.09106),
    vec3(1.71517, 0.31790, 0.05483),
    vec3(1.35379, -0.53054, 0.05405),
    vec3(0.47638, 0.50715, 0.05572),
    vec3(1.59635, -0.09777, 0.09464),
    vec3(1.66354, 0.13943, 0.05892),
    vec3(1.41304, -0.74381, 0.16030),
    vec3(-0.91365, -0.68725, 0.03019),
    vec3(-0.41880, 0.94062, 0.03559),
    vec3(0.43136, 0.61016, 0.03019),
    vec3(0.54906, 0.84538, 0.08387),
    vec3(1.12780, -0.80192, 0.05072),
    vec3(1.64453, -0.88550, 0.10411),
    vec3(-1.24879, 0.16746, 0.03279),
    vec3(1.49268, 0.68193, 0.03465),
    vec3(-1.11417, 0.84385, 0.09566),
    vec3(1.45946, 0.86741, 0.04392),
    vec3(0.28025, 0.74331, 0.06957),
    vec3(-1.32806, -0.84535, 0.07504),
    vec3(-1.02337, -0.83025, 0.09133),
    vec3(-1.25845, 0.88625, 0.03830),
    vec3(-0.89359, -0.84821, 0.03269),
    vec3(1.58981, -0.54942, 0.09326),
    vec3(0.41337, 0.73974, 0.05660),
    vec3(-1.29379, -0.96507, 0.02893),
    vec3(-1.58124, 0.14724, 0.12023),
    vec3(-0.86408, -0.73514, 0.03173),
    vec3(0.99591, 0.85312, 0.02624),
    vec3(1.23495, -0.47206, 0.07140),
    vec3(-1.68453, -0.08037, 0.08547),
    vec3(-0.78357, 0.90039, 0.08025),
    vec3(1.57678, 0.55249, 0.02669),
    vec3(-1.14205, -0.69880, 0.04612),
    vec3(0.65859, -0.93493, 0.03692),
    vec3(-1.07730, 0.64697, 0.03688),
    vec3(0.31601, -0.61310, 0.03745),
    vec3(1.69182, -0.23481, 0.06537),
    vec3(-1.39609, 0.06238, 0.03340),
    vec3(1.54368, 0.94981, 0.04419),
    vec3(-0.94182, 0.83846, 0.06977),
    vec3(0.68530, 0.95017, 0.04383),
    vec3(0.36713, -0.80161, 0.12495),
    vec3(0.13213, -0.89500, 0.09900),
    vec3(1.66711, -0.69333, 0.05589),
    vec3(0.10861, 0.84120, 0.05091),
    vec3(1.19570, -0.33995, 0.05942),
    vec3(-0.21559, -0.89615, 0.04918),
    vec3(-1.50470, -0.01056, 0.04230),
    vec3(-1.73203, 0.83668, 0.03797),
    vec3(0.17937, 0.78228, 0.03158),
    vec3(0.44397, -0.44124, 0.03494),
    vec3(1.71346, 0.22555, 0.03053),
    vec3(-0.03253, -0.86414, 0.05468),
    vec3(1.21452, 0.90944, 0.08456),
    vec3(-1.72227, -0.21170, 0.04418),
    vec3(0.22432, 0.92621, 0.06779),
    vec3(1.26597, -0.95895, 0.03505),
    vec3(-1.49654, -0.15513, 0.04165),
    vec3(1.07377, 0.96609, 0.02791),
    vec3(1.39590, 0.92012, 0.03165),
    vec3(1.66431, 0.56157, 0.04469),
    vec3(0.52200, -0.84796, 0.02971),
    vec3(0.52005, 0.96072, 0.02806),
    vec3(-1.27380, -0.04816, 0.04976),
    vec3(1.68949, -0.34501, 0.03786),
    vec3(1.42802, -0.47480, 0.03177),
    vec3(-0.98323, -0.63808, 0.03906),
    vec3(1.71320, 0.47488, 0.04784),
    vec3(0.70828, -0.19870, 0.03880),
    vec3(-1.20771, -0.75246, 0.03168),
    vec3(1.22333, -0.83623, 0.04373),
    vec3(-0.39428, -0.92222, 0.06750),
    vec3(-1.27237, 0.95648, 0.02629),
    vec3(1.58415, -0.30251, 0.04662),
    vec3(0.54771, -0.24623, 0.05130),
    vec3(-0.49898, -0.94990, 0.03380),
    vec3(-0.77498, -0.93737, 0.05663),
    vec3(0.56158, -0.05074, 0.02782),
    vec3(-0.90311, 0.94953, 0.04085),
    vec3(1.15669, -0.42539, 0.01672),
    vec3(0.81185, -0.23787, 0.01564),
    vec3(1.55049, 0.68232, 0.02017),
    vec3(-1.21831, -0.15743, 0.01436),
    vec3(1.73344, 0.18371, 0.01284),
    vec3(0.44830, 0.83755, 0.01420),
    vec3(1.35671, -0.91859, 0.02034),
    vec3(-1.50123, -0.10096, 0.00972),
    vec3(1.73194, -0.97404, 0.01731),
    vec3(-1.03914, 0.58262, 0.01175),
    vec3(1.48542, -0.13922, 0.02078),
    vec3(0.85529, -0.93070, 0.01728),
    vec3(1.00926, 0.90092, 0.02039),
    vec3(0.44128, -0.91834, 0.01033),
    vec3(-0.27629, -0.91170, 0.01048),
    vec3(1.26286, -0.64659, 0.01561),
    vec3(0.09079, -0.78909, 0.01170),
    vec3(0.97695, 0.91131, 0.01055),
    vec3(-1.07363, 0.74196, 0.01101),
    vec3(-0.89685, -0.79243, 0.02018),
    vec3(1.14280, -0.39498, 0.01372),
    vec3(1.05992, -0.35797, 0.01806),
    vec3(0.78691, -0.22507, 0.00939),
    vec3(0.96071, -0.28137, 0.01474),
    vec3(-1.24874, -0.21912, 0.01436),
    vec3(0.34524, -0.94508, 0.01718),
    vec3(-1.44232, -0.13551, 0.01301),
    vec3(-1.45894, -0.78435, 0.01361),
    vec3(0.62342, 0.74608, 0.01780),
    vec3(0.48736, 0.93226, 0.01228),
    vec3(-1.10419, -0.55764, 0.02008),
    vec3(-1.24242, -0.16895, 0.00936),
    vec3(0.45445, 0.42825, 0.01695),
    vec3(1.21029, -0.77642, 0.01448),
    vec3(1.01692, 0.94096, 0.01738),
    vec3(0.64972, 0.77788, 0.02047),
    vec3(1.63554, 0.20829, 0.01242),
    vec3(1.53208, 0.59709, 0.01580),
    vec3(1.69248, -0.62102, 0.01775),
    vec3(1.09709, 0.83532, 0.00924),
    vec3(1.37228, -0.46013, 0.01574),
    vec3(0.66570, 0.81706, 0.01884),
    vec3(0.59195, 0.93610, 0.01348),
    vec3(-1.08516, 0.70342, 0.01711),
    vec3(-1.71076, 0.11865, 0.00941),
    vec3(0.73304, 0.91780, 0.01084),
    vec3(-0.15299, -0.84491, 0.01383),
    vec3(1.36105, -0.95921, 0.01752),
    vec3(0.40673, -0.48337, 0.01829),
    vec3(1.48294, 0.93426, 0.01552),
    vec3(0.67400, -0.13431, 0.01578),
    vec3(-0.85185, 0.75397, 0.00904),
    vec3(-1.42504, -0.78552, 0.01100),
    vec3(1.02764, -0.33704, 0.00911),
    vec3(-1.04714, 0.93631, 0.01554),
    vec3(1.60473, 0.96068, 0.01482),
    vec3(0.99335, -0.29831, 0.01758),
    vec3(-0.16832, -0.95159, 0.02068),
    vec3(0.14792, 0.95259, 0.01003),
    vec3(-0.54148, -0.92641, 0.01177),
    vec3(1.43229, 0.81753, 0.00988),
    vec3(1.55588, -0.19724, 0.00975),
    vec3(1.18285, -0.88277, 0.01495),
    vec3(-1.28985, 0.14197, 0.01254),
    vec3(-1.13074, 0.96095, 0.01960),
    vec3(-1.71465, -0.26816, 0.00980),
    vec3(-0.57170, -0.94440, 0.02040),
    vec3(0.47490, -0.31693, 0.01072)
);

float bell(float x){return exp(-x*x);}
float band(float x,float w,float b){return 1.0-smoothstep(w-b,w+b,abs(x));}

// A silk overhead, a divided skylight and a low amber strip.
vec3 studio(vec3 r,float blur){
    float y=r.y+0.23*r.x;
    vec3 c=vec3(0.007,0.014,0.027);
    c+=vec3(0.74,0.86,1.0)*smoothstep(-0.42,0.9,y)*smoothstep(-0.84,0.35,r.z);
    c+=vec3(1.0,0.69,0.38)*bell((r.x-0.86)/0.3)*bell((r.y+0.18)/0.62);
    vec3 light=normalize(vec3(-0.52,0.72,0.49));
    vec3 u=normalize(cross(light,vec3(0,0,1)));
    vec2 st=vec2(dot(r,u),dot(r,cross(light,u)));
    float b=0.009+blur;
    float panel=band(st.x,0.59,b)*band(st.y,0.16,b)*smoothstep(0.3,0.6,dot(r,light));
    float bars=band(abs(st.x)-0.21,0.012,b)*0.88;
    c+=vec3(4.8,5.7,6.5)*panel*(1.0-bars)*(0.75+st.x*0.6);
    c+=vec3(1.0,0.72,0.46)*band(y+0.67,0.044,b)*smoothstep(-0.2,0.5,r.x)*3.2;
    c+=vec3(0.48,0.72,1.0)*bell((y+0.17)/0.085)*smoothstep(0.7,1.0,-r.x);
    return c;
}

float thickness(vec2 p, float seed, float t, float size){
    vec2 origin=vec2(2.5,3.7)+seed*vec2(6.1,-4.23);
    vec2 q=origin+p*size;
    float dt=(0.54+STIR*sin(t+seed*9.0))/float(STEPS);
    // Two noncommuting currents, each integrated backward by midpoint steps.
    for(int i=0;i<STEPS;i++){
        vec2 v=curlNoise(q);
        q-=dt*curlNoise(q-0.5*dt*v);
    }
    vec2 a=2.4*q+5.3;
    float k=0.065*cos(t+seed*9.0);
    q-=k*curlNoise(a-1.2*k*curlNoise(a));
    vec2 f=(q-origin)/size;
    float h=408.0-300.0*f.y+115.0*gradientNoise(q*2.7)+27.0*fbm(q*8.0,4);
    // Drainage terraces and tiny thinning islands in material coordinates.
    float edge=gradientNoise(q*5.0)+0.23*gradientNoise(q*14.0);
    h+=22.0*tanh(edge*9.0)+9.0*sin(h*0.105+edge*4.0);
    vec2 cell=q*25.0;
    vec2 id=floor(cell);
    float dotR=length(fract(cell)-0.5-0.25*(hash22(id)-0.5));
    h-=smoothstep(0.83,0.99,hash12(id))*33.0*(1.0-smoothstep(0.075,0.22,dotR));
    float age=smoothstep(0.63,0.935,size);
    return max(9.0,mix(24.0+seed*109.0+h*0.028,h+seed*160.0,age));
}

// Reflected phase reversal at the air/soap interface. Average over
// finite spectral bandwidth and attenuate subpixel interference fringes.
vec3 spectrum(float path,float footprint){
    vec3 phase=TAU*path/vec3(620.0,535.0,455.0);
    vec3 contrast=exp(-0.5*pow(phase*vec3(0.06,0.052,0.055),vec3(2)));
    vec3 c=1.0-contrast*cos(phase)*bell(footprint/300.0);
    return max(vec3(0.008),c*1.36-0.36*dot(c,vec3(0.3,0.58,0.12)));
}

vec3 photograph(vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t=TAU*fract(iTime/3.0);
    float px=2.0/iResolution.y;
    vec2 slopes=vec2(0);
    float gap=10.0,second=10.0;
    vec3 cap=vec3(0,0,1);
    for(int i=0;i<COUNT;i++){
        vec3 s=caps[i];
        float d=length(uv-s.xy)-s.z;
        float w=0.005+0.028*s.z;
        if(d<5.0*w) slopes+=(uv-s.xy)/max(0.001,d+s.z)*exp(-max(0.0,d)/w);
        second=min(second,max(gap,d));
        if(d<gap){gap=d;cap=s;}
    }
    float seed=hash12(floor(cap.xy*100.0));
    if(cap.z>0.8)seed=0.0;
    vec2 p=(uv-cap.xy)/cap.z;
    float r=length(p);
    vec2 dir=p/max(r,0.0001);
    float z=sqrt(max(0.0,1.0-r*r));
    vec3 n=vec3(dir*min(1.0,r),z);
    float wave=0.013*sin(t+seed*31.0)*sin(3.0*p.x+2.0*p.y);
    n=normalize(n+vec3(p*wave,0.0));
    vec3 ray=reflect(vec3(0,0,-1),n);
    float h=thickness(p,seed,t,0.55+cap.z);
    float path=2.66*h*sqrt(0.435+0.565*z*z);
    vec3 film=spectrum(path,fwidth(path));
    float fres=pow(1.0-z,4.0);
    vec3 incoming=studio(ray,min(0.13,0.003*px*500.0/cap.z));
    vec3 c=film*incoming*(0.47+4.0*fres);
    c+=vec3(0.006,0.014,0.022)*(1.0+dir.y*0.4);
    c+=vec3(0.19,0.28,0.37)*fres;
    c+=vec3(0.24,0.31,0.45)*bell((r-0.974)/0.009)*max(0.0,-dir.y);
    c+=vec3(1.0,0.65,0.35)*bell((r-0.959)/0.022)*bell((dir.y+0.6)/0.14)*max(0.0,-dir.x);
    // Liquid shoulder curves back toward the horizontal at the foot.
    float slope=1.49*min(1.0,length(slopes));
    vec3 wet=vec3(slopes/max(length(slopes),0.0001)*sin(slope),cos(slope));
    vec3 water=studio(reflect(vec3(0,0,-1),wet),0.06)*0.28;
    water*=0.16+0.84*smoothstep(0.0,0.56,slope);
    water*=0.38+0.62*smoothstep(0.0,0.048,second);
    water+=vec3(0.002,0.004,0.009);
    c=mix(c,water,smoothstep(-px*0.55,px*0.55,gap));
    c*=EXPOSURE*(1.0-0.12*dot(uv,uv));
    c=c/(0.74+c);
    return c;
}

void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0);
    for(int j=0;j<4;j++){
        vec2 offset=mat2(0.375,0.125,-0.125,0.375)*vec2(float(j%2)-0.5,float(j/2)-0.5)*1.414;
        c+=0.25*photograph(fragCoord+offset);
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.0);
}
