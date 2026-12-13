// Brushed studio floor and a fluted wall. Distances are in world units.
float4 main(float4 pos:SV_POSITION, float2 uv:TEXCOORD0, float3 normal:TEXCOORD1, float3 world:TEXCOORD2):SV_TARGET {
    float x = world.x, y = world.y;
    float blend = smoothstep(-4,4,x);
    float3 gold = float3(1.0,0.44,0.16), teal = float3(0.26,0.83,0.93);
    float3 light = lerp(gold,teal,blend);
#ifdef FLOOR
    float d = length(float2(abs(abs(x)-2.04)-1.02,world.z));
    float3 color = float3(0.035,0.039,0.052) + light*(0.025+0.12*saturate(-world.z*0.45));
    color += 0.12*light*exp(-abs(world.z+2.7)*4);
    color *= smoothstep(0.86,1.24,d)*0.9+0.1;
    color += 0.0015*frac(sin(dot(floor(world.xz*130),float2(94,43)))*452.214);
#else
    float arch = length(float2(abs(x)-2.62,y-1.02));
    float strip = frac(x*3.5);
    float rib = 0.62+0.38*cos(strip*6.283185);
    float3 color = float3(0.022,0.029,0.043)+0.16*light*exp(-abs(y-1.5))*rib;
    color += 0.035*light*exp(-abs(y-0.56)*1.5);
    color += light*(0.22+0.85*rib)*(1-smoothstep(1.62,1.76,arch));
    color += light*exp(-abs(arch-1.7)*92)*3;
    color += light*exp(-abs(y-0.06)*53)*1.7;
    color *= 0.42+0.58*smoothstep(0,0.56,y);
#endif
    return float4(color,1);
}
