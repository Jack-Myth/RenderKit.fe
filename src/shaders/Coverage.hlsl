// Negative cutoffs denote opaque (-1) and source-alpha blending (-2).
float4 u_rkFlags; // cutoff, signed winding (magnitude 2 = double-sided), receive shadow, UV1 mask
bool backFace(bool front) {
    // glTF's CCW faces have SV_IsFrontFace=false with the default D3D rasterizer.
    return front == (u_rkFlags.y > 0);
}
float coverage(float alpha, bool front) {
    if (abs(u_rkFlags.y) == 1 && backFace(front)) discard;
    if (u_rkFlags.x >= 0) clip(alpha-u_rkFlags.x);
    return u_rkFlags.x == -2 ? saturate(alpha) : 1;
}

float3 srgbToLinear(float3 c) {
    return lerp(c/12.92,pow((c+0.055)/1.055,2.4),step(0.04045,c));
}
float3 baseColor(float3 texel, float3 factor, float3 vertex) {
    return srgbToLinear(texel)*srgbToLinear(saturate(factor))*vertex;
}

float2 mapUV(float4 uv, uint mask) {
    return ((uint)u_rkFlags.w & mask) != 0 ? uv.zw : uv.xy;
}
