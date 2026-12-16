#pragma once

#include <metal_stdlib>
#include <RealityKit/RealityKit.h>
#include "OrbitalGeometry.h"

// Derive longitude from the unit sphere instead of relying on mesh UV seams.
constexpr sampler globeSampler(coord::normalized, s_address::repeat, t_address::clamp_to_edge,
                               filter::linear, mip_filter::linear);
static float2 globeUV(float3 n) {
    return float2(0.5f + atan2(n.x, n.z) / (2 * M_PI_F),
                  acos(clamp(n.y, -1.f, 1.f)) / M_PI_F);
}

// atan2 jumps by a full turn at the date line. Use the shortest longitudinal
// derivative so Metal never samples a blurry mip level along that meridian.
template<typename Map>
static float4 sphereSample(Map map, float2 uv) {
    float2 dx = dfdx(uv), dy = dfdy(uv);
    dx.x -= round(dx.x);
    dy.x -= round(dy.x);
    return float4(map.sample(globeSampler, uv, gradient2d(dx,dy)));
}

// Blend only the narrow border of the source image, including the drifting
// cloud map. The two sides converge to the same color at the wrap point.
template<typename Map>
static float4 earthSample(Map map, float2 uv) {
    float4 local = sphereSample(map, uv);
    float4 opposite = sphereSample(map, float2(-uv.x,uv.y));
    float edge = min(fract(uv.x), 1-fract(uv.x));
    return mix(local,opposite,0.5f*(1-smoothstep(0.f,0.0025f,edge)));
}

// Compress only bright highlights to retain structure in sunlit clouds.
static float3 exposeDisk(float3 rgb) {
    float peak = max(rgb.r,max(rgb.g,rgb.b));
    float excess = max(0.f,peak-0.72f);
    return max(float3(0),rgb)*(1.f-excess*excess/((0.28f+excess)*max(peak,0.001f)));
}
