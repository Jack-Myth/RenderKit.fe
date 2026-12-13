float4x4 u_invViewProj;
float4 u_rkSky; // rotation in radians, intensity, linear output
float4 main(float4 pos:SV_POSITION, float2 uv:TEXCOORD0):SV_TARGET {
    float2 ndc = uv*float2(2,-2)+float2(-1,1);
    float4 a = mul(u_invViewProj,float4(ndc,0,1));
    float4 b = mul(u_invViewProj,float4(ndc,0.5,1));
    float3 d = normalize(b.xyz*a.w-a.xyz*b.w);
    float c = cos(u_rkSky.x), s = sin(u_rkSky.x);
    d.xz = float2(c*d.x+s*d.z,c*d.z-s*d.x);
    float3 color = max(0,radiance(d)*u_rkSky.y);
    if (u_rkSky.z==0) {
        color = saturate(color);
        color = lerp(color*12.92,1.055*pow(color,1/2.4)-0.055,step(0.0031308,color));
    }
    return float4(color,1);
}
