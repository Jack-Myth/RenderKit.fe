float4 u_rkEye;

float3 sky(float3 dir) {
    float3 color = float3(0.003,0.005,0.016);
    color += float3(0.005,0.048,0.082)*exp(-abs(dir.x+0.35)*7-abs(dir.y+0.09)*14);
    color += float3(0.082,0.008,0.055)*exp(-abs(dir.x-0.35)*7-abs(dir.y+0.09)*14);
    color += float3(0.047,0.019,0.011)*exp(-length(dir.xy+float2(0,0.08))*10);
    return color;
}
