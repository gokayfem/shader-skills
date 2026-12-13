// Light table | banded chalcedony
// @render time=0.35
#define AA 3
const float rind=0.88;
float cloud(vec2 p){
    return valueNoise(p)*0.54+valueNoise(2.13*p)*0.26+
           valueNoise(4.4*p)*0.13+valueNoise(9.3*p)*0.07;
}
float stone(vec2 p){
    vec2 q=p*vec2(.61,1.);
    return length(q)+.34*(cloud(p*1.8)-.5)+.05*sin(5.*p.x+3.*p.y);
}
float vein(float d,float t){
    return 1.-smoothstep(-.003,.003,opOnion(d,t));
}
// Upper envelope of intergrown quartz tips. z, normal.xy, facet edge
vec4 quartz(vec2 p){
    vec2 q=p*19. + 1.55*vec2(valueNoise(p*4.),valueNoise(p*4.+33.));
    vec4 hit=vec4(-10.);
    for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){
        vec2 id=floor(q)+vec2(i,j);
        vec3 h=hash32(id);
        vec2 v=q-id-.03-.94*h.xy;
        float a=6.283*h.z;
        vec2 axis=vec2(cos(a),sin(a));
        float slope=.55+1.25*h.x;
        vec2 tilt=.58*(hash22(id+93.)-.5);
        float face=-10.,prev=-10.;
        vec2 n=vec2(0.);
        for(int k=0;k<6;k++){
            float f=dot(axis,v);
            if(f>face){prev=face; face=f; n=axis;}
            else prev=max(prev,f);
            axis=mat2(.5,.8660254,-.8660254,.5)*axis;
        }
        float z=1.13*hash12(id+88.)-.23-face*slope-dot(tilt,v)-2.3*max(0.,face-.36);
        vec2 grad=n*(slope+2.3*step(.36,face))+tilt;
        if(z>hit.x)hit=vec4(z,grad,face-prev);
    }
    return hit;
}
vec3 druse(vec2 p,float r,vec3 light){
    vec4 hit=quartz(p);
    vec3 n=normalize(vec3(hit.yz,1.));
    vec3 v=normalize(vec3(0.,-.59,1.));
    vec3 refl=reflect(-v,n);
    float occlusion=smoothstep(-.69,.69,hit.x);
    float shadow=smoothstep(-.12,.19,hit.x+.48*light.z-quartz(p+.024*light.xy).x);
    float edge=1.-smoothstep(.0,.055,hit.w);
    float sparkle=max(0.,dot(light,refl));
    float sky=smoothstep(.48,1.,refl.y);
    // The back rim masks the high light. The near rim picks up its bounce.
    float depth=smoothstep(.115,.37,r);
    float rimShadow=1.-smoothstep(.31,.405,stone(p+.086*light.xy));
    float pocket=cloud(p*6.4);
    float caustic=smoothstep(.38,.82,pocket);
    vec3 c=vec3(.24,.39,.49)*(.05+occlusion*.44+shadow*.5*max(0.,dot(n,light)));
    c+=vec3(.8,.92,1.)*(.17*edge+1.75*sky*sky+shadow*(27.*pow(sparkle,32.)+.7*pow(sparkle,5.)));
    c+=vec3(.64,.29,.1)*smoothstep(.64,1.,refl.x);
    c*=vec3(.65,.86,1.)*(.25+1.35*rimShadow)*(.33+caustic);
    c+=vec3(.055,.16,.21)*smoothstep(.27,.35,r)*occlusion;
    return c*(.05+depth*depth)*(.42+.8*occlusion);
}
// Profile in the rough cortex changes down the cut.
float bark(vec2 p,float z){
    return stone(p)-rind+.038*(valueNoise(vec3(p,z)*21.)-.5)
           +.021*(valueNoise(vec3(p,z)*52.)-.5)+.009*(valueNoise(vec3(p,z)*122.)-.5);
}
vec3 cortex(vec2 p,float z,vec3 light){
    vec2 h=vec2(.004,0.);
    vec2 g=vec2(bark(p+h,z)-bark(p-h,z),bark(p+h.yx,z)-bark(p-h.yx,z))/.008;
    float m=valueNoise(vec3(p,z)*67.);
    vec3 n=normalize(vec3(g,.15+(bark(p,z-.004)-bark(p,z+.004))/.008));
    float k=max(0.,dot(light,n));
    return mix(vec3(.022,.012,.009),vec3(.31,.145,.058),smoothstep(.23,.83,m))*
        (.14+.12*n.z+.24*max(0.,-n.y)+k*1.9)*(.24+.76*smoothstep(0.,.09,.16-z));
}
vec3 table(vec2 p,float b,vec3 light){
    vec2 q=mat2(.9,.436,-.436,.9)*p;
    q.y+=.022*cloud(q*2.);
    float fibre=cloud(q*vec2(3.,64.));
    float wood=.34+.33*fibre+.35*cloud(q*7.)+.13*valueNoise(q*vec2(15.,176.));
    float ao=smoothstep(-.045,.14,b);
    float penumbra=smoothstep(-.13,.19,stone(p+.19*light.xy)-rind);
    return vec3(.034,.044,.053)*wood*wood*(.035+.965*ao)*(.19+.81*penumbra)*
        (.41+1.3*exp(-dot(p+vec2(.8,-.7),p+vec2(.8,-.7))));
}
vec3 photo(vec2 uv,float time){
    vec2 p=vec2(uv.x+.13*uv.y,uv.y*1.22-.22*uv.x)*1.074-vec2(.025,.056);
    vec3 light=normalize(vec3(-.88+.48*sin(time),.88,.73+.28*cos(time)));
    float r=stone(p);
    float s=bark(p,0.);
    if(s>0.){
        vec2 down=vec2(.019,.16);
        if(s<.34){
            for(int i=1;i<=32;i++){
                float u=float(i)/32.;
                if(bark(p+down*u,.16*u)<0.){
                    float low=u-.03125;
                    for(int j=0;j<5;j++){
                        float mid=.5*(low+u);
                        if(bark(p+down*mid,.16*mid)<0.)u=mid;
                        else low=mid;
                    }
                    return cortex(p+down*u,.16*u,light);
                }
            }
        }
        return table(p+down,stone(p+down)-rind,light);
    }
    float m=cloud(37.*p);
    float grain=valueNoise(p*185.);
    float x=r+.023*(m-.5)+.041*(cloud(6.*p)-.5);
    float lip=x-.355+.042*(cloud(p*22.)-.5);
    if(lip<0.)return druse(p,r,light);
    // Successive folds produce 2, 4 and 8 mineral fronts.
    float d=opOnion(x-.571,.143);
    float e=opOnion(d,.062);
    float f=opOnion(e,.024);
    float silk=valueNoise(vec2(331.*x,1.4*p.x));
    float haze=cloud(vec2(55.*x,p.y*1.6));
    float lace=vein(f,.002)+.56*vein(f-.007,.001);
    float milk=clamp(.77*vein(e,.009)+.46*lace+.93*vein(x-.367,.013),0.,1.);
    vec3 base=mix(vec3(.001,.005,.016),vec3(.012,.32,.44),pow(haze,2.)*1.5);
    base*=.16+1.57*silk;
    // Iron oxides concentrated on one growth front.
    float oxide=vein(d-.018,.011)*smoothstep(.45,.74,m+.17*grain);
    base=mix(base,vec3(.77,.32,.054),oxide);
    base=mix(base,vec3(.49,.74,.78),milk*milk);
    float iron=smoothstep(.728,.784,x+.06*(m-.5));
    base=mix(base,vec3(.68,.17,.016)*(.13+silk*silk+milk),iron);
    base+=vec3(.93,.39,.084)*vein(x-.474,.003)*smoothstep(.24,.72,cloud(4.*p));
    // Transmitted light behind the slice, scattered at milky inclusions.
    vec2 l=p-vec2(.99*cos(time),.42*sin(time));
    vec3 c=base*(.25+5.7*exp(-2.3*dot(l,l))*(1.-.6*milk));
    c+=vec3(.04,.082,.11)*haze*haze;
    float shell=s+.043+.035*(m-.5);
    if(shell>0.)c=vec3(.39,.17,.049)*(.13+grain)*smoothstep(.16,.83,m);
    // Softbox reflected in the lap and caught on both rounded edges.
    float strip=p.x+.51*p.y+.008*(m-.5)+.75*sin(time);
    float gloss=exp(-9.*strip*strip)*.085+.19*(1.-smoothstep(.025,.094,abs(strip+.26)))*smoothstep(-.42,.8,p.y);
    c+=vec3(.72,.86,1.)*gloss*(.78+.22*grain);
    float glint=strip-.58+.08*p.y;
    c+=vec3(.8,.93,1.)*.55*exp(-85.*glint*glint)*smoothstep(.29,.87,p.y);
    c+=vec3(.92,.61,.25)*oxide*grain*grain;
    float edge=min(-s,lip);
    if(edge<.014){
        vec2 h=vec2(.005,0.);
        vec2 g=vec2(bark(p+h,0.)-bark(p-h,0.),bark(p+h.yx,0.)-bark(p-h.yx,0.));
        vec3 n=normalize(vec3((lip< -s?-1.:1.)*g,.001+edge));
        c*=.3+.7*smoothstep(0.,.014,edge);
        c+=vec3(.65,.56,.49)*max(0.,dot(n,light))*(1.-smoothstep(.003,.013,edge));
    }
    return c;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0.);
    for(int i=0;i<AA;i++)for(int j=0;j<AA;j++){
        vec2 uv=(2.*(fragCoord+(vec2(i,j)+.5)/float(AA)-.5)-iResolution.xy)/iResolution.y;
        c+=tonemapAgX(photo(uv,6.2831853*fract(iTime/3.)));
    }
    fragColor=vec4(linearToSrgb(c/float(AA*AA))+ditherTPDF(fragCoord,0),1.);
}
