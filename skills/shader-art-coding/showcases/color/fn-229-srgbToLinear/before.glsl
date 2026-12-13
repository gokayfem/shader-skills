// New baseline — picked pencil lacquer swatches under a moving light.
// @render time=0.3
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 uv=fragCoord/iResolution.xy;
    vec3 pick=uv.x<0.333 ? vec3(.035,.37,.55) :
              uv.x<.667 ? vec3(.91,.15,.22) : vec3(1.,.68,.05);
    vec3 albedo=srgbToLinear(pick);
    float x=uv.x-.5-.42*sin(6.2831853*fract(iTime/3.));
    float light=.08+.92*exp(-8.*x*x);
    fragColor=vec4(linearToSrgb(albedo*light),1.);
}
