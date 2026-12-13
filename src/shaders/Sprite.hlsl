Texture2D sprite : register(t0);
SamplerState s_rkSprite : register(s0);
float4 u_rkPrimitive, u_rkScene;
float4 main(float4 pos:SV_POSITION, float2 uv:TEXCOORD0, float4 tint:COLOR0):SV_TARGET {
    float4 texel = sprite.SampleLevel(s_rkSprite,uv,0);
    float3 rgb = texel.rgb;
    rgb = lerp(rgb/12.92,pow((rgb+0.055)/1.055,2.4),step(0.04045,rgb))*tint.rgb;
    float a = saturate(texel.a*tint.a);
    if (u_rkPrimitive.z>0) {
        float2 d = uv*2-1;
        a *= pow(saturate(1-dot(d,d)),3);
    }
    if (u_rkScene.x==0) {
        rgb = saturate(rgb);
        rgb = lerp(rgb*12.92,1.055*pow(rgb,1/2.4)-0.055,step(0.0031308,rgb));
    }
    if (u_rkPrimitive.y>0) rgb *= a;
    return float4(rgb,a);
}
