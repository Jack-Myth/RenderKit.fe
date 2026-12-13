float4x4 u_modelView, u_proj;
float4 u_rkPrimitive; // kind, blend, radial fade, reserved

struct Vertex {
    float4 pos : SV_POSITION;
    float2 uv : TEXCOORD0;
    float4 tint : COLOR0;
};

Vertex main(float3 p:POSITION, float2 uv:TEXCOORD0, float4 center:TEXCOORD31,
            float4 end:TEXCOORD30, float4 tint:TEXCOORD29) {
    Vertex o;
    float3 position = center.xyz;
    if (u_rkPrimitive.x==1 && p.x>0) position = end.xyz;
    float4 view = mul(u_modelView,float4(position,1));
    if (u_rkPrimitive.x==2) {
        float c = cos(end.w), s = sin(end.w);
        float2 scale = float2(length(mul(u_modelView,float4(1,0,0,0)).xyz),
                              length(mul(u_modelView,float4(0,1,0,0)).xyz));
        float2 q = p.xy*scale*center.w;
        view.xy += float2(c*q.x-s*q.y,s*q.x+c*q.y);
    }
    o.pos = mul(u_proj,view);
    o.uv = uv;
    o.tint = tint;
    return o;
}
