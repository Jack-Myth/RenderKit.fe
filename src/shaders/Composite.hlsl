Texture2D source : register(t0);
Texture2D nearGlow : register(t1);
Texture2D farGlow : register(t2);
SamplerState s_rkSource : register(s0);
SamplerState s_rkNear : register(s1);
SamplerState s_rkFar : register(s2);
float4 u_rkOutput; // exposure, bloom strength, inverse width, inverse height

float4 main(float4 pos:SV_POSITION,float2 uv:TEXCOORD0):SV_TARGET {
    float4 scene = source.SampleLevel(s_rkSource,uv,0);
    float3 c = scene.rgb;
    if (u_rkOutput.y > 0) {
        float2 a = u_rkOutput.zw;
        float2 b = min(4*a,0.5);
        c += u_rkOutput.y*(0.55*nearGlow.SampleLevel(s_rkNear,clamp(uv,a,1-a),0).rgb +
                           0.45*farGlow.SampleLevel(s_rkFar,clamp(uv,b,1-b),0).rgb);
    }
    // ACES filmic approximation followed by the sRGB transfer function.
    c = clamp(c*u_rkOutput.x,0,65504);
    c = saturate((c*(2.51*c+0.03))/(c*(2.43*c+0.59)+0.14));
    float3 srgb = lerp(c*12.92,1.055*pow(c,1/2.4)-0.055,step(0.0031308,c));
    return float4(srgb,scene.a);
}
