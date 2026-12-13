#include "Weather.hlsl"
Texture2D reflection:register(t1), shore:register(t2);
SamplerState s_rkPlanar:register(s1), s_rkSceneColor:register(s2);
float4 u_rkEye, u_trail, u_trackA, u_trackB;
float distanceToSegment(float2 p,float2 a,float2 b) {
    float2 v=b-a;
    return length(p-a-v*saturate(dot(p-a,v)/max(.0001,dot(v,v))));
}
float rings(float2 q) {
    float seed=hash(floor(q));
    float f=frac(T*.93+seed*31);
    float r=length(frac(q)-.35-.3*seed)-.308*f;
    float g=min(abs(r),abs(r+.078));
    return (1-smoothstep(.008,.023+fwidth(r)*.26,g))*(1-f)*step(seed,.63*u_weather.y);
}
float4 main(V i):SV_TARGET {
    uint width,height;
    shore.GetDimensions(width,height);
    float2 uv=i.pos.xy/float2(width,height);
    float2 p=i.p.xz;
    bool pool=i.p.y>.5;
    float g=gust(p);
    float a=noise(p*float2(2.3,10)+float2(T*.35,T*.82));
    float b=noise(p*float2(3.5,23)-float2(.31,T*1.46));
    float ripple=rings(p*1.59)+rings(p*1.03+8.15);
    float2 wave=float2(a-.5,b-.5)+.23*sin(p.yx*3+T)+ripple*.32;
    wave*=pool?.009:(.016+.016*g);
    float2 pos=saturate(uv+wave);
    float3 reflected=reflection.Sample(s_rkPlanar,float2(1-pos.x,pos.y)).rgb;
    float3 bottom=shore.Sample(s_rkSceneColor,saturate(uv+wave*.225)).rgb;
    float lum=dot(reflected,float3(.24,.64,.12));
    float3 color;
    float sun=sunlight(p);
    if(pool) {
        color=lerp(bottom,reflected*.83+float3(.126,.186,.244),.59);
    } else {
        float3 paint=lerp(float3(.015,.176,.257),float3(.078,.614,.652),step(.195,lum));
        if(lum>.621) paint=lerp(float3(.198,.766,.814),float3(.921,.995,.951),step(.775,lum));
        float shoal=.38+.21*sin(p.x*.92+p.y*.73)+.27*noise(.7*p)+.12*step(.53,a);
        float3 sea=lerp(float3(.008,.275,.369),float3(.087,.798,.677),shoal);
        float3 base=lerp(sea,bottom,.18+.21*abs(normalize(u_rkEye.xyz-i.p).y));
        color=lerp(base,paint,lum>.45 && lum<.621?.146:.72);
        color*=.79+.21*sun;
        float edge=min(min(5-p.y,p.x+4.41),distance(p,float2(1.47,-7.42))-.78);
        float2 d=p-u_trail.xy;
        float dist=-dot(d,u_trail.zw);
        float side=abs(dot(d,float2(-u_trail.w,u_trail.z)));
        float wake=step(2,dist)*saturate(1-dist*.121)*step(abs(side-.271*dist),a*.7)*length(u_trail.zw);
        float2 stern=u_trail.xy-u_trail.zw*2.35;
        float d0=distanceToSegment(p,stern,u_trackA.xy);
        float d1=distanceToSegment(p,u_trackA.xy,u_trackA.zw);
        float d2=distanceToSegment(p,u_trackA.zw,u_trackB.xy);
        float track=max(saturate(1.07-d0*1.5),max(saturate(.72-d1),saturate(.43-.48*d2)));
        color+=.94*length(u_trail.zw)*track*smoothstep(.36,.73,b+.12*a)+.68*wake+.39*step(edge,.09+.124*a+.041*sin(3*p.x+T));
    }
    float glint=smoothstep(.737,.827,a*.45+b*.55);
    color+=sun*float3(1,.946,.72)*(ripple*.32+glint*(pool?.212:1.1));
    return float4(color,1);
}
