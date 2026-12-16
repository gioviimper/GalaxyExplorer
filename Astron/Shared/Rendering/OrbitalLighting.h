#pragma once

#include <metal_stdlib>
using namespace metal;

// The absolute value of w identifies the planet by orbital order. Negative
// values freeze the winds for Reduce Motion, VoiceOver and inactive scenes.
static float3 sunlightFor(int body) {
    switch (body) {
        case 1: return normalize(float3(-6,2,3));
        case 2: return normalize(float3(-5,2,4));
        case 4: return normalize(float3(4,3,4));
        case 5: return normalize(float3(-4,2,6));
        case 6: return normalize(float3(-4,3,6));
        case 7: return normalize(float3(4,2,5));
        case 8: return normalize(float3(-4,3,5));
        default: return normalize(float3(3.6,2,5.5));
    }
}

// Optical density changes across the width of a ring. Filter fine structure
// at small projected sizes so the concentric lines do not shimmer during zoom.
static float ringDensity(float r, float3 band, int body, float pixel) {
    float width = band.y-band.x;
    float u = (r-band.x)/width;
    float edge = min(u,1-u);
    float taper = body == 5 ? 0.45f : (body == 6 ? 0.055f : 0.28f);
    float density = smoothstep(0.f,taper,edge);
    if (body == 6) {
        float medium = 1-smoothstep(0.009f,0.032f,pixel);
        float fine = 1-smoothstep(0.002f,0.010f,pixel);
        float ripple = sin(127*r + 1.8f*sin(53*r)) + 0.55f*sin(193*r);
        density *= 0.90f + 0.10f*sin(37*r) + 0.11f*medium*ripple
                  + 0.09f*fine*sin(592*r+sin(103*r));
        // A thin gap toward the outer edge of the A ring.
        density *= 1-0.78f*(1-smoothstep(0.003f,0.009f+pixel*0.25f,abs(r-2.214f)))*medium;
    }
    return saturate(density*band.z);
}


