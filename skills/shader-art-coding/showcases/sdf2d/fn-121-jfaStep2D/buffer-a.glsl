// Native JFA host, Buffer A, RGBA32F nearest, 256 square, feedback on channel 0.
void mainImage(out vec4 color, in vec2 coord) {
    ivec2 p = ivec2(coord), size = ivec2(iResolution.xy);
    if(iFrame==0) {
        vec2 id = floor(coord/23.0);
        vec2 site = floor(23.0*(id+0.15+0.70*hash22(id)))+0.5;
        float side = coord.y < 128.0+24.0*sin(coord.x*0.05) ? -1.0 : 1.0;
        color = vec4(site,float(all(equal(coord,site))),side);
    } else if(iFrame<=7) {
        color = jfaStep2D(iChannel0,p,size,128>>(iFrame-1));
    } else {
        // Hold the four interleaved subgrids. Image performs the decisive unit jump.
        color = texelFetch(iChannel0,p,0);
    }
}
