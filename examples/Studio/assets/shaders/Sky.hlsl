#include "Backdrop.hlsl"
float4 main(float4 p:SV_POSITION,float2 uv:TEXCOORD0,float3 n:TEXCOORD1,float3 w:TEXCOORD2):SV_TARGET {
    return float4(sky(normalize(w-u_rkEye.xyz)),1);
}
