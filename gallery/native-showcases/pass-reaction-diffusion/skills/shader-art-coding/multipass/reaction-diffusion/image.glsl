// Image channel 0 = current Buffer A, linear, clamp. DEBUG_MODE 3 displays the two concentrations.
#define DEBUG_MODE 0

// Positive cubic B-spline. Group the four weights per axis into two
// bilinear reads so the relief stays smooth even on a magnified grid.
vec4 splinePairs(float x){
    float y=1.0-x;
    vec4 w=vec4(y*y*y,4.0-6.0*x*x+3.0*x*x*x,4.0-6.0*y*y+3.0*y*y*y,x*x*x)/6.0;
    vec2 s=w.xz+w.yw;
    return vec4(vec2(-1,1)+w.yw/s,s);
}
float surfaceB(vec2 p,vec2 texel){
    vec2 i=floor(p-0.5)+0.5;
    vec4 x=splinePairs(p.x-i.x),y=splinePairs(p.y-i.y);
    vec4 a=(i.xyxy+vec4(x.x,y.x,x.y,y.y))*texel.xyxy;
    return mix(mix(texture(iChannel0,a.xy).g,texture(iChannel0,a.zy).g,x.w),
               mix(texture(iChannel0,a.xw).g,texture(iChannel0,a.zw).g,x.w),y.w);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=fragCoord/iResolution.xy;
    vec2 size=vec2(textureSize(iChannel0,0));
    vec2 p=uv*size,texel=1.0/size;
    vec2 state=texture(iChannel0,uv).rg;
#if DEBUG_MODE == 3
    fragColor=vec4(linearToSrgb(tonemapNeutral(vec3(state,0.0))),1.0);
#else
    float px=max(size.x/iResolution.x,size.y/iResolution.y);
    float b=surfaceB(p,texel);
    vec2 dx=vec2(.5,0.);
    vec2 grad=vec2(surfaceB(p+dx,texel)-surfaceB(p-dx,texel),
                   surfaceB(p+dx.yx,texel)-surfaceB(p-dx.yx,texel));
    float shadowB=texture(iChannel0,(p+vec2(-2.7,2.1))*texel).g;
    float pore=state.x;
    // Amber gel on a mineral bed. All lengths in simulation texels.
    vec3 key=normalize(vec3(-0.78,0.61,0.62));
    float cloud=valueNoise(p*0.19);
    mat2 rot=mat2(.8,.6,-.6,.8);
    vec3 grit=valueNoiseD(rot*p*1.25);
    vec3 dust=valueNoiseD(rot*rot*p*3.45);
    float fine=1.0-smoothstep(0.13,0.38,px);
    float sediment=mix(grit.x,dust.x,0.62*fine);
    float body=smoothstep(.115,.23,b);
    float foot=smoothstep(.012,.14,b);
    float crown=smoothstep(.24,.397,b);
    float occlusion=exp(-5.5*max(shadowB-b-.055,0.0));
    vec2 textureSlope=grit.yz*rot*.023+dust.yz*rot*rot*(.034*fine);
    vec3 n=normalize(vec3(-9.2*grad+textureSlope*(1.0-.8*foot),1.0));
    vec3 r=reflect(vec3(0,0,-1),n);
    float lit=max(dot(n,key),0.0);
    float pool=exp(-2.4*dot(uv-vec2(.32,.68),uv-vec2(.32,.68)));
    vec3 bed=mix(vec3(.003,.011,.022),vec3(.01,.14,.154),cloud*cloud);
    bed*=0.42+1.1*sediment+0.35*pore;
    vec3 lagoon=mix(bed,vec3(.009,.31,.24)*(.6+.9*sediment),foot);
    vec3 amber=mix(vec3(.83,.18,.023),vec3(1.0,.59,.18),crown);
    vec3 albedo=mix(lagoon,amber,body);
    vec3 col=albedo*(.06+.145*n.z+.07*cloud+1.48*lit*occlusion)*(.32+.96*pool);
    // Internal scatter, bright meniscus and suspended mineral flecks.
    float edge=exp(-abs(b-.185)*51.);
    col+=vec3(.023,.45,.37)*foot*(1.-body)*(.06+.23*occlusion);
    col+=vec3(1.,.53,.135)*edge*(.12+.82*lit);
    col+=vec3(.92,.24,.022)*body*(.036+.55*sediment*cloud);
    // Tiny gas inclusions. Keep each sphere inside its cell with space
    // for the AA footprint and fade populations below pixel resolution.
    vec2 cell=rot*p*.43+grad*.19;
    vec3 seed=hash32(floor(cell));
    vec2 delta=fract(cell)-mix(vec2(.32),vec2(.68),seed.xy);
    float radius=.036+.135*pow(seed.z,4.0);
    float aa=px*.26;
    float cover=(1.0-smoothstep(radius-aa,radius+aa,length(delta)))
                *smoothstep(.28,1.15,1.5*radius/px)*smoothstep(.34,.7,seed.z);
    vec2 xy=delta*rot/radius;
    vec3 sphere=normalize(vec3(xy,sqrt(max(.001,1.0-dot(xy,xy)))));
    float caustic=pow(max(dot(sphere,vec3(.38,-.48,.79)),0.0),7.0);
    float glint=pow(max(dot(sphere,vec3(-.38,.48,.79)),0.0),14.0);
    col=mix(col,col*(.28+1.7*caustic)+vec3(glint*1.4),cover*(.56-.36*foot+.68*body)*smoothstep(.25,.72,cloud));
    col+=vec3(1.,.75,.32)*smoothstep(.78,.98,sediment)*(.03+.28*body)*fine;
    // Softbox in reflection space and cyan grazing strip.
    vec3 axis=normalize(vec3(-.51,.54,.68));
    vec3 wide=normalize(cross(axis,vec3(0,0,1)));
    vec3 narrow=cross(wide,axis);
    vec2 q=vec2(dot(r,wide),dot(r,narrow));
    float box=exp(-3.6*q.x*q.x-45.*q.y*q.y)*smoothstep(.35,.75,dot(axis,r));
    float sheen=pow(max(dot(axis,r),0.),8.);
    float rim=pow(max(dot(r,normalize(vec3(.7,-.41,.18))),0.),26.);
    col+=(vec3(1.,.947,.82)*(3.25*box+.48*sheen)*occlusion*(.32+pool)
         +vec3(.31,.81,1.)*.83*rim)*(.008+.992*smoothstep(.06,.21,b));
    fragColor=vec4(linearToSrgb(tonemapNeutral(col))+ditherTPDF(fragCoord,0),1.);
#endif
}
