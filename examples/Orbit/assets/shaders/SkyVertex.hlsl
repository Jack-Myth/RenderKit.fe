struct V { float4 pos:SV_POSITION; float2 uv:TEXCOORD0; };
V main(float3 p:POSITION, float2 uv:TEXCOORD0) {
    V o;
    o.pos = float4(p.xy,0.99999,1);
    o.uv = uv;
    return o;
}
