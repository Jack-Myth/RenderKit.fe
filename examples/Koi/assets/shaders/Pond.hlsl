#include <rk/Shadow.hlsl>
// Moving light on the bottom of the pond. The actual fish shadow is sampled separately.
float4 u_wave;

float2 seed(float2 p) {
    return frac(sin(float2(dot(p,float2(127.1,311.7)),dot(p,float2(269.5,183.3))))*43758.54);
}

float lightWeb(float2 p,float t) {
    float2 base = floor(p);
    float2 distances = 8;
    [unroll] for (int j=-1;j<=1;j++) {
        [unroll] for (int i=-1;i<=1;i++) {
            float2 cell = base+float2(i,j);
            float2 d = cell-p + 0.5+0.41*cos(6.28318*seed(cell)+t);
            float r = dot(d,d);
            distances = float2(min(distances.x,r),min(distances.y,max(distances.x,r)));
        }
    }
    return exp(-19*(distances.y-distances.x));
}

float4 main(float4 pos:SV_POSITION,float2 uv:TEXCOORD0,float3 normal:TEXCOORD1,float3 world:TEXCOORD2):SV_TARGET {
    float2 p = world.xz;
    float t = u_wave.x;
    float2 q = p + 0.16*sin(p.yx*2.5+t)+0.04*sin(5*p+cos(p.yx*4-t));
    float c = lightWeb(q*1.23,t)+lightWeb(q*1.42+7,-t)*0.5;
    float glow = exp(-0.074*dot(p+float2(1,0.8),p+float2(1,0.8)));
    float3 water = lerp(float3(0.004,0.041,0.081),float3(0.012,0.32,0.37),glow);
    water += float3(0.05,0.27,0.26)*c*(0.24+0.76*glow);
    water += float3(0.025,0.05,0.055)*smoothstep(0.6,1,sin(q.x+q.y*0.42+t));
    int layer;
    float vis = shadowAt(0,world,float3(0,1,0),1,layer);
    return float4(water*lerp(float3(0.23,0.41,0.49),1,vis),1);
}
