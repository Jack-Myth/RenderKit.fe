// Negative cutoffs denote opaque (-1) and source-alpha blending (-2).
float4 u_rkFlags; // cutoff, signed winding (magnitude 2 = double-sided), receiver/selection, reflection clip sign/mask weight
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

float3 displayRGB(float3 c) {
    c = saturate(c);
    return lerp(c*12.92,1.055*pow(c,1/2.4)-0.055,step(0.0031308,c));
}

float4 u_rkUV[20];
float2 mapUV(float4 uv, uint slot) {
    float4 a = u_rkUV[slot*2], b = u_rkUV[slot*2+1];
    float3 st = float3(a.w>0 ? uv.zw : uv.xy,1);
    return float2(dot(a.xyz,st),dot(b.xyz,st));
}
