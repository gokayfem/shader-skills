// Image: Buffer A, linear clamp, level zero. Fade both cached fields
// into procedural evaluation over two texels inside the outer edge.
vec2 alpineAtlas(vec2 p, out float weight) {
    vec2 last = vec2(textureSize(iChannel0, 0)) - 1.0;
    vec2 pixel = (p - CACHE_LOW) / (CACHE_HIGH - CACHE_LOW) * last;
    vec2 edge = min(pixel, last - pixel);
    weight = smoothstep(0.0, 2.0, min(edge.x, edge.y));
    return textureLod(iChannel0, (clamp(pixel, vec2(0), last) + 0.5) / (last + 1.0), 0.0).ra;
}

float alpineHeight(vec2 p) {
    float weight;
    float h = alpineAtlas(p, weight).x;
    if (weight >= 1.0) return h;
    return mix(alpineHeightExact(p), h, weight);
}
