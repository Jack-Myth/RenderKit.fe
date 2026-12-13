Texture2D baseMap : register(t0);
SamplerState s_rkMap : register(s0);
float4 u_rkColor;

float4 main(float4 pos:SV_POSITION,float4 uv:TEXCOORD0,float3 normal:TEXCOORD1,
            float3 world:TEXCOORD2,float4 color:COLOR0,float4 tangent:TEXCOORD3,
#ifdef RK_INSTANCE
            nointerpolation float orientation:TEXCOORD4,
#endif
            bool front:SV_IsFrontFace) : SV_TARGET {
#ifdef RK_INSTANCE
    if (orientation<0) front = !front;
#endif
    float a = baseMap.Sample(s_rkMap,mapUV(uv,0)).a*color.a*u_rkColor.a;
    coverage(a,front);
    return 0;
}
