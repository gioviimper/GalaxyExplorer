#include <RealityKit/RealityKit.h>
#include "OrbitalGeometry.h"
#include "OrbitalLighting.h"

// Fine optical-depth variations separate the bands without extra draw calls.
[[visible]] void orbitalRing(realitykit::surface_parameters p) {
    float4 band = p.uniforms().custom_parameter();
    int body = int(band.w);
    float3 pos = p.geometry().model_position();
    float r = length(pos.xz);
    float pixel = fwidth(r);
    float density = ringDensity(r,band.xyz,body,pixel);
    float4x4 model = p.uniforms().model_to_world();
    float3 center = model[3].xyz;
    float3 offset = p.geometry().world_position() - center;
    float3 light = length(center) > 0.1f ? normalize(-center) : sunlightFor(body);
    // The planetary shadow falls only on the far side of the rings. Use
    // normalized distance so the same shader works in the scaled overview.
    float radius = length(model[0].xyz);
    float separation = length(cross(offset,light))/radius;
    float shadow = dot(offset,light) < 0 ? smoothstep(0.965f,1.035f,separation) : 1.f;
    float exposure = abs(dot(normalize(model[1].xyz),light));
    float illumination = (0.50f + 0.56f*sqrt(exposure))*(0.095f+0.905f*shadow);
    float3 tint = float3(p.material_constants().base_color_tint().rgb);
    float tone = 0.66f + 0.34f*density;
    p.surface().set_emissive_color(half3(tint*illumination*tone));
    p.surface().set_opacity(half(density));
}

// Object-space roughness stays attached to the moving particles. Suppress
// frequencies smaller than a screen pixel to avoid sparkle at a distance.
static float stoneNoise(float3 coord) {
    float3 cell = floor(coord);
    float3 f = fract(coord);
    f = f*f*(3-2*f);
    float4 seed = dot(cell,float3(1,57,113)) + float4(0,1,57,58);
    float4 values = mix(fract(sin(seed)*4375.3f),fract(sin(seed+113)*4375.3f),f.z);
    return mix(mix(values.x,values.y,f.x),mix(values.z,values.w,f.x),f.y);
}

// Facet normals follow each ice fragment as its lane orbits. Keep the dark
// hemisphere legible with weak light reflected from the nearby planet.
[[visible]] void orbitalFragment(realitykit::surface_parameters p) {
    int body = int(p.uniforms().custom_parameter().w);
    float3 pos = p.geometry().world_position();
    float3 light = sunlightFor(body);
    float3 normal = normalize(cross(dfdx(pos),dfdy(pos)));
    float3 eye = eyeInModel(p.uniforms().model_to_view());
    float3 sight = normalize((p.uniforms().model_to_world()*float4(eye-p.geometry().model_position(),0)).xyz);
    if (dot(normal,sight)<0) normal = -normal;
    float3 local = p.geometry().model_position();
    float pixel = length(fwidth(local));
    float detail = 1-smoothstep(0.002f,0.012f,pixel);
    float grain = stoneNoise(local*310);
    float pits = stoneNoise(local*112 + 1.8f*grain);
    float3 smoothNormal = normalize(p.geometry().normal());
    if (dot(smoothNormal,sight)<0) smoothNormal = -smoothNormal;
    normal = normalize(mix(normal,smoothNormal,0.45f));
    float3 roughness = float3(grain-0.5f,pits-0.5f,stoneNoise(local*185)-0.5f);
    normal = normalize(normal + detail*roughness*0.49f);
    float shadow = dot(pos,light)<0 ? smoothstep(0.94f,1.05f,length(cross(pos,light))) : 1.f;
    float diffuse = max(dot(normal,light),0.f);
    float glint = pow(saturate(dot(normal,normalize(light+sight))),20.f);
    float mottling = 0.52f + 0.47f*stoneNoise(local*14) + detail*(0.39f*pits + 0.25f*grain - 0.33f);
    float3 mineral = body == 6 ? float3(0.79,0.77,0.74) : float3(0.32,0.33,0.35);
    float3 color = mineral*mottling*(0.075f+shadow*(0.10f+0.93f*diffuse));
    color += shadow*glint*(body == 6 ? 0.34f : 0.065f);
    p.surface().set_emissive_color(half3(color));
}
