#include "Backdrop.hlsl"
// Stylized pool of reflected light around each plinth.
float3 pool(float2 p,float r,float3 tint) {
    float d = abs(length(p)-r);
    return tint*(0.09*exp(-d*3.8)+0.026*exp(-abs(p.x)*3-abs(p.y)*0.55));
}

float4 main(float4 pos:SV_POSITION,float2 uv:TEXCOORD0,float3 n:TEXCOORD1,float3 world:TEXCOORD2):SV_TARGET {
    float2 p = world.xz;
    float3 c = float3(0.009,0.011,0.026);
    c += pool(p,1.07,float3(1,0.32,0.07));
    c += pool(p-float2(-1.99,0.28),0.78,float3(0.02,0.76,1));
    c += pool(p-float2(1.99,0.28),0.78,float3(1,0.045,0.21));
    return float4(lerp(c,sky(normalize(world-u_rkEye.xyz)),smoothstep(3,12,length(p))),1);
}
