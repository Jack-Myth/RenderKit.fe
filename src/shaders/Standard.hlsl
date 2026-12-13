// Metallic-roughness workflow. Lighting is evaluated in linear RGB.
Texture2D baseMap : register(t0);
Texture2D atlas : register(t1);
Texture2D ormMap : register(t2);
Texture2D normalMap : register(t3);
SamplerState s_rkMap : register(s0);
SamplerState s_rkAtlas : register(s1);
SamplerState s_rkOrm : register(s2);
SamplerState s_rkNormals : register(s3);
float4 u_rkColor, u_rkSurface, u_rkEye;
float4 u_rkScene; // linear target, environment intensity, rotation in turns, has atlas
Texture2D occlusionMap : register(t4);
Texture2D emissiveMap : register(t5);
SamplerState s_rkOcclusion : register(s4);
SamplerState s_rkEmissive : register(s5);
float4 u_rkEmission; // linear RGB multiplier, occlusion strength
static const float PI = 3.14159265;

float2 latlong(float3 n) {
    float azimuth = dot(n.xz,n.xz) < 1e-12 ? 0 : atan2(n.x,n.z);
    return float2(azimuth/(2*PI)+0.5+u_rkScene.z,acos(clamp(n.y,-1,1))/PI);
}

float3 slice(float2 uv, float level) {
    // Keep the bilinear footprint within this slice, even at the poles.
    uv.y = (clamp(uv.y,0.5/192,1-0.5/192)+level)/8;
    return atlas.SampleLevel(s_rkAtlas,uv,0).rgb;
}

// Static surfaces reuse the vertex morph slot for the opaque linear scene.
Texture2D opaqueScene : register(t7);
SamplerState s_rkDeltas : register(s7);
float4x4 u_viewProj;
float4 u_rkLayers[3]; // coat, coat roughness, transmission, IOR / tint, distance / thickness, screen

float3 filtered(float3 direction, float rough) {
    float2 lookup = latlong(direction);
    float lod = rough*5;
    float lo = floor(lod);
    return lerp(slice(lookup,lo),slice(lookup,min(lo+1,5)),frac(lod));
}

float ggx(float nh, float nv, float nl, float rough) {
    float a2 = rough*rough*rough*rough;
    float denom = 1-nh*nh+nh*nh*a2;
    float distribution = a2/(PI*denom*denom);
    float visibility = 0.5/max(nl*sqrt(nv*nv*(1-a2)+a2)+nv*sqrt(nl*nl*(1-a2)+a2),1e-6);
    return distribution*visibility;
}

float3 mappedNormal(float3 n, float3 p, float2 uv, float4 tangent) {
    float3 tex = normalMap.Sample(s_rkNormals,uv).xyz * 2-1;
    float3 a = ddx(p), b = ddy(p);
    float2 u = ddx(uv), v = ddy(uv);
    float det = u.x*v.y-u.y*v.x;
    float3 t = (a*v.y-b*u.y)*sign(det);
    float3 s = (b*u.x-a*v.x)*sign(det);
    if (u_rkUV[5].w>0) tangent.w = 0;
    if (abs(tangent.w)>0.5) t = tangent.xyz;
    t -= n*dot(n,t);
    if (u_rkSurface.w == 0 || dot(t,t) < 1e-18) return n;
    t = normalize(t);
    float3 bitangent = cross(n,t);
    bitangent *= abs(tangent.w)>0.5 ? sign(tangent.w) : sign(dot(bitangent,s));
    return normalize((t*tex.x+bitangent*tex.y)*u_rkSurface.w+n*tex.z);
}

float4 main(float4 pos:SV_POSITION, float4 uv:TEXCOORD0, float3 normal:TEXCOORD1,
            float3 world:TEXCOORD2, float4 color:COLOR0,float4 tangent:TEXCOORD3,
#ifdef RK_INSTANCE
            nointerpolation float orientation:TEXCOORD4,
#endif
            bool front:SV_IsFrontFace) : SV_TARGET {
#ifdef RK_INSTANCE
    if (orientation<0) front = !front;
#endif
    float4 texel = baseMap.Sample(s_rkMap,mapUV(uv,0));
    float3 orm = ormMap.Sample(s_rkOrm,mapUV(uv,1)).rgb;
    float ao = lerp(1,occlusionMap.Sample(s_rkOcclusion,mapUV(uv,3)).r,u_rkEmission.w);
    float3 e = emissiveMap.Sample(s_rkEmissive,mapUV(uv,4)).rgb;
    float3 emissive = srgbToLinear(e)*u_rkEmission.rgb;
    float3 n = mappedNormal(normalize(normal),world,mapUV(uv,2),tangent);
    float alpha = coverage(texel.a*color.a*u_rkColor.a,front);
    if (backFace(front)) n = -n;
    float3 base = baseColor(texel.rgb,u_rkColor.rgb,color.rgb);
    float metal = saturate(orm.b*u_rkSurface.x);
    float rough = clamp(orm.g*u_rkSurface.z,0.055,1);
    float3 v = normalize(u_rkEye.xyz-world*u_rkEye.w);
    if (u_rkLights.y>0) return float4(shadowDebug(world,n,u_rkFlags.z),alpha);
    float nv = max(0.001,saturate(dot(n,v)));
    float coat = saturate(u_rkLayers[0].x);
    float coatRough = clamp(u_rkLayers[0].y,0.055,1);
    float transmission = saturate(u_rkLayers[0].z)*(1-metal);
    float ior = max(1,u_rkLayers[0].w);
    float f = (ior-1)/(ior+1);
    float3 f0 = lerp(f*f,base,metal);
    float3 diffuse = base*(1-metal-transmission);
    float3 lacquer = 0;
    float3 direct = 0;
    [loop] for (int i=0; i<int(u_rkLights.x); ++i) {
        float3 l;
        float3 radiance = incident(i,world,n,u_rkFlags.z,l);
        float3 h = (l+v)*rsqrt(max(dot(l+v,l+v),1e-8));
        float nl = saturate(dot(n,l));
        float nh = saturate(dot(n,h)), vh = saturate(dot(v,h));
        float3 fresnel = f0+(1-f0)*pow(1-vh,5);
        direct += ((1-fresnel)*diffuse/PI + ggx(nh,nv,nl,rough)*fresnel)*nl*radiance;
        if (coat>0) lacquer += ggx(nh,nv,nl,coatRough)*(0.04+0.96*pow(1-vh,5))*nl*radiance;
    }

    float3 ambient = (diffuse + f0)*0.12;
    if (u_rkScene.w > 0) {
        float3 reflection = filtered(reflect(-v,n),rough);
        float3 irradiance = slice(latlong(n),6);
        float2 brdf = slice(float2(clamp(nv,0.5/384,1-0.5/384),rough),7).rg;
        float3 energy = saturate(f0*brdf.x+brdf.y);
        ambient = (1-energy)*diffuse*irradiance+energy*reflection;
    }
    float3 result = direct+ambient*ao*u_rkScene.y+base*u_rkSurface.y+emissive;
    if (transmission>0) {
        float3 ray = refract(-v,n,1/ior);
        float distance = max(0,u_rkLayers[2].x);
        float3 through = u_rkScene.w>0 ? filtered(ray,rough)*u_rkScene.y : 0;
        if (u_rkLayers[2].y>0) {
            float4 clipPos = mul(u_viewProj,float4(world+ray*distance,1));
            float2 st = clipPos.xy/max(clipPos.w,1e-6)*float2(0.5,-0.5)+0.5;
            if (clipPos.w>0 && all(st>0) && all(st<1)) through = opaqueScene.SampleLevel(s_rkDeltas,st,0).rgb;
        }
        float4 medium = u_rkLayers[1];
        if (medium.w>0 && distance>0) through *= pow(saturate(medium.rgb),distance/medium.w);
        result += transmission*base*through*(1-f0)*(1-pow(1-nv,5));
    }
    if (coat>0) {
        float fresnel = 0.04+0.96*pow(1-nv,5);
        if (u_rkScene.w>0) lacquer += filtered(reflect(-v,n),coatRough)*fresnel*u_rkScene.y;
        result = result*(1-coat*fresnel)+coat*lacquer;
    }
    return float4(u_rkScene.x > 0 ? min(result,65504) : displayRGB(result),alpha);
}
