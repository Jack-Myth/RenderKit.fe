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

#if defined(RK_AO) || defined(RK_SSR) || defined(RK_GTAO)
float3 viewPosition(float2 uv, float depth) {
    float2 xy = (uv*float2(2,-2)+float2(-1,1)-u_rkSecond.zw)*u_rkSecond.xy;
    return float3(xy*lerp(depth,1,u_rkParams.w),-depth);
}
#endif

#ifdef RK_SSR
float3 reflections(float2 uv,float3 c) {
    float4 g = info(uv);
    float reflectivity = extra.SampleLevel(s_rkExtra,uv,0).g;
    if (g.w<=0 || reflectivity<=0) return c;
    float3 start = viewPosition(uv,g.w);
    float3 eye = u_rkParams.w>0 ? float3(0,0,1) : normalize(-start);
    float3 n = normalize(g.xyz);
    float3 ray = reflect(-eye,n);
    start += n*min(0.02,0.005*g.w);
    float last = 0;
    [loop] for (int i=1;i<=64;i++) {
        float travel = u_rkParams.x*i*i/4096;
        float3 p = start+ray*travel;
        if (p.z>=-0.001) break;
        float2 q = (p.xy/lerp(-p.z,1,u_rkParams.w)/u_rkSecond.xy+u_rkSecond.zw)*float2(0.5,-0.5)+0.5;
        if (any(q<=0) || any(q>=1)) break;
        float4 h = info(q);
        float gap = -p.z-h.w;
        if (h.w>0 && gap>=0 && gap<u_rkParams.y+travel-last && dot(ray,h.xyz)<-0.02) {
            float2 edge = min(q,1-q);
            float mask = saturate(12*min(edge.x,edge.y))*(1-travel/u_rkParams.x);
            float fresnel = 0.18+0.82*pow(1-saturate(dot(n,eye)),5);
            return lerp(c,scene(q),saturate(mask*fresnel*u_rkParams.z*reflectivity));
        }
        last = travel;
    }
    return c;
}
#endif

#ifdef RK_GTAO
// Search the two horizons of each view-aligned slice and integrate cosine
// visibility over the arc between them, projected onto the surface normal.
float gtao(float2 uv) {
    float4 g = info(uv);
    if (g.w<=0) return 1;
    float3 origin = viewPosition(uv,g.w);
    float3 v = u_rkParams.w>0 ? float3(0,0,1) : normalize(-origin);
    float radius = u_rkParams.x;
    float pixels = radius*u_rkPixel.w/(2*u_rkSecond.y*lerp(g.w,1,u_rkParams.w));
    float visible = 0;
    [loop] for (int s=0;s<6;s++) {
        float a = (s+0.5)*3.14159265/6;
        float2 dir = float2(cos(a),sin(a));
        float3 axis = normalize(cross(v,float3(dir.x,-dir.y,0)));
        float3 t = cross(axis,v);
        float3 proj = g.xyz-axis*dot(g.xyz,axis);
        float angle = atan2(dot(proj,t),max(1e-5,dot(proj,v)));
        [loop] for (int signDir=-1;signDir<=1;signDir+=2) {
            float horizon = -1;
            [loop] for (int j=1;j<=6;j++) {
                float2 q = uv+round(dir*signDir*(pixels*j*j/36))*u_rkPixel.xy;
                if (any(q<=0) || any(q>=1)) continue;
                float depth = info(q).w;
                float3 offset = viewPosition(q,depth)-origin;
                float d = length(offset);
                if (depth<=0 || d<1e-4 || d>=radius) continue;
                float cosine = dot(v,offset)/d-u_rkParams.y;
                horizon = max(horizon,lerp(cosine,-1,d*d/(radius*radius)));
            }
            float h = clamp(signDir*acos(clamp(horizon,-1,1)),angle-1.570796,angle+1.570796);
            visible += length(proj)*(cos(angle)+2*h*sin(angle)-cos(2*h-angle))*0.25;
        }
    }
    return saturate(1-u_rkParams.z*(1-visible/6));
}
#endif

#ifdef RK_Weights
float edgeWeight(float2 uv,float2 axis,int channel) {
    if (scene(uv)[channel]<0.5) return 0;
    float2 ends = 1;
    [unroll] for (int side=0;side<2;side++) {
        [unroll] for (int i=1;i<=12;i++) {
            if (scene(uv+axis*(side==0 ? -i:i))[channel]<0.5) break;
            ends[side]++;
        }
    }
    // Integrate the uncovered fraction of a pixel along a linear edge.
    // Opposite crossings form a stair step. Matching crossings mark corners.
    float2 across = axis.yx*u_rkPixel.xy/u_rkPixel.yx;
    float2 a = uv-axis*(ends.x-1);
    float2 b = uv+axis*ends.y;
    int other = 1-channel;
    float first = scene(a)[other]-scene(a-across)[other];
    float last = scene(b)[other]-scene(b-across)[other];
    float span = ends.x+ends.y-1;
    if (first==0 && last==0) return 0;
    if (first*last>0) return 0.125/span;
    float center = (ends.x-0.5)/span;
    float halfWidth = 0.5/span;
    float left = lerp(first,last,center-halfWidth);
    float right = lerp(first,last,center+halfWidth);
    if (left*right<0) return 0.25*(left*left+right*right)/(abs(left)+abs(right));
    return 0.25*abs(left+right);
}
#endif

#ifdef RK_AO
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
#elif defined(RK_SSR)
    c = reflections(uv,c);
#elif defined(RK_GTAO)
    c = gtao(uv);
#elif defined(RK_Outline)
    float4 g = info(uv);
    float edge = 0;
    [unroll] for (int i=0;i<4;i++) {
        float2 offset = i<2 ? float2(1,0):float2(0,1);
        float2 q = safeUV(uv+offset*(i%2==0 ? 1:-1)*u_rkPixel.xy*u_rkParams.y);
        float4 h = info(q);
        if (u_rkParams.z>0) {
            float center = extra.SampleLevel(s_rkExtra,uv,0).r;
            float neighbor = extra.SampleLevel(s_rkExtra,q,0).r;
            edge = max(edge,abs(center-neighbor));
            continue;
        }
        if (g.w>0 || h.w>0) {
            float dz = abs(g.w-h.w)/max(0.001,max(g.w,h.w));
            edge = max(edge,max(smoothstep(0.02,0.09,dz),smoothstep(0.12,0.4,1-dot(g.xyz,h.xyz))));
        }
    }
    c = lerp(c,u_rkSecond.rgb,saturate(edge*u_rkParams.x));
#elif defined(RK_MotionBlur)
    float4 motion = extra.SampleLevel(s_rkExtra,uv,0);
    float2 delta = motion.xy*u_rkParams.x;
    float count = length(delta*u_rkPixel.zw);
    if (motion.w>0.5 && count>0.5) {
        delta *= min(1,u_rkParams.y/count);
        float total = 1;
        float z = info(uv).w;
        [loop] for (int i=1;i<=16;i++) {
            float2 q = uv-delta*(i/16.0);
            float other = info(q).w;
            if (other>0 && other<z*0.95) continue;
            c += scene(q);
            total++;
        }
        c /= total;
    }
#elif defined(RK_Edges)
    float y = luma(c);
    float2 diff = abs(y-float2(luma(scene(uv-float2(u_rkPixel.x,0))),luma(scene(uv-float2(0,u_rkPixel.y)))));
    float right = abs(y-luma(scene(uv+float2(u_rkPixel.x,0))));
    float bottom = abs(y-luma(scene(uv+float2(0,u_rkPixel.y))));
    float local = max(max(diff.x,diff.y),max(right,bottom));
    c = float3(step(max(0.06,max(0.12*y,0.5*local)),diff),0);
#elif defined(RK_Weights)
    c = float3(edgeWeight(uv,float2(0,u_rkPixel.y),0),edgeWeight(uv,float2(u_rkPixel.x,0),1),0);
#elif defined(RK_MorphAA)
    float2 x = float2(u_rkPixel.x,0), y = float2(0,u_rkPixel.y);
    float4 w = float4(extra.SampleLevel(s_rkExtra,uv,0).rg,
        extra.SampleLevel(s_rkExtra,safeUV(uv+x),0).r,extra.SampleLevel(s_rkExtra,safeUV(uv+y),0).g);
    float3 sum = w.x*scene(uv-x)+w.y*scene(uv-y)+w.z*scene(uv+x)+w.w*scene(uv+y);
    c += (sum-c*dot(w,1))*saturate(u_rkParams.x)/max(1,dot(w,1));
#elif defined(RK_Flare)
    float2 dir = uv-0.5;
    [unroll] for (int i=1;i<=5;i++) {
        float2 q = 0.5-dir*(i*0.43);
        float fade = saturate(1-2*length(q-0.5));
        float3 ghost = max(0,scene(q)-u_rkParams.z);
        c += ghost*u_rkParams.x*fade*lerp(float3(1,0.49,0.23),float3(0.21,0.76,1),i/5.0);
    }
#elif defined(RK_Lens)
    float2 dir = uv-0.5;
    float r = dot(dir,dir)*2;
    float2 q = uv+dir*r*u_rkParams.x;
    c = float3(scene(q+dir*r*u_rkParams.y).r,scene(q).g,scene(q-dir*r*u_rkParams.y).b);
#elif defined(RK_Meter)
    float value = 0, weight = 0;
    [unroll] for (int y=0;y<4;y++) {
        [unroll] for (int x=0;x<4;x++) {
            float2 pixel = floor(pos.xy)*4+float2(x,y);
            if (any(pixel>=u_rkPixel.zw)) continue;
            float3 v = scene((pixel+0.5)*u_rkPixel.xy);
            float w = u_rkParams.x==0 ? 1:v.y;
            value += w*(u_rkParams.x==0 ? log2(max(0.0001,dot(v,float3(0.2126,0.7152,0.0722)))):v.x);
            weight += w;
        }
    }
    return float4(value/max(weight,1e-7),weight/16,0,1);
#elif defined(RK_Adapt)
    float target = clamp(u_rkParams.x*exp2(-c.x),u_rkParams.y,u_rkParams.z);
    c = u_rkParams.w>=1 ? target : lerp(extra.SampleLevel(s_rkExtra,uv,0).x,target,u_rkParams.w);
#elif defined(RK_Exposure)
    c *= extra.SampleLevel(s_rkExtra,uv,0).x;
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
