// Four float4s per light: world position/type, emission axis/range,
// linear RGB/intensity, inner and outer cosines/first map/cascade count.
// Hemisphere uses position for ground color. Area uses range for height
// and the last vector for the full world-space horizontal edge.
float4 u_rkLights, u_rkViewDepth;
float4 u_rkLightData[64];
float4 u_rkMaps[16]; // bias/normalBias/radius/strength, texel/split or near/fade or far
float4x4 u_rkLightMatrix[6];
Texture2D<float> rkMap0 : register(t6);
SamplerComparisonState s_rkShadow0 : register(s6);
Texture2D<float> rkMap1 : register(t9);
SamplerComparisonState s_rkShadow1 : register(s9);
Texture2D<float> rkMap2 : register(t10);
SamplerComparisonState s_rkShadow2 : register(s10);
Texture2D<float> rkMap3 : register(t11);
SamplerComparisonState s_rkShadow3 : register(s11);
Texture2D<float> rkMap4 : register(t12);
SamplerComparisonState s_rkShadow4 : register(s12);
Texture2D<float> rkMap5 : register(t13);
SamplerComparisonState s_rkShadow5 : register(s13);
TextureCube<float> rkMap6 : register(t14);
SamplerComparisonState s_rkShadow6 : register(s14);
TextureCube<float> rkMap7 : register(t15);
SamplerComparisonState s_rkShadow7 : register(s15);

float comparePlane(int slot, float2 uv, float depth) {
    if (any(uv<0) || any(uv>1)) return 1;
    if (slot==0) return rkMap0.SampleCmpLevelZero(s_rkShadow0,uv,depth);
    if (slot==1) return rkMap1.SampleCmpLevelZero(s_rkShadow1,uv,depth);
    if (slot==2) return rkMap2.SampleCmpLevelZero(s_rkShadow2,uv,depth);
    if (slot==3) return rkMap3.SampleCmpLevelZero(s_rkShadow3,uv,depth);
    if (slot==4) return rkMap4.SampleCmpLevelZero(s_rkShadow4,uv,depth);
    return rkMap5.SampleCmpLevelZero(s_rkShadow5,uv,depth);
}

float projectedShadow(int slot, float3 p, float3 n) {
    float4 f = u_rkMaps[2*slot];
    float4 q = mul(u_rkLightMatrix[slot],float4(p+n*f.y,1));
    if (q.w<=0 || q.z<=0 || q.z>=q.w || any(abs(q.xy)>=q.w)) return 1;
    float2 uv = q.xy/q.w*float2(0.5,-0.5)+0.5;
    float depth = q.z/q.w-f.x;
    float stepUV = u_rkMaps[2*slot+1].x;
    if (dot(n,n)==0) return lerp(1,comparePlane(slot,uv,depth),f.w);
    if (f.z==0) return lerp(1,comparePlane(slot,(floor(uv/stepUV)+0.5)*stepUV,depth),f.w);
    // Each hardware comparison already integrates a bilinear 2x2 footprint.
    int extent = clamp(int(ceil(f.z/2)),1,4);
    float total = 0, visible = 0;
    [loop] for (int y=-extent; y<=extent; ++y) {
        [loop] for (int x=-extent; x<=extent; ++x) {
            float weight = (extent+1-abs(x))*(extent+1-abs(y));
            visible += weight*comparePlane(slot,uv+float2(x,y)*(stepUV*f.z/extent),depth);
            total += weight;
        }
    }
    return lerp(1,visible/total,f.w);
}

float compareCube(int slot, float3 dir, float depth) {
    dir.z = -dir.z;
    if (slot==6) return rkMap6.SampleCmpLevelZero(s_rkShadow6,dir,depth);
    return rkMap7.SampleCmpLevelZero(s_rkShadow7,dir,depth);
}

float pointShadow(int slot, float3 delta, float3 n) {
    float4 f = u_rkMaps[2*slot];
    float3 info = u_rkMaps[2*slot+1].xyz;
    delta += n*f.y;
    float3 a = abs(delta);
    float z = max(a.x,max(a.y,a.z));
    if (z<=info.y || z>=info.z) return 1;
    float depth = info.z/(info.z-info.y)*(1-info.y/z)-f.x;
    float visible = compareCube(slot,delta,depth);
    if (f.z>0) {
        float3 dir = normalize(delta);
        float3 x = normalize(cross(dir,abs(dir.y)<0.99 ? float3(0,1,0) : float3(0,0,1)))*(z*info.x*f.z);
        float3 y = cross(dir,x);
        visible = (visible*2+compareCube(slot,delta+x,depth)+compareCube(slot,delta-x,depth)
                   +compareCube(slot,delta+y,depth)+compareCube(slot,delta-y,depth))/6;
    }
    return lerp(1,visible,f.w);
}

float shadowAt(int i, float3 p, float3 n, float receiver, out int layer) {
    float4 params = u_rkLightData[i*4+3];
    if (u_rkLightData[i*4].w>=3) { layer = -1; return 1; }
    int slot = int(params.z);
    layer = -1;
    if (slot<0 || receiver==0) return 1;
    if (slot>=6) {
        float3 d = p-u_rkLightData[4*i].xyz;
        float3 a = abs(d);
        layer = a.x>=max(a.y,a.z) ? (d.x>0 ? 0:1) : a.y>=a.z ? (d.y>0 ? 2:3) : (d.z>0 ? 4:5);
        return pointShadow(slot,d,n);
    }
    layer = 0;
    if (params.w==1) return projectedShadow(slot,p,n);
    float z = dot(u_rkViewDepth,float4(p,1));
    [loop] for (int j=0; j<min(4,int(params.w)); ++j) {
        float2 cut = u_rkMaps[2*(slot+j)+1].yz;
        if (z>cut.x) continue;
        layer = j;
        float visibility = projectedShadow(slot+j,p,n);
        if (z>cut.x-cut.y && cut.y>0) {
            float next = j+1<int(params.w) ? projectedShadow(slot+j+1,p,n) : 1;
            visibility = lerp(visibility,next,smoothstep(cut.x-cut.y,cut.x,z));
        }
        return visibility;
    }
    layer = -1;
    return 1;
}

float3 shadowDebug(float3 p, float3 n, float receiver) {
    int i = int(u_rkLights.y)-1;
    if (i<0 || i>=int(u_rkLights.x)) return 0;
    int layer;
    float visible = shadowAt(i,p,n,receiver,layer);
    if (layer<0) return 0.14;
    int slot = int(u_rkLightData[4*i+3].z);
    if (slot<6) {
        float4 q = mul(u_rkLightMatrix[slot+layer],float4(p,1));
        if (q.w<=0 || q.z<=0 || q.z>=q.w || any(abs(q.xy)>=q.w)) return 0.14;
    } else {
        float3 a = abs(p-u_rkLightData[4*i].xyz);
        float z = max(a.x,max(a.y,a.z));
        float2 bounds = u_rkMaps[2*slot+1].yz;
        if (z<=bounds.x || z>=bounds.y) return 0.14;
    }
    float3 tint = layer==0 ? float3(1,0.16,0.08) : layer==1 ? float3(0.12,1,0.25) :
                  layer==2 ? float3(0.08,0.4,1) : layer==3 ? float3(1,0.75,0.12) :
                  layer==4 ? float3(0.85,0.12,1) : float3(0.15,1,1);
    return tint*(0.07+0.93*visible);
}

int samplesForLight(int i) { return u_rkLightData[4*i].w==4 ? 16 : 1; }
float3 hemisphere(int i,float3 n) {
    float4 c = u_rkLightData[i*4+2];
    return lerp(u_rkLightData[i*4].xyz,c.rgb,0.5+0.5*dot(n,u_rkLightData[i*4+1].xyz))*c.w;
}

float3 incident(int i, int j, float3 p, float3 n, out float3 l) {
    float4 source = u_rkLightData[4*i];
    float4 axis = u_rkLightData[4*i+1];
    float4 color = u_rkLightData[4*i+2];
    l = -axis.xyz;
    float amount = color.w;
    if (source.w!=0) {
        // Midpoint quadrature over a one-sided rectangular emitter.
        if (source.w==4) {
            float3 x = u_rkLightData[i*4+3].xyz;
            float3 y = normalize(cross(axis.xyz,x))*axis.w;
            float2 st = (float2(j%4,j/4)+0.5)/4-0.5;
            source.xyz += x*st.x+y*st.y;
            amount *= length(x)*axis.w/16;
        }
        float3 delta = source.xyz-p;
        float d2 = dot(delta,delta);
        l = delta*rsqrt(max(d2,1e-12));
        amount /= max(d2,1e-4);
        if (source.w==4) amount *= saturate(dot(-l,axis.xyz));
        else if (axis.w>0) {
            float ratio = d2/(axis.w*axis.w);
            amount *= saturate(1-ratio*ratio);
        }
        if (source.w==2) {
            float2 cone = u_rkLightData[4*i+3].xy;
            float weight = saturate((dot(-l,axis.xyz)-cone.y)/max(cone.x-cone.y,1e-7));
            amount *= weight*weight;
        }
    }
    if (amount<=0 || dot(n,l)<=0) return 0;
    return color.rgb*amount;
}
