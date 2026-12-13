#include "Weather.hlsl"
float4x4 u_modelViewProj, u_model, u_rkNormal;
V main(float3 p:POSITION,float3 n:NORMAL,float2 uv:TEXCOORD0,float2 uv1:TEXCOORD1,float4 color:COLOR0) {
    V o;
    int id=int(uv1.x+.5);
    float w=uv1.y;
    float g=gust(p.xz);
    if(id==4) p.x-= (.032+g*.139)*sin(T*3+p.z+p.y);
    if(id==7) p.x+=.167*w*sin(T*2.7+p.z+p.y);
    if(id==12) {
        float a=sin(T*6-7*p.x+p.z);
        p.z+=(.091+.152*g)*a*w;
        p.y+=w*(.053*a+.167*g);
    }
    if(id==13) p.z+=(.05+.25*g)*sin(p.x*1.5+T*3)*saturate(2.5-p.y);
    if(id==20) p.y+=.028*sin(4*p.z+3*T)+.051*sin(T*7+p.x)*exp(-pow(abs(fmod(T,60)-52),2));
    if(id==28) {
        float edge=min(min(10-p.x,p.x+4.5),min(5.1-p.z,10+p.z));
        p.y+=saturate(edge*2)*(.014+.024*g)*sin(4*p.z+3*T+sin(p.x*3-T));
    }
    if(id==21) {
        float t=frac((p.y+uv.y*.166)*.1-T*(.61+.25*w));
        p.y=10*t-uv.y*.166;
        p.x+=(t-.5)*(.85+g*1.67)-uv.y*g*.095;
        color.a=step(w,u_weather.y)*smoothstep(0,.4,p.y)*smoothstep(0,2,10-p.y);
    }
    if(id>=25 && id<=27) p.y+=.112*sin(T*1.71+id*7)*sin(uv.y*3.14159);
    if(id==23) p.y-=frac(T*.73+w)*frac(T*.73+w)*3.36;
    o.pos=mul(u_modelViewProj,float4(p,1));
    o.p=mul(u_model,float4(p,1)).xyz;
    o.n=mul((float3x3)u_rkNormal,n);
    o.uv=float4(uv,uv1);
    o.col=color;
    return o;
}
