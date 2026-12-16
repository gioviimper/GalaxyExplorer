#pragma once

#include <metal_stdlib>
using namespace metal;

// Detail meshes use unit scale. Invert the rigid model-to-view transform
// on the GPU so dragging and zooming never require a new material.
static float3 eyeInModel(float4x4 m) {
    return -float3(dot(m[0].xyz,m[3].xyz),dot(m[1].xyz,m[3].xyz),dot(m[2].xyz,m[3].xyz));
}
