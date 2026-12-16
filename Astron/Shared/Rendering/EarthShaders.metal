#include "OrbitalSampling.h"

// The cloud map drifts relative to the terrain while sunlight stays in world space.
[[visible]] void terrestrialDisk(realitykit::surface_parameters p) {
    float4 control = p.uniforms().custom_parameter();
    float t = p.uniforms().time() * control.w;
    float3 n = normalize(p.geometry().model_position());
    float2 uv = globeUV(n);
    float3 ground = earthSample(p.textures().custom(),uv).rgb;
    // Recover fine coastline contrast without sharpening unresolved pixels.
    float3 low = float3(p.textures().custom().sample(globeSampler,uv,level(2.f)).rgb);
    float footprint = max(length(dfdx(uv)),length(dfdy(uv)))*float(p.textures().custom().get_width());
    ground = max(float3(0),ground + 0.32f*(ground-low)*(1-smoothstep(1.f,4.f,footprint)));
    float lat = (uv.y - 0.5f) * M_PI_F;
    float wave = 6*M_PI_F*uv.x + 5*lat + 0.13f*t;
    float2 wind = float2(0.006f*sin(0.09f*t + 8*lat) + 0.0015f*sin(wave), 0.0018f*cos(wave));
    float2 cloudUV = uv + float2(-t/320.f, 0) + wind * cos(lat) * cos(lat);
    // The high-resolution cloud mosaic stores coverage in grayscale, not alpha.
    float coverage = sqrt(saturate(earthSample(p.textures().base_color(),cloudUV).r));
    float3 world = normalize(p.geometry().world_position());
    float3 sun = normalize(float3(3.6,2,5.5));
    float light = dot(world,sun);
    float3 sight = normalize(eyeInModel(p.uniforms().model_to_view())-n);
    float mu = saturate(dot(n,sight));
    // A soft twilight and cool fill preserve cloud detail on the dark hemisphere.
    float daylight = smoothstep(-0.15f,0.19f,light);
    float direct = smoothstep(-0.12f,0.32f,light)*max(0.f,0.12f+light);
    float3 fill = float3(0.105,0.145,0.21);
    // Offset the cloud shadow toward the night side, keeping coasts readable.
    float3 localSun = (float4(sun,0)*p.uniforms().model_to_world()).xyz;
    float2 shift = globeUV(normalize(n + 0.004f * localSun)) - uv;
    shift.x -= round(shift.x);
    float shadow = sqrt(saturate(earthSample(p.textures().base_color(),cloudUV+shift).r));
    float3 color = ground * (fill + direct*(1-0.33f*shadow));
    // Approximate ocean glints from blue-dominant pixels, below the cloud layer.
    float ocean = smoothstep(0.005f,0.055f,ground.b-max(ground.r,ground.g));
    float3 eyeWorld = (p.uniforms().model_to_world()*float4(sight,0)).xyz;
    // A broad glint from waves surrounds the brighter specular core.
    float alignment = saturate(dot(reflect(-sun,world),normalize(eyeWorld)));
    float highlight = 0.65f*pow(alignment,92.f) + 0.35f*pow(alignment,16.f);
    color += float3(0.46,0.53,0.58)*highlight*ocean*daylight;
    // City lights fade through twilight and remain behind cloud cover.
    float3 night = earthSample(p.textures().emissive_color(),uv).rgb;
    float cities = smoothstep(0.025f,0.46f,night.r);
    color += float3(1,0.63,0.27)*cities*(1-smoothstep(-0.19f,0.01f,light))*0.85f;
    float cloudRelief = clamp(coverage-shadow,-0.45f,0.45f);
    float3 cloudLight = float3(0.15,0.19,0.26) + (1.03f+0.38f*cloudRelief)*direct;
    color = mix(color,cloudLight,0.92f*coverage);
    // Longer paths through the atmosphere soften distant terrain near the limb.
    float path = 1.f/max(0.12f,mu) - 1.f;
    float3 transmission = exp(-float3(0.028,0.054,0.106)*path);
    color = color*transmission + (1-transmission)*float3(0.21,0.46,0.92)*(0.18f+0.82f*daylight);
    color += float3(0.16,0.053,0.015)*exp(-abs(light)*30.f)*pow(1-mu,2.f);
    color += float3(0.007,0.017,0.036)*(1-daylight);
    p.surface().set_emissive_color(half3(exposeDisk(color)));
}
