// Five inward-facing room surfaces, 4x4 diffuse patches per surface.
// The sphere participates in visibility and receives bounced light.
void roomPatch(ivec2 index,out vec3 p,out vec3 n,out vec3 albedo,out float area){
    int face=index.x/4;
    vec2 uv=(vec2(index.x%4,index.y)+0.5)/4.0;
    vec3 v=vec3(mix(-1.4,1.4,uv.x),mix(-1.0,1.3,uv.y),mix(-1.6,1.5,uv.x));
    if(face<2){
        float side=face==0?-1.0:1.0;
        p=vec3(1.4*side,v.y,v.z);n=vec3(-side,0,0);
        albedo=0.78*wallPigment(side);area=2.3*3.1/16.0;
    }else if(face<4){
        float side=face==2?-1.0:1.0;
        p=vec3(v.x,side<0.0?-1.0:1.3,mix(-1.6,1.5,uv.y));n=vec3(0,-side,0);
        albedo=side<0.0?vec3(0.22,0.225,0.23):vec3(0.72);area=2.8*3.1/16.0;
    }else{
        p=vec3(v.x,v.y,-1.6);n=vec3(0,0,1);
        albedo=0.78*vec3(0.73,0.70,0.64);area=2.8*2.3/16.0;
    }
}

// Fractional displacements in patch units. Face axes match roomPatch.
vec3 patchOffset(int face,vec2 uv){
    if(face<2) return vec3(0.0,2.3*uv.y,3.1*uv.x)*0.25;
    if(face<4) return vec3(2.8*uv.x,0.0,3.1*uv.y)*0.25;
    return vec3(2.8*uv.x,2.3*uv.y,0.0)*0.25;
}
// Project the finite patch onto the sphere silhouette. Fade the occluded
// fraction over its angular footprint instead of toggling entire texels.
float visibleFraction(vec3 p,vec3 q,float width){
    vec3 v=q-p;
    float u=clamp(dot(ORB-p,v)/max(dot(v,v),1e-8),0.0,1.0);
    float penumbra=0.001+u*width;
    return smoothstep(-penumbra,penumbra,length(p+u*v-ORB)-RADIUS);
}
vec3 softPanel(vec3 p,vec3 n){
    vec3 sum=vec3(0);
    for(int j=0;j<10;j++) for(int i=0;i<5;i++){
        vec3 q=vec3(PANEL_X-0.20+0.1*float(i),1.29,-0.95+0.1*float(j));
        sum+=vec3(11,8.8,6.7)*diffusePatchWeight(p,n,q,vec3(0,-1,0),0.01)
            *visibleFraction(p+n*0.001,q,0.093);
    }
    return sum;
}
vec3 gatherRoom(vec3 p,vec3 n){
    vec3 sum=vec3(0);
    float total=0.0;
    for(int y=0;y<4;y++) for(int x=0;x<20;x++){
        ivec2 id=ivec2(x,y);
        vec3 center,normal,albedo;float area;
        roomPatch(id,center,normal,albedo,area);
        // Integrate nearby emitters in quadrants, smoothly transitioning
        // to the center rule. A patch contributes no energy to its own plane.
        vec3 d=center-p;
        if(dot(-d,normal)<=0.00001) continue;
        float w=diffusePatchWeight(p,n,center,normal,area)
               *visibleFraction(p+n*0.002,center,0.58*sqrt(area));
        float blend=1.0-smoothstep(0.7,3.2,dot(d,d)/area);
        if(blend>0.0){
            float nearWeight=0.0;
            for(int k=0;k<4;k++){
                vec3 q=center+patchOffset(x/4,(vec2(k%2,k/2)-0.5)*0.5);
                nearWeight+=diffusePatchWeight(p,n,q,normal,0.25*area)
                           *visibleFraction(p+n*0.002,q,0.29*sqrt(area));
            }
            w=mix(w,nearWeight,blend);
        }
        if(w>0.0){
            sum+=w*texelFetch(iChannel0,id,0).rgb;
            total+=w;
        }
    }
    return sum/max(1.0,total);
}

#ifdef ROOM_RADIOSITY
// One reflected ray into the open box. Blur the lamp footprint on the
// ceiling and use one area element for the reflected diffuse wall light.
vec3 reflectedRoom(vec3 p,vec3 r,float rough){
    vec3 bound=mix(vec3(-1.4,-1,-1.6),vec3(1.4,1.3,1.5),step(vec3(0),r));
    vec3 dist=abs(bound-p)/max(abs(r),vec3(1e-6));
    float t=min(dist.x,min(dist.y,dist.z));
    vec3 q=p+t*r;
    vec3 n=vec3(0,0,1),paint=vec3(0.73,0.70,0.64);
    if(t==dist.x){n=vec3(-sign(r.x),0,0);paint=wallPigment(sign(r.x));}
    else if(t==dist.y){n=vec3(0,-sign(r.y),0);paint=vec3(0.72);}
    else if(r.z>0.0) return vec3(0.016,0.024,0.036);
    vec3 lamp=vec3(PANEL_X,1.29,-0.50);
    vec3 light=vec3(11,8.8,6.7);
    float direct=diffusePatchWeight(q,n,lamp,vec3(0,-1,0),0.5)*visibleFraction(q+0.002*n,lamp,0.42);
    float glow=0.0;
    if(n.y<0.0){
        vec2 edges=abs(q.xz-lamp.xz)-vec2(0.25,0.5);
        float blur=rough*t;
        glow=1.0-smoothstep(-blur,blur,max(edges.x,edges.y));
    }
    return paint*(0.065+light*direct)+light*glow;
}

// Two nearest jittered sites approximate a chipped seam through the ceramic.
// Three-dimensional cells stay continuous at the poles and around the back.
float fracture(vec3 p,out vec3 bevel){
    vec3 cell=floor(p);
    vec3 a=vec3(0),b=vec3(0);
    vec2 best=vec2(100);
    for(int z=-1;z<=1;z++) for(int y=-1;y<=1;y++) for(int x=-1;x<=1;x++){
        vec3 id=cell+vec3(x,y,z);
        vec3 d=id+0.13+0.74*hash33(id)-p;
        float f=dot(d,d);
        if(f<best.x){b=a;a=d;best=vec2(f,best.x);}
        else if(f<best.y){b=d;best.y=f;}
    }
    float size=max(0.001,length(a-b));
    bevel=(a-b)/size;
    return 0.5*(best.y-best.x)/size;
}

// Low frequency reflected sphere in honed stone. Integrate a small cone
// about the mirror ray. Contact stays sharp as the ray length tends to zero.
vec3 floorSheen(vec3 p,vec3 r){
    vec3 result=vec3(0);
    for(int i=0;i<12;i++){
        float angle=float(i)*2.399963;
        vec3 v=normalize(r+0.018*sqrt(float(i))*vec3(cos(angle),0,sin(angle)));
        vec2 roots=iSphere(p,v,ORB,RADIUS);
        if(roots.x>0.0){
            vec3 q=p+roots.x*v;
            vec3 normal=normalize(q-ORB);
            float w=diffusePatchWeight(q,normal,vec3(PANEL_X,1.29,-0.5),vec3(0,-1,0),0.5);
            result+=(vec3(0.13,0.119,0.106)+vec3(9,7.8,6.3)*w)*smoothstep(-1.04,-0.85,q.y);
        }else result+=reflectedRoom(p,v,0.15);
    }
    return result/12.0;
}

vec3 shadeRoom(vec2 uv){
    float phase=iTime*2.09439510239;
    vec3 ro=vec3(-0.23+0.37*sin(phase),0.36+0.11*cos(phase),2.72);
    vec3 rd=cameraRay(cameraMatrix(ro,vec3(-0.09,-0.325,-0.29),0.0),uv,3.44);
    // The camera looks into a five-sided room. Find the nearest forward plane.
    float t=(-1.6-ro.z)/rd.z;
    vec3 n=vec3(0,0,1),base=vec3(0.73,0.70,0.64);
    if(abs(rd.x)>1e-6){
        float side=sign(rd.x), wall=(side*1.4-ro.x)/rd.x;
        if(wall<t){ t=wall; n=vec3(-side,0,0); base=wallPigment(side); }
    }
    if(abs(rd.y)>1e-6){
        float plane=rd.y<0.0 ? -1.0 : 1.3;
        float wall=(plane-ro.y)/rd.y;
        if(wall<t){ t=wall; n=vec3(0,-sign(rd.y),0); base=vec3(0.72); }
    }
    vec2 sphere=iSphere(ro,rd,ORB,RADIUS);
    bool orb=sphere.x>0.0 && sphere.x<t;
    if(orb){
        t=sphere.x;n=normalize(ro+t*rd-ORB);base=vec3(0.84,0.81,0.73);
    }
    vec3 p=ro+t*rd;
    vec3 direct=softPanel(p,n);
    vec3 indirect=gatherRoom(p,n);
    float grain=gradientNoise(p*48.0);
    float grit=valueNoise(132.0*p)-0.5;
    float wash=gradientNoise(4.0*p)+0.46*gradientNoise(13.0*p)+0.21*grain;
    float gap=orb?p.y+1.0:length(p-ORB)-RADIUS;
    float contact=1.0-0.90*exp(-max(gap,0.0)*8.0);
    vec3 fill=contact*(BOUNCE*indirect*1.55+vec3(0.009,0.012,0.018));
    vec3 col;
    if(orb){
        vec3 bevel;
        vec3 site=(p-ORB)*1.85+vec3(3.65,5.28,0.12);
        site+=vec3(0.09*wash+0.012*grit,0.075*gradientNoise(p*11.0)+0.018*grain,0.03*grain);
        float edge=fracture(site,bevel);
        float metal=1.0-smoothstep(0.002,0.011,edge+0.004*wash);
        float groove=1.0-smoothstep(0.005,0.014,edge);
        vec3 bump=vec3(grain,grit,gradientNoise(p*42.0));
        vec3 normal=normalize(n+0.017*bump+metal*(0.28*bevel+0.50*bump));
        vec3 r=reflect(rd,normal);
        vec3 env=vec3(0);
        for(int k=0;k<7;k++){
            float angle=float(k)*2.399963;
            vec3 tangent=normalize(cross(r,abs(r.y)<0.95?vec3(0,1,0):vec3(1,0,0)));
            vec3 off=cos(angle)*tangent+sin(angle)*cross(tangent,r);
            env+=reflectedRoom(p,normalize(r+0.019*sqrt(float(k))*off),0.045+0.04*metal);
        }
        env/=7.0;
        float fres=pow(clamp(1.0+dot(rd,normal),0.0,1.0),5.0);
        vec3 unusedAxis;
        float craze=fracture(7.3*site+0.25*wash,unusedAxis);
        float patina=(1.0-smoothstep(0.0,0.062,craze))*smoothstep(-0.35,0.32,wash);
        vec3 ivory=(1.0-0.28*patina)*base*(0.94+0.25*wash+0.046*grit);
        vec3 glaze=ivory*(direct+fill)*(1.0-0.54*groove)+mix(0.092,0.94,fres)*env*contact;
        vec3 gilt=vec3(1.0,0.56,0.13)*(0.37*direct+fill+2.25*mix(env,vec3(dot(env,vec3(0.3,0.5,0.2))),0.46)+0.041);
        col=mix(glaze,gilt,metal);
    }else if(n.y>0.99){
        float strata=gradientNoise(p*vec3(4,1,13)+1.8*wash+0.08*grain);
        float vein=1.0-smoothstep(0.0,0.048,abs(strata+0.18));
        vec3 stone=vec3(0.24,0.245,0.25)*(0.89+0.34*wash+0.34*strata+0.20*grit+0.22*vein);
        vec3 r=reflect(rd,normalize(n+vec3(grain,0,grit)*0.027));
        float fres=0.11+0.74*pow(1.0+rd.y,5.0);
        col=stone*(direct+fill)+fres*floorSheen(p,r)*contact;
    }else{
        float pores=smoothstep(0.22,0.53,grit+grain*0.28);
        float corner=min(p.y+1.0,n.z>0.5?1.4-abs(p.x):p.z+1.6);
        float occlusion=1.0-0.54*exp(-max(corner,0.0)*30.0);
        base*=0.78+0.28*wash+0.14*grain+0.1*grit-0.25*pores;
        col=base*(direct+fill)*occlusion;
        if(n.y < -0.99 && abs(p.x-PANEL_X)<0.25 && abs(p.z+0.5)<0.5) col=vec3(11,8.8,6.7);
    }
#if DEBUG_MODE == 6
    col=4.0*indirect;
#endif
    return tonemapAgXPunchy(col*2.45);
}
#endif
