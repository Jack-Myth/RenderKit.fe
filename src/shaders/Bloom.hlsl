Texture2D source : register(t0);
SamplerState s_rkSource : register(s0);
float4 u_rkParams; // offset in UV, threshold (negative disables extraction), soft knee

float3 tap(float2 uv) {
    float3 c = source.SampleLevel(s_rkSource,clamp(uv,abs(u_rkParams.xy)*0.5,1-abs(u_rkParams.xy)*0.5),0).rgb;
    if (u_rkParams.z < 0) return c;
    float peak = max(c.r,max(c.g,c.b));
    float d = peak-u_rkParams.z;
    float soft = clamp(d+u_rkParams.w,0,2*u_rkParams.w);
    soft = soft*soft/(4*u_rkParams.w+1e-5);
    return min(c*(max(soft,d)/max(peak,1e-5)),32);
}

float4 main(float4 pos:SV_POSITION,float2 uv:TEXCOORD0):SV_TARGET {
    float2 d = u_rkParams.xy;
    float3 blurred = tap(uv)*0.227027;
    blurred += (tap(uv+1.384615*d)+tap(uv-1.384615*d))*0.316216;
    blurred += (tap(uv+3.230769*d)+tap(uv-3.230769*d))*0.070270;
    return float4(blurred,1);
}
