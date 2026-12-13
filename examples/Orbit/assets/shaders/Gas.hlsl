float4 u_seconds;
float4 u_rkEye;
float4 u_rkLightData[64];

float hash(float2 p) {
    float3 q = frac(p.xyx * float3(0.1031,0.1137,0.1379));
    q += dot(q,q.yzx+33.33);
    return frac((q.x+q.y)*q.z);
}

float noise(float2 p) {
    float2 i = floor(p);
    float2 f = frac(p);
    f = f*f*(3-2*f);
    return lerp(lerp(hash(i),hash(i+float2(1,0)),f.x),
                lerp(hash(i+float2(0,1)),hash(i+1),f.x),f.y);
}

float4 main(float4 pos:SV_POSITION, float2 uv:TEXCOORD0, float3 normal:TEXCOORD1):SV_TARGET {
    float3 n = normalize(normal);
    float3 view = normalize(u_rkEye.xyz - 1.38*n);
    float t = u_seconds.x;
    float2 p = float2(sin(uv.x*6.2831853+t*0.04)*2,uv.y*16);
    float flow = noise(p) + 0.44*noise(2.6*p+t*0.07) + 0.15*noise(7*p);
    float y = p.y + 0.73*flow;
    float small = noise(float2(p.x*0.25,17*y));
    float band = 0.5 + 0.32*sin(y*2.2)+0.15*sin(y*6.5)+0.14*small;
    float3 color = lerp(float3(0.74,0.18,0.26),float3(1,0.56,0.33),smoothstep(0.05,0.52,band));
    color = lerp(color,float3(1,0.92,0.71),smoothstep(0.52,0.99,band));
    float blue = smoothstep(0.25,0.7,noise(float2(1,y*0.59))) * smoothstep(0.78,0.94,band);
    color = lerp(color,float3(0.27,0.68,0.8),blue);
    float ndl = dot(n,-u_rkLightData[1].xyz);
    float3 shade = float3(0.17,0.12,0.28) + float3(0.97,0.93,0.84)*smoothstep(-0.48,0.92,ndl);
    float edge = 1-saturate(dot(n,view));
    float3 glow = lerp(float3(0.49,0.27,0.77),float3(1,0.89,0.6),saturate(ndl+0.2));
    return float4(color*shade + glow * (0.17*pow(edge,2)+0.64*pow(edge,6)),1);
}
