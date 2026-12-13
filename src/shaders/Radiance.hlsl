static const float PI = 3.14159265;
SamplerState s_rkSource : register(s0);
#ifdef RK_CUBE
TextureCube skyCube : register(t0);
float3 radiance(float3 d) {
    return skyCube.SampleLevel(s_rkSource,float3(d.xy,-d.z),0).rgb;
}
#else
Texture2D panorama : register(t0);
float3 radiance(float3 d) {
    float azimuth = dot(d.xz,d.xz)<1e-12 ? 0 : atan2(d.x,d.z);
    float2 uv = float2(azimuth/(2*PI)+0.5,acos(clamp(d.y,-1,1))/PI);
    return panorama.SampleLevel(s_rkSource,uv,0).rgb;
}
#endif
