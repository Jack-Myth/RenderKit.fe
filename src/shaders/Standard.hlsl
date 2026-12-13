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
float4 u_rkLayers[6]; // coat, coat roughness, transmission, IOR / tint, distance / thickness, screen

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

float3 layer(float2 uv,int tile) {
    float edge = 0.5/max(1,u_rkLayers[2].z);
    float2 st = clamp(frac(uv),edge,1-edge);
    return emissiveMap.SampleLevel(s_rkEmissive,(st+float2(tile%3,tile/3))/float2(3,2),0).rgb;
}

float3 mappedNormal(float3 n,float3 p,float2 uv,float4 tangent,float3 tex,float scale,float rebuild) {
    tex = tex*2-1;
    float3 a = ddx(p), b = ddy(p);
    float2 u = ddx(uv), v = ddy(uv);
    float det = u.x*v.y-u.y*v.x;
    float3 t = (a*v.y-b*u.y)*sign(det);
    float3 s = (b*u.x-a*v.x)*sign(det);
    if (rebuild>0) tangent.w = 0;
    if (abs(tangent.w)>0.5) t = tangent.xyz;
    t -= n*dot(n,t);
    if (scale == 0 || dot(t,t) < 1e-18) return n;
    t = normalize(t);
    float3 bitangent = cross(n,t);
    bitangent *= abs(tangent.w)>0.5 ? sign(tangent.w) : sign(dot(bitangent,s));
    return normalize((t*tex.x+bitangent*tex.y)*scale+n*tex.z);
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
    bool packed = u_rkLayers[2].z>0;
    if (packed) e = layer(mapUV(uv,4),0);
    float3 emissive = srgbToLinear(e)*u_rkEmission.rgb;
    float2 normalUV = mapUV(uv,2);
    float3 n = mappedNormal(normalize(normal),world,normalUV,tangent,
                            normalMap.Sample(s_rkNormals,normalUV).rgb,u_rkSurface.w,u_rkUV[5].w);
    float2 coatUV = mapUV(uv,7);
    float3 cn = mappedNormal(normalize(normal),world,coatUV,tangent,layer(coatUV,3),u_rkLayers[2].w,u_rkUV[15].w);
    if (u_rkFlags.w!=0) clip((world.y-u_rkAir[5].z)*u_rkFlags.w);
    float alpha = coverage(texel.a*color.a*u_rkColor.a,front);
    if (backFace(front)) { n = -n; cn = -cn; }
    float4 mirror = u_rkLayers[5];
    if (mirror.y!=0 && mirror.z!=0) {
        float2 slope = 0;
        [unroll] for (int k=0;k<6;k++) {
            float2 dir = float2(cos(k*2.4),sin(k*2.4));
            float phase = dot(world.xz,dir)*(1.9+k*k*0.74)+mirror.w*(1.1+k*0.57);
            slope += dir*cos(phase)/(1+k*0.53);
        }
        n = normalize(n+float3(slope.x,0,slope.y)*mirror.z);
    }
    float3 base = baseColor(texel.rgb,u_rkColor.rgb,color.rgb);
    float metal = saturate(orm.b*u_rkSurface.x);
    float rough = clamp(orm.g*u_rkSurface.z,0.055,1);
    float3 v = normalize(u_rkEye.xyz-world*u_rkEye.w);
    if (u_rkLights.y>0) return float4(shadowDebug(world,n,u_rkFlags.z),alpha);
    float nv = max(0.001,saturate(dot(n,v)));
    float coat = saturate(u_rkLayers[0].x*(packed ? layer(mapUV(uv,5),1).r : 1));
    float coatRough = clamp(u_rkLayers[0].y*(packed ? layer(mapUV(uv,6),2).g : 1),0.055,1);
    float transmission = saturate(u_rkLayers[0].z*(packed ? layer(mapUV(uv,8),4).r : 1))*(1-metal);
    float thickness = u_rkLayers[2].x*(packed ? layer(mapUV(uv,9),5).g : 1);
    float cnv = saturate(dot(cn,v));
    float ior = max(1,u_rkLayers[0].w);
    float f = (ior-1)/(ior+1);
    float3 f0 = lerp(f*f,base,metal);
    // Thin-film interference at representative red, green and blue wavelengths.
    float4 finish = u_rkLayers[3];
    float filmIOR = max(1,u_rkLayers[5].x);
    float path = 2*finish.w*sqrt(max(0,filmIOR*filmIOR-1+nv*nv));
    float3 film = 0.5+0.5*cos(2*PI*path/float3(650,510,475));
    f0 = lerp(f0,saturate(f0+(1-f0)*film*0.55),saturate(finish.z));
    float3 t = tangent.xyz-n*dot(n,tangent.xyz);
    if (dot(t,t)<1e-8) t = cross(abs(n.y)<0.99 ? float3(0,1,0):float3(1,0,0),n);
    t = normalize(t);
    t = t*cos(finish.y)+cross(n,t)*sin(finish.y);
    float3 b = cross(n,t);
    float aspect = sqrt(1-0.9*saturate(finish.x));
    float2 axes = max(0.003,rough*rough*float2(1/aspect,aspect));
    float4 velvet = saturate(u_rkLayers[4]);
    float3 diffuse = base*(1-metal-transmission);
    float3 lacquer = 0;
    float3 direct = 0;
    [loop] for (int i=0; i<min(16,int(u_rkLights.x)); ++i) {
        if (u_rkLightData[4*i].w==3) { direct += diffuse*ao*hemisphere(i,n); continue; }
        int layerIndex;
        float visibility = shadowAt(i,world,n,u_rkFlags.z,layerIndex);
        [loop] for (int j=0;j<samplesForLight(i);++j) {
            float3 l;
            float3 radiance = incident(i,j,world,n,l)*visibility;
            float3 h = (l+v)*rsqrt(max(dot(l+v,l+v),1e-8));
            float nl = saturate(dot(n,l));
            float nh = saturate(dot(n,h)), vh = saturate(dot(v,h));
            float3 fresnel = f0+(1-f0)*pow(1-vh,5);
            float spec = ggx(nh,nv,nl,rough);
            if (finish.x>0) {
                float2 ht = float2(dot(h,t),dot(h,b))/axes;
                float2 vt = float2(dot(v,t),dot(v,b))*axes;
                float2 lt = float2(dot(l,t),dot(l,b))*axes;
                float d = dot(ht,ht)+nh*nh;
                spec = 0.5/max(1e-9,PI*axes.x*axes.y*d*d*
                    (nl*sqrt(nv*nv+dot(vt,vt))+nv*sqrt(nl*nl+dot(lt,lt))));
            }
            float invR = 1/max(0.07,velvet.w);
            float sheen = (2+invR)*pow(max(0,1-nh*nh),0.5*invR)/(8*PI*max(0.001,nl+nv-nl*nv));
            direct += ((1-fresnel)*diffuse/PI + spec*fresnel+sheen*velvet.rgb)*nl*radiance;
            float cnl = saturate(dot(cn,l));
            if (coat>0) lacquer += ggx(saturate(dot(cn,h)),cnv,cnl,coatRough)*(0.04+0.96*pow(1-vh,5))*cnl*radiance;
        }
    }

    float3 ambient = (diffuse + f0)*0.12;
    if (u_rkScene.w > 0) {
        float3 reflection = filtered(reflect(-v,n),rough);
        float3 irradiance = slice(latlong(n),6);
        float2 brdf = slice(float2(clamp(nv,0.5/384,1-0.5/384),rough),7).rg;
        float3 energy = saturate(f0*brdf.x+brdf.y);
        ambient = (1-energy)*diffuse*irradiance+energy*reflection;
    }
    ambient += velvet.rgb*pow(1-nv,3)*0.3;
    float3 result = direct+ambient*ao*u_rkScene.y+base*u_rkSurface.y+emissive;
    if (transmission>0) {
        float3 ray = refract(-v,n,1/ior);
        float distance = max(0,thickness);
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
        float fresnel = 0.04+0.96*pow(1-cnv,5);
        if (u_rkScene.w>0) lacquer += filtered(reflect(-v,cn),coatRough)*fresnel*u_rkScene.y;
        result = result*(1-coat*fresnel)+coat*lacquer;
    }
    if (mirror.y!=0) {
        float4 projected = mul(u_viewProj,float4(world,1));
        float2 coord = 0.5-0.5*projected.xy/projected.w;
        coord += n.xz*0.085;
        float3 reflected = emissiveMap.SampleLevel(s_rkEmissive,clamp(coord,0.001,0.999),0).rgb;
        float amount = abs(mirror.y);
        if (mirror.y<0) amount *= 0.12+0.88*pow(1-nv,4);
        result = lerp(result,reflected,saturate(amount));
    }
    result = aerial(result,world);
    return float4(u_rkScene.x > 0 ? min(result,65504) : displayRGB(result),alpha);
}
