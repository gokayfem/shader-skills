// New baseline — equal air columns, full azimuth. The dot marks the light.
// Compare forward (dot), sideways (quarter width away) and backward.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    float az = 2.0 * PI * (uv.x - 0.5);
    float el = (uv.y - 0.5) * PI;
    vec3 view = vec3(cos(el)*sin(az),sin(el),cos(el)*cos(az));
    float a = 0.9 * sin(2.0 * PI * fract(iTime / 3.0));
    vec3 sun = vec3(sin(a),0.0,cos(a));
    float mu = dot(view,sun);
    vec3 air = vec3(0.58,1.35,3.31) * 2.4 * phaseRayleigh(mu);
    fragColor = vec4(linearToSrgb(mix(air,vec3(1.0),smoothstep(0.9994,0.99965,mu))),1.0);
}
