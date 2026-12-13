// The outer corona is sampled in polar coordinates. The opaque sphere
// in the scene hides the rear halves of intersecting particle orbits.
float4 u_rkClock;
float hash(float2 p) {
    float3 q = frac(p.xyx*float3(0.1031,0.1030,0.0973));
    q += dot(q,q.yzx+33.33);
    return frac((q.x+q.y)*q.z);
}
float noise(float2 p) {
    float2 i = floor(p), t = frac(p);
    t = t*t*(3-2*t);
    return lerp(lerp(hash(i),hash(i+float2(1,0)),t.x),
                lerp(hash(i+float2(0,1)),hash(i+1),t.x),t.y);
}
float4 main(float4 pos:SV_POSITION, float2 uv:TEXCOORD0, float3 n:TEXCOORD1, float3 world:TEXCOORD2):SV_TARGET {
    float2 p = world.xy;
    float t = u_rkClock.x*0.09;
    float r = max(length(p),0.0001);
    float2 q = p/r;
    float d = abs(r-1.19);
    float2 cell = float2(0.4*p.x,1.1*(p.y-p.x*0.32));
    float cloud = noise(cell+noise(cell*3+t)*0.3)*0.65+noise(4*cell)*0.26+noise(11*cell)*0.09;
    float3 color = float3(0.001,0.002,0.009);
    color += pow(cloud,3)*float3(0.012,0.065,0.16)*exp(-0.48*abs(cell.y));
    float turbulence = noise(q*7+t)+0.48*noise(q*24-t)+0.24*noise(q*51+t);
    float wisps = noise(q*128+r*2-t*3)+0.45*noise(q*270+12*t);
    float plume = 0.5+0.9*turbulence+0.4*wisps;
    float3 fire = lerp(float3(0.96,0.073,0.026),float3(1.0,0.42,0.09),saturate(turbulence-0.3));
    color += fire*(0.13*exp(-1.3*d)+0.52*pow(plume,2)*exp(-12*d/plume));
    color += float3(6,2.2,0.35)*exp(-44*d)*plume;
    color += float3(8,5,2)*exp(-130*d);
    float2 flare = p-float2(-0.94,0.73);
    color += float3(2.4,0.94,0.26)*exp(-length(flare)*4);
    color += float3(1,0.35,0.08)*exp(-abs(flare.x)*0.9-abs(flare.y)*150);
    return float4(color,1);
}
