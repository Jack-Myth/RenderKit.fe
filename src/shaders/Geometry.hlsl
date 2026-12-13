Texture2D baseMap : register(t0);
SamplerState s_rkMap : register(s0);
float4 u_rkColor;

float4x4 u_view;
float4 u_rkVelocity;

float4 main(float4 pos:SV_POSITION,float4 uv:TEXCOORD0,float3 normal:TEXCOORD1,
            float3 world:TEXCOORD2,float4 color:COLOR0,float4 tangent:TEXCOORD3,
#ifdef RK_INSTANCE
            nointerpolation float orientation:TEXCOORD4,
#endif
#ifdef RK_MOTION
            float4 prior:TEXCOORD5, float oldDepth:TEXCOORD6,
#endif
            bool front:SV_IsFrontFace) : SV_TARGET {
#ifdef RK_INSTANCE
    if (orientation<0) front = !front;
#endif
    float a = baseMap.Sample(s_rkMap,mapUV(uv,0)).a*color.a*u_rkColor.a;
    coverage(a,front);
#ifdef RK_MASK
    return float4(u_rkFlags.zw,0,1);
#elif defined(RK_MOTION)
    if (prior.w<=0 || u_rkVelocity.z==0) return 0;
    float2 prevUV = prior.xy/prior.w*float2(0.5,-0.5)+0.5;
    return float4(pos.xy*u_rkVelocity.xy-prevUV,oldDepth,1);
#else
    float3 n = mul((float3x3)u_view,normal);
    n *= rsqrt(max(dot(n,n),1e-12));
    return float4(backFace(front) ? -n : n,-mul(u_view,float4(world,1)).z);
#endif
}
