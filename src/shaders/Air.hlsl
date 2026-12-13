// Camera/mode, fog/density, distances/height profile, sun/intensity,
// aerosol and molecular scattering parameters, shaft strength/output/mirror height/ortho.
float4 u_rkAir[6];

float3 skyRadiance(float3 ray) {
    float3 sun = u_rkAir[3].xyz;
    float4 optics = u_rkAir[4];
    float mu = clamp(dot(ray,sun),-1,1);
    float3 betaR = float3(0.048,0.112,0.27)*optics.y;
    float3 betaM = optics.z*optics.x;
    float3 extinction = max(betaR+betaM,1e-6);
    float3 trans = exp(-extinction/max(0.055,ray.y+0.055));
    float3 sunlight = exp(-extinction/max(0.055,sun.y+0.095));
    float daylight = smoothstep(-0.14,0.03,sun.y);
    float3 phase = betaR*(0.75+0.75*mu*mu)+betaM*0.36*pow(max(0.04,1.64-1.6*mu),-1.5);
    float3 sky = (1-trans)*phase/extinction*(0.22+sunlight)*1.8;
    float disk = 1-smoothstep(optics.w*0.87,optics.w*1.13,length(ray-sun));
    sky += disk*sunlight*32;
    sky = lerp(float3(0.09,0.085,0.08),sky,smoothstep(-0.25,0.002,ray.y));
    return u_rkAir[3].w*lerp(float3(0.002,0.004,0.013),sky,daylight);
}

#ifdef RK_SKY
float4x4 u_invViewProj;
float4 main(float4 pos:SV_POSITION,float2 uv:TEXCOORD0):SV_TARGET {
    float2 ndc = uv*float2(2,-2)+float2(-1,1);
    float4 a = mul(u_invViewProj,float4(ndc,0,1));
    float4 b = mul(u_invViewProj,float4(ndc,0.5,1));
    float3 color = skyRadiance(normalize(b.xyz*a.w-a.xyz*b.w));
    if (u_rkAir[5].y==0) {
        color = saturate(color);
        color = lerp(color*12.92,1.055*pow(color,1/2.4)-0.055,step(0.0031308,color));
    }
    return float4(color,1);
}
#else
float3 aerial(float3 color,float3 world) {
    float mode = u_rkAir[0].w;
    if (mode==0) return color;
    float4 f = u_rkAir[2];
    float3 delta = world-u_rkAir[0].xyz;
    if (u_rkAir[5].w>0) delta = u_rkViewDepth.xyz*dot(delta,u_rkViewDepth.xyz);
    float d = max(length(delta),1e-5);
    float optical = d*u_rkAir[1].w;
    float amount = smoothstep(f.x,f.y,d);
    if (mode==2) amount = 1-exp(-optical*optical);
    if (mode==3) {
        // Analytic integral of exponential density along the segment.
        float h = abs(delta.y)*f.w;
        float density = exp(clamp((f.z-min(world.y,world.y-delta.y))*f.w,-40,40));
        amount = 1-exp(-optical*density*(h<0.001 ? 1 : (1-exp(-h))/h));
    }
    float3 fog = u_rkAir[1].rgb;
    if (u_rkAir[5].x>0 && amount>0) {
        [loop] for (int i=0;i<min(16,int(u_rkLights.x));i++) {
            if (u_rkLightData[4*i].w!=0) continue;
            float phase = pow(saturate(dot(delta/d,-u_rkLightData[4*i+1].xyz)),8);
            // One hardware PCF footprint per step, independent of surface filter size.
            float lit = 0;
            [loop] for (int s=0;s<12;s++) {
                int layer;
                lit += shadowAt(i,world-delta*((s+0.5)/12),0,1,layer);
            }
            float4 light = u_rkLightData[4*i+2];
            fog += light.rgb*light.w*lit*(0.04+phase)*u_rkAir[5].x/12;
        }
    }
    return lerp(color,fog,amount);
}
#endif
