float hash(float2 p) {
    float3 q = frac(p.xyx * float3(0.1031,0.1137,0.1379));
    q += dot(q, q.yzx + 33.33);
    return frac((q.x + q.y) * q.z);
}

float4 main(float4 pos:SV_POSITION, float2 uv:TEXCOORD0):SV_TARGET {
    float2 p = (uv-0.5) * float2(1.58,1);
    float2 cell = floor(p*28);
    float2 f = frac(p*28)-0.5;
    float seed = hash(cell);
    f -= 0.72 * (float2(hash(cell+24),hash(cell-41))-0.5);
    float dist = length(f);
    float star = (1-smoothstep(0.006,0.038,dist)) * pow(seed,4);
    float flare = exp(-80*min(abs(f.x),abs(f.y))-13*dist) * step(0.985,seed);
    float3 sky = float3(0.017,0.028,0.088);
    sky += float3(0.05,0.18,0.28)*exp(-6*dot(p+0.16,p+0.16));
    sky += float3(0.19,0.05,0.16)*exp(-9*dot(p-0.16,p-0.16));
    return float4(sky + (star+flare)*float3(0.88,0.95,1),1);
}
