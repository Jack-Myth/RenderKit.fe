#include "Weather.hlsl"
#include <rk/Shadow.hlsl>
Texture2D atlas:register(t0);
SamplerState s_rkMap:register(s0);
float4 u_rkEye,u_rkAir[6],u_rkFlags;
float4 main(V i):SV_TARGET {
    float3 p=i.p;
    float3 v=normalize(u_rkEye.xyz-p);
    int id=int(i.uv.z+.5);
    if(id==24) {
        if(u_rkFlags.w!=0) return float4(.24,.56,.62,1);
        float2 skyUV=float2(v.x-v.z, v.y)*float2(3,12)+float2(T*.021,0);
        float cloud=.73*noise(skyUV)+.27*noise(2.21*skyUV);
        float edge=saturate(.51+.38*v.y);
        float3 sky=lerp(float3(.935,.988,.994),float3(.52,.835,.955),edge);
        return float4(lerp(sky,1,.64*smoothstep(.4,.754,cloud)),1);
    }
    if(u_rkFlags.w!=0) clip((p.y-u_rkAir[5].z)*u_rkFlags.w);
    float3 n=i.n*rsqrt(max(1e-6,dot(i.n,i.n)));
    if(dot(n,v)<0) n=-n;
    float3 c=i.col.rgb;
    int layer;
    float shadow=shadowAt(0,p,n,1,layer);
    float3 L=normalize(float3(.77,1,-.41));
    float sun=sunlight(p.xz);
    float direct=saturate(dot(n,L));
    float facing=.32*smoothstep(.0,.07,direct)+.41*smoothstep(.34,.48,direct)+.27*direct;
    float3 sky=float3(.584,.743,.821)+.116*n.y;
    float3 light=lerp(sky,float3(1.075,1.035,.97),shadow*sun*facing);
    float h=pow(saturate(dot(n,normalize(L+v))),54);
    float fres=pow(1-saturate(dot(n,v)),4);
    float2 q=p.xz+p.y*float2(.47,1.31);
    float stain=noise(q*4)*.64+noise(31*q)*.36;
    float grain=hash(floor(q*126));
    float grit=saturate(1-length(fwidth(q))*16);
    if(id==1 || id==2) {
        c*=.928+.09*stain+.057*grit*(grain-.5)+.055*step(.62,stain);
        if(id==2) {
            c*=lerp(float3(.44,.62,.604),1,smoothstep(.09,.165,p.y+.14*stain-.11));
            c*=.83+.17*step(.353,p.y+.173*stain);
        }
        if(id==1) c+=.16*fres+.064*shadow*sun*step(.38,stain);
    }
    if(id==3) c*=.87+.17*noise(q*float2(5,98));
    if(id==4) c*=.92+.14*step(.54,stain);
    if(id==5) c=lerp(c,float3(.713,.33,.16),smoothstep(.778,.92,stain)*.77);
    if(id==9) c=atlas.SampleLevel(s_rkMap,i.uv.xy,0).rgb;
    if(id==10) c*=.8+.18*sin(138*(p.x+p.y+p.z));
    if(id==17) {
        c=lerp(float3(.13,.185,.211),float3(1,.745,.106),step(.48,frac((p.x+p.z+p.y*.65)*1.99)));
        if(stain>.79) c=float3(.77,.76,.721);
    }
    c=c*light+.036*float3(.35,.77,.92)+(.058*fres+.26*h*sun*shadow)*float3(1,.926,.706);
    if(id==6) c=1.18*i.col.rgb;
    if(id==11) c=i.col.rgb*(.83+1.53*u_weather.w);
    if(id==8 || p.y<.05) {
        float f=sin(q.x*15+T+3*sin(q.y*7+T))+sin(q.y*18-T+sin(q.x*15-T));
        c+=float3(.095,.164,.171)*sun*smoothstep(1.38,1.78,f);
    }
    if(p.y<0) c=lerp(c*float3(.64,.951,.953),float3(.073,.53,.56),saturate(-p.y*.24));
    float mist=saturate((-p.z-6.6)*.082)*(.55+.45*noise(p.xz*.56+T*.071));
    c=lerp(c,float3(.826,.962,1),mist);
    return float4(pow(max(c,0),2.2),1);
}
