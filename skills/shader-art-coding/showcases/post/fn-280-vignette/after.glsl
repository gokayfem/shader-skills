// Last sun • silver tabby
// @render time=0.52
const float exposure = 1.25;
float fade(float a,float b,float x){return 1.0-smoothstep(a,b,x);}

// Trace the muscle strands from a variable pupil ellipse to a circular limbus.
vec3 stroma(vec2 p,float width){
    if(length(p/vec2(width,0.55))<=1.0 || length(p)>=1.0) return vec3(0.0015,0.002,0.002);
    float lo=0.0, hi=1.0;
    for(int j=0;j<10;j++){
        float mid=(lo+hi)*0.5;
        if(length(p/mix(vec2(width,0.55),vec2(1.0),mid))>1.0) lo=mid;
        else hi=mid;
    }
    float t=(hi+lo)*0.5;
    vec2 axis=p/mix(vec2(width,0.55),vec2(1.0),t);
    float w=fbm(p*12.0,4);
    float a=atan(axis.y,axis.x)+0.033*w;
    vec2 u=vec2(cos(a),sin(a));
    float rays=valueNoise(u*44.0+t*3.0);
    float fibers=valueNoise(u*143.0+t*7.0);
    float fold=t+0.09*rays+0.12*w;
    float pits=fbm(p*28.0,4);
    vec3 pigment=mix(vec3(0.49,0.215,0.038),vec3(0.29,0.078,0.012),
        fade(0.17,0.79,fold+0.4*pits));
    pigment*=exp2((rays-0.5)*3.1+(fibers-0.5)*1.65+2.6*pits);
    pigment*=1.0-0.7*exp(-42.0*abs(fold-0.42));
    pigment*=smoothstep(0.0,0.13,t)*fade(0.81,1.01,t+0.08*w);
    float crypt=abs(fold-0.33+0.1*pits);
    pigment*=1.0+1.6*exp(-60.0*crypt);
    pigment+=vec3(0.32,0.115,0.012)*exp(-55.0*abs(t-0.075))*rays;
    pigment*=smoothstep(0.0,0.025,t)*fade(0.94,1.0,t);
    return pigment+vec3(0.0015,0.002,0.002);
}

// Direction and bend belong to the root. Moving the camera cannot shear a hair.
vec3 coat(vec2 p,float edge){
    float tuft=fbm(p*vec2(4.0,8.0),4);
    vec3 dye=vec3(0.046,0.041,0.039);
    float blur=smoothstep(0.22,1.25,edge);
    vec3 pile=0.25*dye;
    for(int k=0;k<7;k++){
        vec2 offset=vec2(12.81,17.32)*float(k);
        vec2 q=p*13.0+offset;
        for(int y=-2;y<=2;y++)for(int x=-2;x<=2;x++){
            vec2 id=floor(q)+vec2(x,y);
            vec2 h=hash22(id);
            vec2 root=(id+h-offset)/13.0;
            vec2 d=q-id-h;
            vec2 dir=normalize(vec2(0.65+abs(root.x),1.22*root.y-0.34*root.x)+
                0.38*(h-0.5)+0.28*sin(root.yx*7.0));
            float s=dot(d,dir)/(1.18+0.72*h.y);
            float b=abs(dot(d,vec2(-dir.y,dir.x))+0.24*s*s*(h.x-0.35));
            float size=0.05-0.018*s;
            float soft=0.041+0.098*blur;
            float strand=fade(-soft,soft,b-size)*fade(0.55,1.0,abs(s));
            float sheen=0.12+1.8*h.x*h.x+1.45*exp(-28.0*pow(abs(s-h.y+0.35),2.0));
            if(strand>0.0001){
                float stripe=abs(root.y-0.68*root.x+0.085*sin(root.x*6.0));
                float silver=smoothstep(0.08,0.39,stripe)*fade(1.08,1.65,length(root));
                silver=max(silver,0.54*smoothstep(0.0,1.0,sin(7.0*root.x+3.0*root.y)));
                vec3 fiber=mix(dye,vec3(0.85,0.79,0.69),silver);
                pile=mix(pile,fiber*sheen,strand*0.92);
            }
        }
    }

    vec3 key=vec3(2.45,1.27,0.52)*smoothstep(-0.17,1.2,p.y-0.65*p.x);
    return max(0.28,0.82+0.68*tuft)*pile*(key+vec3(0.13,0.20,0.29))*smoothstep(0.045,0.25,edge);
}

// Curved sky reflection broken by overhanging branches.
vec3 glass(vec3 r,float sun){
    vec2 q=r.xy/(1.24+r.z);
    float woods=fbm(q*9.0,6);
    float gap=smoothstep(-0.06,0.03,q.y-0.05+0.18*woods);
    gap*=fade(0.14,0.37,q.y+0.32*woods-0.18*q.x);
    float canopy=fbm(q*45.0,4)+woods*0.85;
    gap*=smoothstep(-0.28,0.07,canopy+0.12-abs(q.x)*0.36);
    // Two soft silhouettes crossing the reflected clearing.
    float branch=q.y-0.19-0.32*q.x-0.19*q.x*q.x+0.012*woods;
    gap*=smoothstep(0.002,0.012,abs(branch));
    gap*=smoothstep(0.0,0.007,abs(branch-0.55*(q.x+0.045))+max(0.0,q.x+0.045));
    vec2 d=q-vec2(-0.235,0.163);
    float rr=dot(d,d);
    vec3 sky=vec3(0.085,0.16,0.26)*(0.12+0.88*gap)*smoothstep(-0.15,0.22,r.y);
    vec3 light=vec3(1.0,0.64,0.29)*(0.004/(rr+0.002)+18.0*fade(0.013,0.024,sqrt(rr)));
    return sky+light*(0.18+gap)*sun;
}

vec3 photograph(vec2 uv,float phase,float focal){
    vec2 p=uv*(1.085+0.13/focal)+vec2(0.07,-0.01);
    p.y-=0.16*p.x;
    float sun=0.7+0.3*cos(phase-0.4);
    float fold=fbm(p*8.0,4);
    float pores=fbm(p*63.0,3);
    float y=p.y+0.092*p.x*p.x+0.035*cos(phase-0.62);
    float edge=sqrt(y*y+0.005)-0.745+(0.385+0.044*y)*p.x*p.x+0.021*fold+0.004*pores;
    vec3 col=vec3(0.0);
    if(edge<0.012){
        vec2 g=p-vec2(0.105*sin(phase),0.036*cos(phase));
        float radius=length(g);
        vec3 n=normalize(vec3(g,sqrt(max(0.04,1.75-dot(g,g)))));
        vec3 view=normalize(vec3(-uv,focal));
        vec3 r=reflect(-view,n);
        col=stroma(g*(0.92+0.08*radius),0.205-0.102*cos(phase-0.96));
        float beam=smoothstep(-0.43,0.62,g.x*0.69-g.y+0.11*fold);
        col*=0.11+sun*beam*(1.72+3.6*exp(-32.0*(radius-0.76)*(radius-0.76)));
        col+=glass(r,sun);
        col*=fade(-0.14-0.26*max(y,0.0),0.01,edge);
        // Wet meniscus follows the lower rim.
        float line=exp(-185.0*abs(edge+0.025+0.009*fold));
        col+=vec3(0.72,0.82,1.0)*line*fade(-0.62,0.0,y)*max(0.0,0.36+pores+fold);
    }
    if(edge>-0.012){
        float lip=edge+0.008*pores;
        float roll=exp(-980.0*(lip-0.042)*(lip-0.042));
        vec3 skin=vec3(0.068,0.039,0.032)*(0.55+0.42*pores+0.25*fold);
        skin+=vec3(0.21,0.23,0.26)*roll*max(0.0,0.29+0.52*pores+0.62*fold)*clamp(0.45-y,0.1,1.0);
        vec3 fur=coat(p,edge);
        vec3 lid=mix(skin,fur,smoothstep(0.042,0.15,lip+0.045*fold));
        col=mix(col,lid,smoothstep(-0.01,0.01,edge));
    }
    return max(col,vec3(0.0));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float phase=6.2831853*mod(iTime,3.0)/3.0;
    // Lens in screen half-heights. Keep positive.
    float focal=1.85-0.75*cos(phase);
    vec3 sum=vec3(0.0);
    for(int i=0;i<4;i++){
        vec2 uv=(2.0*(fragCoord+aaOffset(i))-iResolution.xy)/iResolution.y;
        vec3 hdr=photograph(uv,phase,focal)*exposure;
        hdr*=vignette(uv,focal);
        sum+=tonemapAgX(hdr);
    }
    fragColor=vec4(linearToSrgb(sum*0.25)+ditherTPDF(fragCoord,0),1.0);
}
