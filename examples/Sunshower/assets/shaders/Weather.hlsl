// Common animation clock. x = seconds, y = rain, z = rainbow, w = beacon.
float4 u_weather;
#define T u_weather.x
struct V {
    // Avoid backend-dependent contraction on thin silhouettes and wave edges.
    precise float4 pos:SV_POSITION;
    float4 uv:TEXCOORD0;
    float3 n:TEXCOORD1;
    float3 p:TEXCOORD2;
    float4 col:COLOR0;
};
float gust(float2 p) {
    float f = frac((T-9.0+.235*p.x-.175*p.y)/30.0)-.5;
    return exp(-290*f*f);
}
float sunlight(float2 p) {
    float s = .62+.38*sin(.33*T+.29*p.x-.32*p.y);
    return (1-.45*pow(1-s,2))*(1-.64*u_weather.w);
}
float hash(float2 p) {
    // The fractional hash amplifies even one ULP of rounding error.
    precise float3 q=frac(p.xyx*.1031);
    q+=dot(q,q.yzx+33.33);
    precise float h=(q.x+q.y)*q.z;
    return frac(h);
}
float noise(float2 p) {
    float2 a=floor(p), b=frac(p);
    b=b*b*(3-2*b);
    return lerp(lerp(hash(a),hash(a+float2(1,0)),b.x),
                lerp(hash(a+float2(0,1)),hash(a+1),b.x),b.y);
}
