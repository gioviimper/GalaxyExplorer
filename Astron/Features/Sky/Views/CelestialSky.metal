#include <metal_stdlib>
using namespace metal;

// Invert SkyProjection at each pixel. The NASA SVS panorama is centered on RA zero.
[[ stitchable ]] half4 celestialSky(float2 position, float4 camera, float4 observer,
                                    float4 sun, float4 moon, texture2d<half> panorama) {
    float2 q = (position - camera.xy*0.5f)*float2(1,-1)*camera.z;
    float a = camera.w, h = observer.x;
    float3 front = float3(sin(a)*cos(h),cos(a)*cos(h),sin(h));
    float3 right = float3(cos(a),-sin(a),0);
    float3 dir = normalize((1-dot(q,q))*front+2*q.x*right+2*q.y*cross(right,front));
    float lat = observer.y;
    float x = dir.z*cos(lat)-dir.y*sin(lat);
    float ra = observer.z+atan2(dir.x,x);
    float dec = asin(clamp(dir.y*cos(lat)+dir.z*sin(lat),-1.f,1.f));
    float2 uv = float2(0.5f-ra/(2*M_PI_F),0.5f-dec/M_PI_F);
    constexpr sampler sky(s_address::repeat,t_address::clamp_to_edge,filter::linear);
    float3 stars = float3(panorama.sample(sky,uv).rgb);
    // Suppress chroma artifacts in faint background stars. Catalog stars carry their own color.
    stars = mix(float3(dot(stars,float3(0.24,0.65,0.11))),stars,0.2f);
    float horizon = exp(-max(dir.z,0.f)*6);
    float glow = pow(saturate(dot(dir,sun.xyz)),8.f);
    float twilight = exp(-abs(sun.z+0.06f)*12)*sun.w;
    float day = smoothstep(-0.2f,0.07f,sun.z)*sun.w;
    float3 color = float3(0.011,0.022,0.056)+horizon*float3(0.07,0.09,0.13);
    color += min(stars*1.15f,float3(0.55))*observer.w*(1-day)*(1-0.7f*horizon);
    color += day*mix(float3(0.08,0.32,0.64),float3(0.57,0.66,0.75),horizon);
    color += float3(0.88,0.34,0.08)*twilight*(0.2f+glow)*sqrt(horizon);
    color += float3(0.14,0.17,0.22)*moon.w*pow(saturate(dot(dir,moon.xyz)),18.f);
    color += float3(1,0.83,0.52)*pow(saturate(dot(dir,sun.xyz)),320.f);
    return half4(half3(mix(float3(0.009,0.012,0.022),color,smoothstep(-0.012f,0.f,dir.z))),1);
}