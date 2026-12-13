// New baseline — one bare XZ torus, orthographic view.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float a = 0.76 + 0.12 * sin(TAU * fract(iTime / 3.0) + 0.36);
    vec3 v = vec3(0.0, sin(a), cos(a));
    vec3 p = 2.0*v + 1.37*vec3(uv.x, uv.y*v.z, -uv.y*v.y);
    vec3 col = vec3(0.046, 0.07, 0.1);
    for (int i=0; i<90; ++i) {
        float d = sdTorus(p, vec2(1.0, 0.31));
        if (d < 0.0004) {
            vec2 radial = normalize(p.xz);
            vec3 n = normalize(p - vec3(radial.x, 0.0, radial.y));
            float diffuse = max(dot(n, normalize(vec3(-0.6, 0.9, 0.4))), 0.0);
            col = vec3(0.95, 0.115, 0.02)*(0.17 + 0.83*diffuse);
            break;
        }
        p -= v*d;
        if (dot(p,v) < -1.4) break;
    }
    fragColor = vec4(linearToSrgb(col), 1.0);
}
