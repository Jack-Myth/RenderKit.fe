// Small crests in the water surrounding the miniature.
float4 u_tide;
float2 hash(float2 p) {
    return frac(sin(float2(dot(p,float2(127.1,311.7)),dot(p,float2(269.5,183.3))))*43758.54);
}
float4 main(float4 pos:SV_POSITION,float4 uv:TEXCOORD0,float3 normal:TEXCOORD1,float3 world:TEXCOORD2):SV_TARGET {
    float2 p = world.xz;
    float r = length(p);
    float t = u_tide.x;
    float3 blue = lerp(float3(0.012,0.047,0.115),float3(0.002,0.006,0.027),smoothstep(3,15,r));
    float2 q = float2(dot(p,float2(0.89,-0.46)),dot(p,float2(0.46,0.89)));
    blue += float3(0.009,0.025,0.036)*exp(-abs(q.x+4)*0.55);
    q *= float2(1.3,3.5);
    float2 seed = hash(floor(q));
    float2 d = frac(q)-0.2-seed*0.6;
    float pulse = sin(t*1.3+seed.y*70);
    float crest = exp(-80*d.x*d.x-570*d.y*d.y);
    blue += float3(0.12,0.44,0.58)*crest*(0.55+0.45*pulse)*pow(seed.x,5);
    return float4(blue*smoothstep(3.3,4.1,r),1);
}
