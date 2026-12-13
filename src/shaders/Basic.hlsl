Texture2D baseMap : register(t0);
SamplerState s_rkMap : register(s0);
float4x4 u_view;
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
    float2 coord = mapUV(uv,0);
    if (u_rkSurface.z==2) {
        float3 n = normalize(mul((float3x3)u_view,normal));
        float3 v = normalize(mul((float3x3)u_view,u_rkEye.xyz-world*u_rkEye.w));
        float3 x = normalize(float3(v.z,0,-v.x));
        coord = float2(dot(x,n),-dot(cross(v,x),n))*0.495+0.5;
    }
    float4 texel = baseMap.Sample(s_rkMap,coord);
    if (u_rkFlags.w!=0) clip((world.y-u_rkAir[5].z)*u_rkFlags.w);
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
        [loop] for (int i=0; i<min(16,int(u_rkLights.x)); ++i) {
            if (u_rkLightData[4*i].w==3) { result += base*hemisphere(i,n); continue; }
            int layerIndex;
            float visibility = shadowAt(i,world,n,u_rkFlags.z,layerIndex);
            [loop] for (int j=0;j<samplesForLight(i);++j) {
                float3 l;
                float3 radiance = incident(i,j,world,n,l)*visibility;
                float3 h = (l+v)*rsqrt(max(dot(l+v,l+v),1e-8));
                float spec = pow(saturate(dot(n,h)),lerp(12,120,gloss));
                float nl = saturate(dot(n,l));
                if (u_rkSurface.w>=2) {
                    nl = round(nl*(u_rkSurface.w-1))/(u_rkSurface.w-1);
                    spec = step(0.5,spec);
                }
                result += (base+gloss*spec)*nl*radiance;
            }
        }
        if (u_rkLights.y>0) return float4(shadowDebug(world,n,u_rkFlags.z),alpha);
    }
    result += base * u_rkSurface.y;
    result = aerial(result,world);
    return float4(u_rkScene.x > 0 ? result : displayRGB(result),alpha);
}
