// All inputs and intermediate results are linear. Only RK_Display encodes sRGB.
Texture2D source : register(t0);
Texture2D geometry : register(t1); // view normal, linear depth in world units
Texture2D extra : register(t2);
Texture2D aux : register(t3);
SamplerState s_rkSource : register(s0);
SamplerState s_rkInfo : register(s1);
SamplerState s_rkExtra : register(s2);
SamplerState s_rkAux : register(s3);
float4 u_rkPixel; // reciprocal size, size
float4 u_rkParams, u_rkSecond;

float2 safeUV(float2 uv) {
    return clamp(uv,0.5*u_rkPixel.xy,1-0.5*u_rkPixel.xy);
}
float3 scene(float2 uv) { return source.SampleLevel(s_rkSource,safeUV(uv),0).rgb; }
float4 info(float2 uv) { return geometry.SampleLevel(s_rkInfo,safeUV(uv),0); }
float luma(float3 c) { return sqrt(max(0,dot(c,float3(0.299,0.587,0.114)))); }

#ifdef RK_FXAA
float3 fxaa(float2 uv,float3 original) {
    float2 p = u_rkPixel.xy;
    float nw = luma(scene(uv-p)), ne = luma(scene(uv+float2(p.x,-p.y)));
    float sw = luma(scene(uv+float2(-p.x,p.y))), se = luma(scene(uv+p));
    float m = luma(original);
    float low = min(m,min(min(nw,ne),min(sw,se)));
    float high = max(m,max(max(nw,ne),max(sw,se)));
    if (high-low<max(0.0312,high*0.125)) return original;
    float2 dir = float2(sw+se-nw-ne,nw+sw-ne-se);
    float reduce = max((nw+ne+sw+se)/32,1.0/128);
    dir = clamp(dir/(min(abs(dir.x),abs(dir.y))+reduce),-8,8)*p;
    float3 a = (scene(uv-dir/6)+scene(uv+dir/6))*0.5;
    float3 b = a*0.5+(scene(uv-dir/2)+scene(uv+dir/2))*0.25;
    float y = luma(b);
    return lerp(original,(y<low || y>high) ? a:b,saturate(u_rkParams.y));
}
#endif

#ifdef RK_AO
float3 viewPosition(float2 uv, float depth) {
    float2 xy = (uv*float2(2,-2)+float2(-1,1)-u_rkSecond.zw)*u_rkSecond.xy;
    return float3(xy*lerp(depth,1,u_rkParams.w),-depth);
}
float occlusion(float2 uv) {
    float4 g = info(uv);
    if (g.w==0) return 1;
    float3 origin = viewPosition(uv,g.w);
    float radius = u_rkParams.x;
    float screenRadius = radius*u_rkPixel.w/(2*u_rkSecond.y*max(0.001,lerp(g.w,1,u_rkParams.w)));
    float angle = frac(52.982*frac(dot(floor(uv*u_rkPixel.zw),float2(0.06711,0.00584))))*6.283185;
    float sum = 0;
    [loop] for (int i=0;i<20;i++) {
        angle += 2.399963;
        float2 q = uv+round(float2(cos(angle),sin(angle))*screenRadius*((i+1)/20.0))*u_rkPixel.xy;
        if (any(q<0) || any(q>1)) continue;
        float z = info(q).w;
        if (z<=0) continue;
        float3 delta = viewPosition(q,z)-origin;
        float d = length(delta);
        sum += saturate(dot(g.xyz,delta)/max(d,0.0001)-u_rkParams.y)*saturate(1-d*d/(radius*radius));
    }
    return saturate(1-sum*u_rkParams.z*0.16);
}
#endif

#ifdef RK_Denoise
float bilateral(float2 uv) {
    float4 g = info(uv);
    if (g.w==0) return 1;
    float total = 0, ao = 0;
    [loop] for (int y=-2;y<=2;y++) {
        [loop] for (int x=-2;x<=2;x++) {
            float2 q = safeUV(uv+float2(x,y)*u_rkPixel.xy);
            float4 h = info(q);
            float w = exp2(-0.42*(x*x+y*y)-abs(g.w-h.w)*18/u_rkParams.x);
            w *= pow(saturate(dot(g.xyz,h.xyz)),8);
            if (h.w==0) w = 0;
            ao += extra.SampleLevel(s_rkExtra,q,0).r*w;
            total += w;
        }
    }
    return total>0 ? ao/total : 1;
}
#endif

#ifdef RK_Focus
float coc(float z) {
    float r = u_rkParams.y*(1-u_rkParams.x/max(z,0.0001));
    if (z==0) r = u_rkParams.y;
    return clamp(r,-u_rkParams.z,u_rkParams.w);
}
float3 bokeh(float2 uv,float3 center) {
    float z = info(uv).w;
    float r = coc(z);
    float extent = abs(r);
    if (extent<0.5) return center;
    float3 color = center;
    float total = 1;
    [loop] for (int i=0;i<48;i++) {
        float a = i*2.399963;
        float d = extent*sqrt((i+0.5)/48);
        float2 q = safeUV(uv+float2(cos(a),sin(a))*d*u_rkPixel.xy);
        float sampleZ = info(q).w;
        float weight = saturate(abs(coc(sampleZ))-d+1);
        // Do not bleed a sharp foreground edge into the distant blur.
        if (r>0 && sampleZ>0 && sampleZ<u_rkParams.x) weight = 0;
        color += scene(q)*weight;
        total += weight;
    }
    return color/total;
}
#endif

#ifdef RK_Grade
// A horizontal strip of blue slices. Bilinear RG, explicit interpolation in B.
float3 lookup(float3 c, float n) {
    float3 v = saturate(c)*(n-1);
    float2 uv = (v.xy+0.5+float2(floor(v.z)*n,0))/float2(n*n,n);
    float2 next = uv+float2(floor(v.z)<n-1 ? 1/n:0,0);
    return lerp(extra.SampleLevel(s_rkExtra,uv,0).rgb,extra.SampleLevel(s_rkExtra,next,0).rgb,frac(v.z));
}
#endif

#ifdef RK_TAA
float4 temporal(float2 uv,float3 current) {
    float4 velocity = aux.SampleLevel(s_rkAux,uv,0);
    float z = info(uv).w;
    float2 oldUV = uv-velocity.xy;
    if (z==0 || velocity.w<0.5 || u_rkParams.x==0 || any(oldUV<=0) || any(oldUV>=1))
        return float4(current,z);
    float4 old = extra.SampleLevel(s_rkExtra,safeUV(oldUV),0);
    if (abs(old.a-velocity.z)>max(0.025,velocity.z*0.025)) return float4(current,z);
    float3 lo = current, hi = current;
    [unroll] for (int i=-1;i<=1;i++) {
        [unroll] for (int j=-1;j<=1;j++) {
            float3 c = scene(uv+float2(i,j)*u_rkPixel.xy);
            lo = min(lo,c);
            hi = max(hi,c);
        }
    }
    float weight = u_rkParams.x*lerp(1,0.35,saturate(length(velocity.xy*u_rkPixel.zw)/12));
    return float4(lerp(current,clamp(old.rgb,lo,hi),weight),z);
}
#endif

float4 main(float4 pos:SV_POSITION,float2 uv:TEXCOORD0):SV_TARGET {
    float3 c = scene(uv);
#if defined(RK_Display)
    c = saturate(c);
    c = lerp(c*12.92,1.055*pow(c,1/2.4)-0.055,step(0.0031308,c));
#elif defined(RK_Linear)
    return float4(c,1);
#elif defined(RK_Tone)
    c = clamp(c*u_rkParams.x,0,65504);
    c = saturate((c*(2.51*c+0.03))/(c*(2.43*c+0.59)+0.14));
#elif defined(RK_Glow)
    float2 a = u_rkPixel.xy, b = min(4*a,0.5);
    c += u_rkParams.x*(0.55*extra.SampleLevel(s_rkExtra,clamp(uv,a,1-a),0).rgb+
                       0.45*aux.SampleLevel(s_rkAux,clamp(uv,b,1-b),0).rgb);
#elif defined(RK_FXAA)
    c = fxaa(uv,c);
#elif defined(RK_AO)
    c = occlusion(uv);
#elif defined(RK_Denoise)
    c *= bilateral(uv);
#elif defined(RK_Focus)
    c = bokeh(uv,c);
#elif defined(RK_Grade)
    c = max(0,(c*u_rkParams.xyz*u_rkParams.w-0.18)*u_rkSecond.x+0.18);
    if (u_rkSecond.y>0) c = lerp(c,lookup(c,u_rkSecond.y),saturate(u_rkSecond.z));
#elif defined(RK_TAA)
    return temporal(uv,c);
#elif defined(RK_Inspect)
    float4 g = info(uv);
    if (g.w<=0) return float4(0,0,0,1);
    c = saturate((g.w-u_rkParams.y)/(u_rkParams.z-u_rkParams.y));
    if (u_rkParams.x==1) c = g.xyz*0.5+0.5;
    if (u_rkParams.x==2) c = float3(0.5+extra.SampleLevel(s_rkExtra,uv,0).xy,0);
#else
#error Unknown RenderKit pass
#endif
    return float4(clamp(c,0,65504),1);
}
