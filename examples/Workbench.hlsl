// Screen-aligned backdrop with an analytic grid in model units.
float4x4 u_invViewProj;
float4 u_rkFloor; // center X, floor height, center Z, radius

float4 main(float4 pos:SV_POSITION, float2 uv:TEXCOORD0):SV_TARGET {
    float2 ndc = uv*float2(2,-2)+float2(-1,1);
    float4 p = mul(u_invViewProj,float4(ndc,0,1));
    float4 q = mul(u_invViewProj,float4(ndc,0.5,1));
    float3 d = normalize(q.xyz*p.w-p.xyz*q.w);
    float3 origin = p.xyz/p.w;
    float3 color = lerp(float3(0.009,0.014,0.024),float3(0.043,0.067,0.089),saturate(1-dot(ndc,ndc)*0.6));
    float t = (u_rkFloor.y-origin.y)/(abs(d.y)<1e-5 ? 1e-5 : d.y);
    float2 pointXZ = (origin.xz+d.xz*t-u_rkFloor.xz)/u_rkFloor.w;
    float2 cell = pointXZ*7;
    float2 width = max(fwidth(cell),1e-4);
    float2 pixel = abs(frac(cell+0.5)-0.5)/width;
    float lineMask = 1-saturate(min(pixel.x,pixel.y));
    float r = dot(pointXZ,pointXZ);
    if (t>0 && d.y<0) {
        color += float3(0.022,0.032,0.038)*lineMask*exp(-0.3*r)*saturate(1-max(width.x,width.y));
        color *= 1-0.77*exp(-2.8*r);
    }
    return float4(color,1);
}
