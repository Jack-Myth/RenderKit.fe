// Eight stacked lat-long slices. 0..5 = specular, 6 = diffuse/pi, 7 = split-sum BRDF.
Texture2D panorama : register(t0);
SamplerState s_rkSource : register(s0);
static const float PI = 3.14159265;
static const uint SAMPLES = 512;

float3 radiance(float3 d) {
    float2 uv = float2(atan2(d.x,d.z)/(2*PI)+0.5,acos(clamp(d.y,-1,1))/PI);
    return panorama.SampleLevel(s_rkSource,uv,0).rgb;
}

float3 sampleDirection(uint i, float alpha, bool diffuse) {
    float a = 2*PI*(i+0.5)/SAMPLES;
    float u = float(reversebits(i))*2.32830643654e-10;
    float z = sqrt((1-u)/(1+(alpha*alpha-1)*u));
    if (diffuse) z = sqrt(1-u);
    return float3(cos(a)*sqrt(saturate(1-z*z)),sin(a)*sqrt(saturate(1-z*z)),z);
}

float2 brdf(float nv, float alpha) {
    float3 v = float3(sqrt(1-nv*nv),0,nv);
    float2 sum = 0;
    for (uint i=0; i<SAMPLES; ++i) {
        float3 h = sampleDirection(i,alpha,false);
        float vh = saturate(dot(v,h));
        float nl = 2*vh*h.z - nv;
        if (nl > 0) {
            float a2 = alpha*alpha;
            float gV = nl*sqrt(nv*nv*(1-a2)+a2);
            float gL = nv*sqrt(nl*nl*(1-a2)+a2);
            float weight = 2*nl*vh / max((gV+gL)*h.z,1e-6);
            float f = pow(1-vh,5);
            sum += float2(1-f,f)*weight;
        }
    }
    return sum/SAMPLES;
}

float4 main(float4 pos:SV_POSITION, float2 uv:TEXCOORD0):SV_TARGET {
    uint level = uint(uv.y*8);
    uv.y = frac(uv.y*8);
    if (level == 7) return float4(brdf(uv.x,uv.y*uv.y),0,1);
    if (level == 0) return float4(panorama.SampleLevel(s_rkSource,uv,0).rgb,1);
    float a = (uv.x-0.5)*2*PI;
    float b = uv.y*PI;
    float3 n = float3(sin(a)*sin(b),cos(b),cos(a)*sin(b));
    float3 t = float3(cos(a),0,-sin(a));
    float3 bitangent = cross(n,t);
    float roughness = level/5.0;
    float3 sum = 0;
    float weight = 0;
    for (uint i=0; i<SAMPLES; ++i) {
        float3 local = sampleDirection(i,roughness*roughness,level == 6);
        float3 h = t*local.x + bitangent*local.y + n*local.z;
        float3 l = level == 6 ? h : reflect(-n,h);
        float w = level == 6 ? 1 : saturate(dot(n,l));
        sum += radiance(l)*w;
        weight += w;
    }
    return float4(sum/max(weight,1e-6),1);
}
