// Live-edit this file while the viewer displays the UV grid.
float4 main(float4 pos:SV_POSITION, float4 uv:TEXCOORD0):SV_TARGET {
    float2 p = uv.xy*12;
    float2 w = max(fwidth(p),0.001);
    float2 edges = abs(frac(p-0.5)-0.5)/w;
    float grid = 1-saturate(min(edges.x,edges.y)-0.35);
    float checker = fmod(abs(floor(p.x)+floor(p.y)),2);
    float3 ink = lerp(float3(0.04,0.12,0.22),float3(0.04,0.55,0.52),checker);
    return float4(lerp(ink,float3(0.67,0.98,0.98),grid),1);
}
