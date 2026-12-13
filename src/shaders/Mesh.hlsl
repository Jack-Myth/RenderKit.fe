float4x4 u_modelViewProj, u_model, u_rkNormal;
float4 u_rkDeform; // target count, vertex count, enabled joint count, reserved
float4 u_rkWeights[8];
Texture2D deltas : register(t7);
SamplerState s_rkDeltas : register(s7);

float3 deltaAt(uint address) {
    uint w,h;
    deltas.GetDimensions(w,h);
    float2 uv = (float2(address%w,address/w)+0.5)/float2(w,h);
    return deltas.SampleLevel(s_rkDeltas,uv,0).xyz;
}

#ifdef RK_SKIN
Texture2D palette : register(t8);
SamplerState s_rkBones : register(s8);

float4x4 bone(float id) {
    float y = (id+0.5)/u_rkDeform.z;
    // A row of four RGBA texels stores the columns of a mesh-local joint matrix.
    return transpose(float4x4(
        palette.SampleLevel(s_rkBones,float2(0.125,y),0),
        palette.SampleLevel(s_rkBones,float2(0.375,y),0),
        palette.SampleLevel(s_rkBones,float2(0.625,y),0),
        palette.SampleLevel(s_rkBones,float2(0.875,y),0)));
}
#endif

#ifdef RK_MOTION
float4x4 u_rkOldMVP;
float4 u_rkOldDepth;
float4 u_rkOldWeights[8];
#ifdef RK_SKIN
Texture2D oldPalette : register(t9);
SamplerState s_rkOldBones : register(s9);
float4x4 oldBone(float id) {
    float y = (id+0.5)/u_rkDeform.z;
    // A row of four RGBA texels stores the columns of a mesh-local joint matrix.
    return transpose(float4x4(
        oldPalette.SampleLevel(s_rkOldBones,float2(0.125,y),0),
        oldPalette.SampleLevel(s_rkOldBones,float2(0.375,y),0),
        oldPalette.SampleLevel(s_rkOldBones,float2(0.625,y),0),
        oldPalette.SampleLevel(s_rkOldBones,float2(0.875,y),0)));
}
#endif
#endif

struct Vertex {
    float4 pos : SV_POSITION;
    float4 uv : TEXCOORD0;
    float3 normal : TEXCOORD1;
    float3 world : TEXCOORD2;
    float4 color : COLOR0;
    float4 tangent : TEXCOORD3;
#ifdef RK_INSTANCE
    nointerpolation float orientation : TEXCOORD4;
#endif
#ifdef RK_MOTION
    float4 prior : TEXCOORD5;
    float oldDepth : TEXCOORD6;
#endif
};

Vertex main(float3 p:POSITION, float3 n:NORMAL, float2 uv:TEXCOORD0, float2 uv1:TEXCOORD1,
            float4 color:COLOR0, float4 tangent:TANGENT,
#ifdef RK_SKIN
            float4 ids:BLENDINDICES, float4 weights:BLENDWEIGHT,
            float4 ids1:TEXCOORD6, float4 weights1:TEXCOORD7,
#endif
#ifdef RK_INSTANCE
            float4 c0:TEXCOORD31, float4 c1:TEXCOORD30, float4 c2:TEXCOORD29,
            float4 c3:TEXCOORD28, float4 tint:TEXCOORD27,
#endif
#if defined(RK_MOTION) && defined(RK_INSTANCE)
            float4 p0:TEXCOORD26, float4 p1:TEXCOORD25, float4 p2:TEXCOORD24, float4 p3:TEXCOORD23,
#endif
            uint id:SV_VertexID) {
#ifdef RK_MOTION
    float3 old = p;
    [loop] for (uint j=0; j<(uint)u_rkDeform.x; ++j) {
        old += u_rkOldWeights[j/4][j%4]*deltaAt(3*(j*(uint)u_rkDeform.y+id));
    }
#ifdef RK_SKIN
    if (u_rkDeform.z>0) {
        float4x4 priorSkin = oldBone(ids.x)*weights.x + oldBone(ids.y)*weights.y +
                             oldBone(ids.z)*weights.z + oldBone(ids.w)*weights.w;
        if (any(weights1)) priorSkin += oldBone(ids1.x)*weights1.x + oldBone(ids1.y)*weights1.y +
                                       oldBone(ids1.z)*weights1.z + oldBone(ids1.w)*weights1.w;
        old = mul(priorSkin,float4(old,1)).xyz;
    }
#endif
#ifdef RK_INSTANCE
    old = p0.xyz*old.x+p1.xyz*old.y+p2.xyz*old.z+p3.xyz;
#endif
#endif
    [loop] for (uint i=0; i<(uint)u_rkDeform.x; ++i) {
        float weight = u_rkWeights[i/4][i%4];
        if (weight == 0) continue;
        uint base = 3*(i*(uint)u_rkDeform.y + id);
        p += weight*deltaAt(base);
        n += weight*deltaAt(base+1);
        tangent.xyz += weight*deltaAt(base+2);
    }
#ifdef RK_SKIN
    if (u_rkDeform.z>0) {
        float4x4 skin = bone(ids.x)*weights.x + bone(ids.y)*weights.y +
                        bone(ids.z)*weights.z + bone(ids.w)*weights.w;
        if (any(weights1)) skin += bone(ids1.x)*weights1.x + bone(ids1.y)*weights1.y +
                                       bone(ids1.z)*weights1.z + bone(ids1.w)*weights1.w;
        p = mul(skin,float4(p,1)).xyz;
        float3x3 m = (float3x3)skin;
        // Cofactors give inverse transpose up to a scalar. Normalize in the pixel shader.
        float3x3 cofactor = float3x3(cross(m[1],m[2]),cross(m[2],m[0]),cross(m[0],m[1]));
        float orientation = determinant(m)<0 ? -1 : 1;
        n = mul(cofactor,n)*orientation;
        tangent.xyz = mul(m,tangent.xyz);
        tangent.w *= orientation;
    }
#endif
    Vertex o;
#ifdef RK_INSTANCE
    float3x3 m = transpose(float3x3(c0.xyz,c1.xyz,c2.xyz));
    float3x3 cofactor = float3x3(cross(m[1],m[2]),cross(m[2],m[0]),cross(m[0],m[1]));
    o.orientation = sign(determinant(m));
    p = mul(m,p)+c3.xyz;
    n = mul(cofactor,n)*o.orientation;
    tangent.xyz = mul(m,tangent.xyz);
    tangent.w *= o.orientation;
    color *= tint;
#endif
    o.pos = mul(u_modelViewProj,float4(p,1));
    o.normal = mul((float3x3)u_rkNormal,n);
    o.world = mul(u_model,float4(p,1)).xyz;
    o.uv = float4(uv,uv1);
    o.color = color;
    o.tangent = float4(mul((float3x3)u_model,tangent.xyz),tangent.w*sign(determinant((float3x3)u_model)));
#ifdef RK_MOTION
    o.prior = mul(u_rkOldMVP,float4(old,1));
    o.oldDepth = dot(u_rkOldDepth,float4(old,1));
#endif
    return o;
}
