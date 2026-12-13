#include "Weather.hlsl"
float4 u_rkEye, u_cabin;
float4 main(V i):SV_TARGET {
    float3 v=normalize(u_rkEye.xyz-i.p);
    float3 p=i.p;
    int id=int(i.uv.z+.5);
    float s=sunlight(p.xz);
    float3 c=i.col.rgb;
    float alpha=.21;
    if(id==0) {
        c=lerp(float3(.041,.726,.814),float3(.02,.269,.35),saturate(-p.y*.5));
        alpha=.38;
        if(p.y>-.027) { c=1; alpha=.72; }
    }
    if(id==16) {
        float f=pow(1-abs(dot(normalize(i.n),v)),3);
        alpha=.078+.29*f+.067*step(.925,frac(dot(p,float3(.67,.86,-.51))));
    }
    if(id==19) { c=float3(1,.856,.411); alpha=s*.26*sin(i.uv.x*3.14)*i.uv.y; }
    if(id==20) alpha=.56+.31*sin(3*T+p.x*3+p.z);
    if(id==21) {
        if (p.x < -6.32 && p.x > -9.16 && p.z > -3.7 && p.z < 4.49 && p.y < 3.74) discard;
        if(p.y<1.78) {
            float2 delta=p.xz-u_cabin.xy;
            if((abs(p.x)<.68 && abs(p.z)<.81) ||
               (abs(dot(delta,u_cabin.zw))<.79 && abs(dot(delta,float2(u_cabin.w,-u_cabin.z)))<.72)) discard;
        }
        alpha=(.15+.64*i.uv.w)*s*i.col.a*smoothstep(.42,1.42,length(u_rkEye.xyz-p));
        c=float3(1.27,1.141,.699);
    }
    if(id==22) alpha=.224*u_weather.z*saturate(p.y);
    if(id==23) alpha=.77*saturate(p.y);
    return float4(c*c,alpha);
}
