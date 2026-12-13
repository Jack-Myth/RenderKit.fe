Texture2D baseMap : register(t0);
SamplerState s_rkMap : register(s0);
float4 u_rkColor, u_rkSurface, u_rkEye, u_rkScene;

float4 main(float4 pos:SV_POSITION, float4 uv:TEXCOORD0, float3 normal:TEXCOORD1,
            float3 world:TEXCOORD2, float4 color:COLOR0,float4 tangent:TEXCOORD3,
#ifdef RK_INSTANCE
            nointerpolation float orientation:TEXCOORD4,
#endif
            bool front:SV_IsFrontFace) : SV_TARGET {
#ifdef RK_INSTANCE
    if (orientation<0) front = !front;
#endif
    float4 texel = baseMap.Sample(s_rkMap,mapUV(uv,1));
    float alpha = coverage(texel.a*color.a*u_rkColor.a,front);
    float3 base = baseColor(texel.rgb,u_rkColor.rgb,color.rgb);
    float3 result = base;
    if (u_rkSurface.z < 0.5) {
        float3 n = normal * rsqrt(max(dot(normal,normal),1e-8));
        if (backFace(front)) n = -n;
        float3 v = normalize(u_rkEye.xyz - world * u_rkEye.w);
        float gloss = saturate(u_rkSurface.x);
        float rim = pow(1-saturate(dot(n,v)),3);
        float3 fill = lerp(float3(0.18,0.12,0.19),float3(0.46,0.54,0.71),n.y*0.5+0.5);
        result = base*fill + (0.04+gloss*0.4)*rim*float3(0.47,0.76,1);
        [loop] for (int i=0; i<int(u_rkLights.x); ++i) {
            float3 l;
            float3 radiance = incident(i,world,n,u_rkFlags.z,l);
            float3 h = (l+v)*rsqrt(max(dot(l+v,l+v),1e-8));
            float spec = pow(saturate(dot(n,h)),lerp(12,120,gloss));
            result += (base+gloss*spec)*saturate(dot(n,l))*radiance;
        }
        if (u_rkLights.y>0) return float4(shadowDebug(world,n,u_rkFlags.z),alpha);
    }
    result += base * u_rkSurface.y;
    return float4(u_rkScene.x > 0 ? result : pow(saturate(result),1/2.2),alpha);
}
