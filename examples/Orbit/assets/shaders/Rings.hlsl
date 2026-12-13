float4 u_rkLightData[64];

float4 main(float4 pos:SV_POSITION, float2 uv:TEXCOORD0, float3 normal:TEXCOORD1, float3 world:TEXCOORD2):SV_TARGET {
    float2 p = (uv-0.5)*5.8;
    float r = length(p);
    clip(min(r-1.76,2.79-r));
    clip(abs(r-2.46)-0.042);
    clip(abs(r-2.68)-0.014);
    clip(abs(r-1.88)-0.009);
    float detail = 0.6+0.16*cos(r*34)+0.15*cos(r*98)+0.09*sin(r*206);
    float3 tint = lerp(float3(0.49,0.64,0.91),float3(1,0.86,0.68),smoothstep(1.76,2.38,r));
    if (r > 2.5) tint = float3(0.62,0.84,1);
    if (r > 2.71) tint = float3(1,0.64,0.37);
    // Project the planet's shadow into the inclined ring plane.
    float3 toSun = -u_rkLightData[1].xyz;
    float3 nearest = world + toSun * max(0,-dot(world,toSun));
    float shadow = smoothstep(1.25,1.45,length(nearest));
    return float4(tint * (0.54+detail*0.56) * lerp(float3(0.36,0.23,0.42),1,shadow),1);
}
