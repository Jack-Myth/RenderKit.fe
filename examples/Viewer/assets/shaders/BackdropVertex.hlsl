struct Vertex { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; };
Vertex main(float3 p:POSITION, float2 uv:TEXCOORD0) {
    Vertex o;
    o.pos = float4(p.xy,0.999999,1);
    o.uv = uv;
    return o;
}
