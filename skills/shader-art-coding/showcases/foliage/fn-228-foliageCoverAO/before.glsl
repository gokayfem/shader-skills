// New baseline — a pressure wave along a strip of short turf.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float phase = 6.2831853*fract(iTime/3.0);
    float distanceToTrail = abs(p.y-0.27*sin(2.6*p.x));
    float pressure = 0.7+0.3*cos(3.0*p.x-phase);
    float contactWeight = pressure*(1.0-smoothstep(0.08,0.32,distanceToTrail));
    float minAO = 0.16;
    float ao = foliageCoverAO(contactWeight, minAO);
    vec3 turf = vec3(0.19,0.37,0.055)*(0.6+0.8*valueNoise(p*vec2(125,55)));
    fragColor = vec4(linearToSrgb(turf*ao),1.0);
}
