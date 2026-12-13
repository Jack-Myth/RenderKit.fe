Texture2D tile0 : register(t0);
SamplerState s_rkPack0 : register(s0);
Texture2D tile1 : register(t1);
SamplerState s_rkPack1 : register(s1);
Texture2D tile2 : register(t2);
SamplerState s_rkPack2 : register(s2);
Texture2D tile3 : register(t3);
SamplerState s_rkPack3 : register(s3);
Texture2D tile4 : register(t4);
SamplerState s_rkPack4 : register(s4);
Texture2D tile5 : register(t5);
SamplerState s_rkPack5 : register(s5);
float4 main(float4 pos:SV_POSITION,float2 uv:TEXCOORD0):SV_TARGET {
    uv *= float2(3,2);
    int i = int(uv.x)+3*int(uv.y);
    uv = frac(uv);
    if (i==0) return tile0.SampleLevel(s_rkPack0,uv,0);
    if (i==1) return tile1.SampleLevel(s_rkPack1,uv,0);
    if (i==2) return tile2.SampleLevel(s_rkPack2,uv,0);
    if (i==3) return tile3.SampleLevel(s_rkPack3,uv,0);
    if (i==4) return tile4.SampleLevel(s_rkPack4,uv,0);
    return tile5.SampleLevel(s_rkPack5,uv,0);
}
