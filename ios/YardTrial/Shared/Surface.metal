#include <metal_stdlib>
#include <RealityKit/RealityKit.h>
using namespace metal;

// The same yard for RealityKit: Apple's light and shadow on a surface whose sky light, shade and mist we add ourselves.
// The hour lies in a small picture in the emissive slot: sky, ground, fog (haze in the yard), and haze past it with the lamp's power.
static float h3(float2 p) { return fract(sin(dot(p, float2(41.3, 289.1))) * 43758.5); }
static float vr(float2 p) {
    float2 i = floor(p), f = fract(p);
    f = f * f * (3 - 2 * f);
    return mix(mix(h3(i), h3(i + float2(1, 0)), f.x), mix(h3(i + float2(0, 1)), h3(i + float2(1, 1)), f.x), f.y);
}
constexpr sampler wrapS(filter::linear, mip_filter::linear, address::repeat, max_anisotropy(8));
constexpr sampler mirrorS(filter::linear, mip_filter::linear, address::mirrored_repeat, max_anisotropy(8));
constexpr sampler clampR(filter::linear, address::clamp_to_edge);

[[visible]] void yardStand(realitykit::geometry_parameters params) {
    float3 p = params.geometry().model_position(), o = 0;
    float2 flags = params.geometry().uv1();
    float4 c = params.uniforms().custom_parameter();   // time, gust, side, gain
    float kind = floor(flags.y), sway = fract(flags.y);
    if (sway > 0) {
        float a = p.x * 0.31 + p.z * 0.23;
        o.x = (sin(c.x * 1.9 + a) + 0.5 * sin(c.x * 3.7 + a * 2.3)) * c.y * sway * smoothstep(0.0, 4.0, p.y);
    }
    if (kind > 0) o.y = p.y * (max(kind > 1.5 ? 0.001 : 0.012, c.z) - 1);
    params.geometry().set_model_position_offset(o);
}

static void yardPaint(realitykit::surface_parameters params) {
    auto tex = params.textures();
    auto s = params.surface();
    float2 raw = params.geometry().uv0(), flags = params.geometry().uv1(), uv = float2(raw.x, 1 - raw.y);
    float4 c = params.uniforms().custom_parameter();
    float3 w = params.geometry().world_position();
    bool loose = flags.x > 3.5;
    float kind = loose ? flags.x - 4 : flags.x;
    half4 t;
    if (loose) {
        float2 lx = dfdx(raw), ly = dfdy(raw);
        float l = vr(raw * 1.9) * 9, li = floor(l);
        t = mix(tex.base_color().sample(mirrorS, raw + sin(float2(3, 7) * li) * 3, gradient2d(lx, ly)),
                tex.base_color().sample(mirrorS, raw + sin(float2(3, 7) * (li + 1)) * 3, gradient2d(lx, ly)), half(smoothstep(0.2, 0.8, fract(l))));
    } else t = tex.base_color().sample(wrapS, uv);
    float4 sky = float4(tex.emissive_color().read(uint2(0, 0))), ground = float4(tex.emissive_color().read(uint2(1, 0))), fogC = float4(tex.emissive_color().read(uint2(2, 0)));
    float2 more = float2(tex.emissive_color().read(uint2(3, 0)).rg);
    float back = more.r, lamp = more.g;

    float ao = 1;
    if (kind > 1.5) ao = mix(0.62, 1.0, smoothstep(0.0, 3.2, w.y));
    else if (kind > 0.5) ao = mix(1.0, 0.3 + 0.7 * float(tex.custom().sample(clampR, float2((w.x + 55) / 107.5, 1 - (-w.z + 18) / 80.5)).r), c.z);

    float3 r = -normalize(params.geometry().view_direction());
    float dy = max(-r.y, 0.25), y = max(w.y, 0.0);
    float2 p = w.xz * float2(0.055, 0.09) + float2(c.x * 0.10, c.x * 0.035);
    float k = fogC.w * smoothstep(0.30, 0.72, vr(p) * 0.6 + vr(p * 2.3 + 7) * 0.28 + vr(p * 5.1 - 3) * 0.12) * 2;
    float dOut = length(max(abs(w.xz + float2(1.25, 22.25)) - float2(53.75, 40.25), 0.0));
    k *= 1 + 1.3 * smoothstep(-26.0, -44.0, w.x) * step(-60.0, w.x);
    float2 q = w.xz * float2(0.021, 0.05) + float2(c.x * 0.05, 0);
    float bank = 0.55 + 0.9 * (vr(q) * 0.7 + vr(q * 2.7 + 5) * 0.3), away = smoothstep(-1.0, 44.0, dOut) * mix(0.4, 1.0, smoothstep(0.0, 50.0, -w.z));
    float fog = (1 - exp(-k * exp(-y) / dy - back * away * bank * 9 * exp(-y / 9) / dy)) * c.z;

    float3 n = normalize(params.geometry().normal()), base = float3(t.rgb), amb = mix(ground.rgb, sky.rgb, n.y * 0.5 + 0.5) / M_PI_F, glow = 0;
    if (lamp > 0) {
        // The lamp is ours and throws no shadow here.
        float3 at = float3(-2.4, 5.2, -45.8), to = at - w;
        float d = length(to), cone = smoothstep(cos(1.05), cos(0.315), dot(-to / d, normalize(float3(0.6, 0, -26) - at))), f = saturate(1 - pow(d / 60, 4));
        amb += float3(1, 0.445, 0.112) * 95 * lamp * cone * pow(d, -1.1) * f * f * saturate(dot(n, to / d)) / M_PI_F;
        glow = float3(1, 0.337, 0.06) * 1.1 * lamp * 0.55 * (1 - smoothstep(2.0, 26.0, distance(w, float3(-2.4, 4, -45))));
    }
    s.set_base_color(half3(base * ao * (1 - fog) * c.w));
    s.set_emissive_color(half3((base * amb * ao * (1 - fog) + (fogC.rgb * (0.84 + 0.2 * bank) + glow) * fog) * c.w));
    s.set_roughness(1);
    s.set_metallic(0);
    s.set_specular(0);
    s.set_ambient_occlusion(0);
    s.set_opacity(t.a);
}

[[visible]] void yardSurface(realitykit::surface_parameters params) { yardPaint(params); }
[[visible]] void cutSurface(realitykit::surface_parameters params) {
    float2 raw = params.geometry().uv0();
    if (params.textures().base_color().sample(wrapS, float2(raw.x, 1 - raw.y)).a < 0.5h) discard_fragment();
    yardPaint(params);
}

[[visible]] void mistSurface(realitykit::surface_parameters params) {
    float2 uv = params.geometry().uv0();
    float4 c = params.uniforms().custom_parameter();
    float3 w = params.geometry().world_position();
    float4 fogC = float4(params.textures().emissive_color().read(uint2(2, 0)));
    float back = params.textures().emissive_color().read(uint2(3, 0)).r;
    float2 p = float2(w.x * 0.034 + w.z * 0.7 + c.x * 0.09, uv.y * 1.7 + w.z);
    float n = vr(p) * 0.55 + vr(p * float2(2.1, 1.6) + 3) * 0.3 + vr(p * float2(4.7, 2.4)) * 0.15;
    float a = smoothstep(0.0, 0.3, uv.y) * (1 - smoothstep(0.15 + 0.75 * n, 0.45 + 0.75 * n, uv.y));
    params.surface().set_emissive_color(half3(fogC.rgb * c.w * mix(0.95, 1.08, n)));
    params.surface().set_opacity(half(a * clamp(back * 9, 0.0, 0.95) * c.z));
}
