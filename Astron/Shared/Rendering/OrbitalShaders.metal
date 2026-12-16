#include "OrbitalSampling.h"
#include "OrbitalLighting.h"

// Smooth turbulence in globe space. Rotating the model carries the
// pattern with it, including at the poles and across the texture meridian.
static float turbulence(float3 p) {
    float3 cell = floor(p);
    float3 f = fract(p);
    f = f*f*(3.f-2.f*f);
    float key = dot(cell,float3(1,157,113));
    float4 corners = key + float4(0,1,157,158);
    float4 lo = fract(sin(corners)*4375.5453f);
    float4 hi = fract(sin(corners+113.f)*4375.5453f);
    float4 z = mix(lo,hi,f.z);
    float2 y = mix(z.xy,z.zw,f.y);
    return mix(y.x,y.y,f.x)-0.5f;
}

// Preserve the original solar map and its bright active regions. Gentle
// convection modulates the local brightness without painting over the texture.
static float3 plasmaSurface(float3 n, float t, float3 image) {
    float2 a = globeUV(n) * 2 * M_PI_F;
    float q = t * 0.62f;
    float granules = sin(83*a.x + 2*sin(39*a.y + q)) * cos(46*a.y + sin(71*a.x - q));
    float hot = sin(31*a.x + 17*a.y + q) * sin(21*a.y - 13*a.x - q);
    float cells = sin(17*a.x + 1.5f*sin(9*a.x + 5*a.y + q) + q)
        * cos(12*a.y + 1.6f*hot - 0.65f*q);
    float flow = sin(0.5f*a.y)*(0.09f*granules + 0.11f*hot + 0.16f*cells);
    return image*(1.0f + flow) + smoothstep(0.12f,0.34f,flow)*float3(0.14,0.15,0.055);
}

[[visible]] void solarDisk(realitykit::surface_parameters p) {
    float4 control = p.uniforms().custom_parameter();
    float t = p.uniforms().time() * control.w;
    float3 n = normalize(p.geometry().model_position());
    float2 uv = globeUV(n);
    float2 a = uv * 2 * M_PI_F;
    float phase = t * 0.52f;
    float cell = 6 * a.x + 1.4f * sin(4 * a.y + phase);
    float eddy = 11 * a.x - 6.5f * a.y + 1.2f * cos(cell - phase);
    float pole = sin(a.y * 0.5f);
    uv += pole * (0.0035f * float2(cos(phase + cell), sin(phase + cell))
        + float2(0.0016f * sin(eddy - phase), 0.0022f * cos(eddy + phase)));
    float3 color = plasmaSurface(n,t,sphereSample(p.textures().custom(),uv).rgb);
    float mu = saturate(dot(n,normalize(eyeInModel(p.uniforms().model_to_view())-n)));
    // Granulation follows the convective flow and fades before it aliases.
    float3 cells = n*165.f + float3(0,t*0.32f,0);
    float grain = turbulence(cells + turbulence(n*38.f+t*0.12f)*2.f);
    color *= 1.f + 0.32f*grain*(1-smoothstep(0.45f,1.3f,length(fwidth(cells))));
    // Limb darkening and a thin incandescent edge retain the spherical silhouette.
    color *= 0.55f + 0.60f*mu;
    color += float3(0.32,0.095,0.012)*pow(1-mu,8.f);
    p.surface().set_emissive_color(half3(exposeDisk(color)));
}

static float3 hazeTint(int body) {
    switch (body) {
        case 2: return float3(1,0.68,0.29);
        case 4: return float3(0.82,0.28,0.08);
        case 5: case 6: return float3(0.58,0.43,0.27);
        case 7: return float3(0.19,0.74,0.92);
        default: return float3(0.13,0.46,1);
    }
}

[[visible]] void planetaryDisk(realitykit::surface_parameters p) {
    float4 control = p.uniforms().custom_parameter();
    int body = int(abs(control.w));
    float t = control.w > 0 ? p.uniforms().time() : 0.f;
    float3 n = normalize(p.geometry().model_position());
    float2 uv = globeUV(n);
    float lat = (uv.y - 0.5f) * M_PI_F;
    float lon = uv.x * 2 * M_PI_F;
    float belt = cos(lat) * cos(lat);
    float2 terrain = uv;

    // Bound displacements so alternating jets cannot stretch the map over time.
    if (body == 5 || body == 6) {
        float phase = t * (body == 5 ? 0.19f : 0.12f) + 6*lat;
        float speed = 0.004f;
        // The deeper belts drift slowly beneath the faster upper cloud deck.
        if (body == 5) terrain.x += 0.003f*t;
        terrain.x += speed * belt * sin(16*lat) * (0.78f*sin(phase) + 0.22f*sin(4*lon-1.7f*phase));
    } else if (body == 7 || body == 8) {
        // Advect the original blue storm belt together with its vortex centers.
        float drift = body == 8 ? 0.003f*t : 0.f;
        float latitudeRange = body == 8 ? 0.065f : 0.16f;
        terrain.x += drift;
        // Local vortices on the ice giants wrap continuously across longitude.
        for (int i=0; i<4; ++i) {
            float2 center = float2(0.12f + i*0.25f, 0.5f + latitudeRange*sin(i*2.1f));
            float2 d = uv + float2(drift,0) - center;
            d.x = 2*(d.x-round(d.x));
            float weight = (1-smoothstep(0.02f,0.24f,length(d))) * (body == 7 ? 0.12f : 0.34f);
            float a = (i%2 == 0 ? t : -t) * (body == 7 ? 0.13f : 0.22f);
            float2 swirl = float2(-d.y,d.x)*sin(a) + d*(cos(a)-1);
            terrain += float2(0.5f,1) * weight * swirl;
        }
    }
    float3 color = sphereSample(p.textures().custom(),terrain).rgb;
    // Preserve Mercury's mineral colors. Borrow fine contrast from a grayscale
    // mosaic, suppressing its broad lighting gradients before combining the maps.
    float reliefHeight = dot(color,float3(0.213,0.715,0.072));
    if (body == 1) {
        float detail = sphereSample(p.textures().base_color(),uv).r;
        float average = float(p.textures().base_color().sample(globeSampler,uv,level(3.f)).r);
        float contrast = clamp((detail-average)/(average+0.08f),-0.55f,0.65f);
        color *= 1.f + contrast*0.78f;
        reliefHeight = detail;
    }
    if (body == 8) {
        // Keep the original blue storm belt. The secondary texture contributes
        // only local density variations, never its global weather pattern.
        float theta = terrain.x*2*M_PI_F;
        float phi = (terrain.y-0.5f)*M_PI_F;
        float3 flow = float3(cos(theta)*cos(phi),sin(phi),sin(theta)*cos(phi));
        float bend = turbulence(flow*18.f + t*0.055f);
        float curl = turbulence(flow*47.f + 2.8f*bend);
        float2 stream = terrain + float2(0.012f*bend,0.008f*curl + 0.012f*bend)*belt;
        // Break up compression blocks along the flow before adding sharp clouds.
        float2 baseUV = mix(terrain,stream,0.22f);
        float3 soft = float3(p.textures().custom().sample(globeSampler,baseUV,level(0.85f)).rgb);
        color = mix(sphereSample(p.textures().custom(),baseUV).rgb,soft,0.55f);
        float2 deckUV = float2(stream.x+0.001f*t,0.5f+(stream.y-0.5f)*2.6f);
        // Mirror adjacent strips so the jets stay continuous at high latitude.
        deckUV.y = 1.f-abs(fract(deckUV.y*0.5f)*2.f-1.f);
        float ice = sqrt(saturate(sphereSample(p.textures().base_color(),deckUV).r));
        float mean = sqrt(saturate(float(p.textures().base_color().sample(globeSampler,deckUV,level(4.f)).r)));
        float2 fineUV = float2(2*stream.x-0.0015f*t,1.f-deckUV.y);
        float fine = sqrt(saturate(sphereSample(p.textures().base_color(),fineUV).r));
        float local = sqrt(saturate(float(p.textures().base_color().sample(globeSampler,fineUV,level(3.f)).r)));
        float detail = ((ice-mean) + 0.62f*(fine-local))*belt;
        float3 broad = float3(p.textures().custom().sample(globeSampler,baseUV,level(2.6f)).rgb);
        float3 ridge = color-broad;
        float crest = smoothstep(-0.02f,0.105f,ridge.g);
        // Limit contrast at grazing angles and when the disk is small.
        float resolved = 1-smoothstep(0.007f,0.024f,length(fwidth(n)));
        float strength = resolved*(0.78f+0.8f*crest);
        color = max(color*0.52f,color + 0.5f*ridge*resolved);
        color *= 1 + strength*clamp(detail*1.65f,-0.38f,0.7f);
        color += float3(0.13,0.19,0.23)*strength*smoothstep(0.06f,0.43f,detail);
    }
    // Zonal flow stretches eddies east to west. Latitude remains continuous at
    // the seam and the highest spatial frequencies fade at small screen sizes.
    if (body >= 5 && body <= 8) {
        float wind = t*(body == 8 ? 0.075f : 0.027f) + 0.27f*sin(lat*18);
        float3 field = float3(cos(lon+wind)*cos(lat),sin(lat),sin(lon+wind)*cos(lat));
        field *= float3(16,123,16);
        float eddy = turbulence(field*0.25f);
        float fine = turbulence(field + 2.4f*eddy);
        float filtered = 1-smoothstep(0.35f,1.3f,length(fwidth(field)));
        float strength = body == 5 ? 0.19f : (body == 8 ? 0.16f : 0.085f);
        color *= 1 + strength*(eddy + fine*filtered);
    }
    // Sample a second cloud deck at a different speed without stretching the storms.
    if (body == 5 || body == 8) {
        float jet = sin(lat*23 + 0.6f*sin(3*lon + t*0.25f));
        float2 high = uv + float2(t*(body == 8 ? 0.019f : 0.005f), 0);
        high.x += 0.009f*belt*jet;
        high.y += 0.002f*belt*sin(5*lon + 27*lat + t*0.4f);
        float3 deck = sphereSample(p.textures().custom(),high).rgb;
        if (body == 8) {
            // Keep the original blue palette, adding only fine moving highlights.
            float cloud = smoothstep(0.12f,0.48f,deck.r);
            color += float3(0.09,0.13,0.16)*cloud*belt;
            color *= 1 + 0.035f*jet*belt;
        } else {
            color *= 1 + 0.24f*(deck.g - 0.38f)*belt;
            color = max(float3(0), (color-0.28f)*1.12f+0.28f);
        }
    }
    if (body == 6) color = mix(color,float3(dot(color,float3(0.213,0.715,0.072))),0.32f);
    if (body == 2 || body == 4 || body == 6) {
        // A separate texture moves over the solid surface or deeper cloud deck.
        float2 clouds = uv;
        if (body == 2) {
            clouds.x += t/140 + 0.012f*belt*sin(7*lat + 0.12f*t);
            clouds.y += 0.003f*belt*sin(3*lon - 0.09f*t + 9*abs(lat));
        } else if (body == 4) {
            clouds.x += -t/95 + 0.003f*belt*sin(0.7f*t + 8*lat);
            clouds.y += 0.0015f*belt*sin(0.45f*t + 4*lat);
        } else {
            clouds.x -= t/290;
        }
        // Saturn's bundled map includes its cloud bands. Sample it again with
        // a slower longitudinal drift, without requiring another texture.
        float4 cloud = body == 6 ? float4(p.textures().custom().sample(globeSampler, clouds))
                                : float4(p.textures().base_color().sample(globeSampler, clouds));
        if (body == 2) {
            // Project the upper deck toward the Sun, preserving the original wind field.
            float3 direction = normalize((float4(sunlightFor(body),0)*p.uniforms().model_to_world()).xyz);
            float2 shift = globeUV(normalize(n + 0.016f*direction)) - uv;
            shift.x -= round(shift.x);
            float shadow = sphereSample(p.textures().base_color(),clouds+shift).a;
            float relief = clamp(cloud.a-shadow,-0.5f,0.5f);
            color *= 1 - 0.32f*shadow;
            float3 haze = cloud.rgb * float3(1,0.84,0.62) * (1 + relief*0.52f);
            color = mix(color, haze, 0.68f*cloud.a);
        } else if (body == 4) {
            // The PNG already encodes coverage in alpha. Preserve thin, translucent plumes.
            float2 upper = uv + float2(-t/64 + 0.015f*sin(9*lat+t*0.3f), 0.018f*sin(3*lon+t*0.19f));
            float veil = sphereSample(p.textures().base_color(),upper).a;
            float dust = saturate(0.63f*cloud.a + 0.31f*veil)*smoothstep(0.01f,0.35f,belt);
            color = mix(color, float3(0.81,0.43,0.21), dust);
        } else {
            color = mix(color, cloud.rgb, cloud.a*0.17f);
        }
    }
    float3 sun = sunlightFor(body);
    float light = dot(normalize(p.geometry().world_position()),sun);
    float3 localSun = (float4(sun,0)*p.uniforms().model_to_world()).xyz;
    // Texture luminance approximates relief. Screen derivatives keep the shading
    // aligned with the rotating globe and avoid a discontinuity at the meridian.
    if (body == 1 || body == 4 || body == 9) {
        float height = reliefHeight;
        float3 dx = dfdx(n), dy = dfdy(n);
        float3 r1 = cross(dy,n), r2 = cross(n,dx);
        float det = dot(dx,r1);
        float3 slope = (dfdx(height)*r1 + dfdy(height)*r2)*sign(det)/max(abs(det),1e-10f);
        float3 normal = normalize(n - slope*min(0.008f,0.38f/max(length(slope),0.001f)));
        light += dot(normal-n,normalize(localSun))*smoothstep(-0.09f,0.18f,light);
    }
    float mu = saturate(dot(n,normalize(eyeInModel(p.uniforms().model_to_view())-n)));
    float fill = (body == 1 || body == 9) ? 0.014f : (body == 2 ? 0.085f : 0.038f);
    float visibility = 1;
    if (body >= 5 && body <= 8 && abs(localSun.y) > 0.001f) {
        // Trace the path toward the Sun through the tilted equatorial plane.
        float distance = -n.y/localSun.y;
        float radius = length(n.xz + distance*localSun.xz);
        if (distance > 0) visibility -= 0.73f*ringDensity(radius,control.xyz,body,0.028f);
    }
    // Airless terrain has a sharper terminator than cloud-covered planets.
    float diffuse = max(0.f,light);
    if (body == 1 || body == 4 || body == 9) {
        diffuse = mix(diffuse,diffuse/max(0.1f,mu+diffuse)*1.55f,0.32f);
    } else {
        diffuse = pow(max(0.f,0.055f+light),0.88f)*(0.74f+0.26f*mu);
    }
    color *= fill + 1.13f*diffuse*visibility;
    if (body != 1 && body != 9) {
        // Forward scattering brightens only the illuminated edge of the disk.
        float scatter = body == 2 ? 0.36f : (body == 4 ? 0.19f : 0.14f);
        float air = scatter*pow(1-mu,3.4f)*smoothstep(-0.12f,0.44f,light)*visibility;
        color = mix(color,hazeTint(body),air);
    }
    p.surface().set_emissive_color(half3(exposeDisk(color)));
}

// The projected distance from the sight ray to the center gives a stable limb
// even at close zoom. The disk occludes the far side of the halo.
[[visible]] void orbitalHalo(realitykit::surface_parameters p) {
    float4 control = p.uniforms().custom_parameter();
    float3 pos = p.geometry().model_position();
    float3 eye = eyeInModel(p.uniforms().model_to_view());
    float3 ray = normalize(pos - eye);
    float radius = length(cross(eye, ray));
    float fade = smoothstep(0.992f, 1.005f, radius);
    float height = max(0.f, radius - 1);
    float3 color;
    float opacity;
    if (length(pos) > 1.1f) {
        float t = p.uniforms().time() * control.w * 0.16f;
        float3 axis = normalize(eye);
        float3 right = normalize(cross(abs(axis.y) < 0.98f ? float3(0,1,0) : float3(1,0,0),axis));
        float angle = atan2(dot(pos,cross(axis,right)),dot(pos,right));
        float rays = sin(19*angle + 2*sin(7*angle+t) + 5*height-t);
        float threads = sin(91*angle + 3*rays-t);
        opacity = fade * exp(-6*height) * (0.35f + 0.065f*rays + 0.025f*threads)
            * (1-smoothstep(0.42f,0.59f,height));
        color = float3(1,0.22,0.024);
    } else {
        int body = int(abs(control.w));
        // Evaluate illumination at the tangent point, not at the front of the shell.
        float3 tangent = normalize(eye-dot(eye,ray)*ray);
        float3 world = normalize((p.uniforms().model_to_world()*float4(tangent,0)).xyz);
        float light = dot(world,sunlightFor(body));
        float thickness = body == 3 ? 0.0044f : (body == 2 ? 0.0058f : 0.0028f);
        float density = exp(-height/thickness)*(1-smoothstep(0.013f,0.018f,height));
        opacity = fade*density*smoothstep(-0.14f,0.42f,light)*(body == 3 ? 0.96f : 0.72f);
        color = hazeTint(body);
    }
    p.surface().set_emissive_color(half3(exposeDisk(color)));
    p.surface().set_opacity(half(opacity));
}

// Sparse fixed points on the sky sphere avoid per-frame random flicker.
[[visible]] void orbitalStars(realitykit::surface_parameters p) {
    float3 grid = normalize(p.geometry().model_position()) * 125.f;
    float3 cell = floor(grid);
    float seed = fract(sin(dot(cell,float3(12.9898,78.233,43.789))) * 43758.5453f);
    float distance = length(fract(grid) - 0.5f);
    float brightness = 0.38f*smoothstep(0.91f,1.f,seed) * (1-smoothstep(0.035f,0.14f,distance));
    p.surface().set_emissive_color(half3(0.83h,0.9h,1.h) * half(brightness));
}

// A translucent shell around the Sun fades with projected distance from its disk.
[[visible]] void overviewCorona(realitykit::surface_parameters p) {
    float3 pos = p.geometry().model_position();
    float4x4 view = p.uniforms().model_to_view();
    float3 ray = normalize((view*float4(pos,1)).xyz);
    float3 radial = (view*float4(pos,0)).xyz;
    float radius = length(cross(ray,radial))/length(view[0].xyz);
    float h = max(0.f,radius-1.f);
    float glow = (0.54f*exp(-9.f*h)+0.15f*exp(-3.f*h))*(1-smoothstep(0.65f,0.98f,h));
    p.surface().set_emissive_color(half3(1.h,0.39h,0.08h));
    p.surface().set_opacity(half(glow*smoothstep(0.97f,1.02f,radius)));
}

// The overview uses lower-resolution maps. Light comes from the origin,
// independently of how the user rotates the whole system.
[[visible]] void overviewBody(realitykit::surface_parameters p) {
    float3 n = normalize(p.geometry().model_position());
    int body = int(p.uniforms().custom_parameter().x);
    float3 color = body == 3 ? earthSample(p.textures().custom(),globeUV(n)).rgb
                             : sphereSample(p.textures().custom(),globeUV(n)).rgb;
    float3 world = p.geometry().world_position();
    float3 center = p.uniforms().model_to_world()[3].xyz;
    float4x4 view = p.uniforms().model_to_view();
    float3 normal = normalize((view*float4(n,0)).xyz);
    float3 sight = -normalize((view*float4(n,1)).xyz);
    float mu = saturate(dot(normal,sight));
    if (body == 0) {
        color = plasmaSurface(n,p.uniforms().time()*p.uniforms().custom_parameter().y,color);
        color *= 0.62f + 0.58f*mu;
    } else {
        // The Sun stays at the world origin even as the user turns the model.
        float light = dot(normalize(world-center),normalize(-world));
        bool airless = body == 1 || body == 9;
        float diffuse = airless ? saturate(light) : pow(saturate(light+0.045f),0.84f);
        color *= (body == 3 ? 0.24f : 0.105f) + 1.16f*diffuse;
        if (!airless) {
            float rim = pow(1-mu,3.8f)*smoothstep(-0.15f,0.38f,light);
            color += hazeTint(body)*rim*(body == 3 ? 0.52f : 0.19f);
        }
    }
    p.surface().set_emissive_color(half3(exposeDisk(color)));
}
