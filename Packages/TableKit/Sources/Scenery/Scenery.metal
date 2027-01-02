#include <metal_stdlib>
using namespace metal;

// "Who's where" as a model (docs/who-is-where-design.md §7): one sun with one shadow map, the place's lamps, the shade under things,
// and mist worked out from height and distance. Xcode never compiles this file: Stas's Mac has no Metal Toolchain. CI does, with
// ci/build-shaders.sh, and the libraries it makes lie in Resources/. Change this file and CI asks for them anew.

struct Vertex { packed_float3 at; packed_float3 facing; packed_float2 over; packed_float2 flags; };

// The same order and sizes as `Scene` in Painter.swift.
struct Scene {
    float4x4 eye, sun;
    float4 from;      // where the eye is; how far things have risen
    float4 sunward;   // where the sun stands; the time, for the wind
    float4 sunlight;  // its light; the picture's gain
    float4 sky;       // light from above; how hard the wind blows
    float4 ground;    // light from below; how strongly the lamps burn
    float4 mist;      // its colour; how thick it is inside the place
    float4 place;     // the middle of the place, east and south, and half its width and depth
    float4 land;      // how thick the mist is past the edge; how many lamps; -; -
    float4 lamps[4];  // where each burns, and how far it reaches
};
struct Seen { float4 position [[position]]; float3 world; float3 facing; float2 over; float shade [[flat]]; float loose [[flat]]; };

static float chance(float2 p) { return fract(sin(dot(p, float2(41.3, 289.1))) * 43758.5); }
static float cloud(float2 p) {
    float2 i = floor(p), f = fract(p);
    f = f * f * (3 - 2 * f);
    return mix(mix(chance(i), chance(i + float2(1, 0)), f.x), mix(chance(i + float2(0, 1)), chance(i + float2(1, 1)), f.x), f.y);
}

// Flags: the shade's kind, and 4 more for a loose picture; 1 for what rises with the eye, and how far its top sways.
static float3 stand(Vertex v, constant Scene& s) {
    float3 p = v.at;
    float sway = fract(v.flags.y);
    if (sway > 0) {
        float a = p.x * 0.31 + p.z * 0.23;
        p.x += (sin(s.sunward.w * 1.9 + a) + 0.5 * sin(s.sunward.w * 3.7 + a * 2.3)) * s.sky.w * sway * smoothstep(0.0, 4.0, p.y);
    }
    if (v.flags.y >= 1) p.y *= max(0.012, s.from.w);
    return p;
}
static float3 stored(float3 c) { c = saturate(c); return select(1.055 * pow(c, 1 / 2.4) - 0.055, c * 12.92, c <= 0.0031308); }

vertex Seen sceneryVertex(uint i [[vertex_id]], const device Vertex* v [[buffer(0)]], constant Scene& s [[buffer(1)]]) {
    Seen o;
    o.world = stand(v[i], s);
    o.position = s.eye * float4(o.world, 1);
    o.facing = v[i].facing;
    o.over = float2(v[i].over.x, 1 - v[i].over.y);
    o.loose = v[i].flags.x >= 4 ? 1 : 0;
    o.shade = v[i].flags.x - 4 * o.loose;
    return o;
}

struct Cast { float4 position [[position]]; float2 over; };
vertex Cast castVertex(uint i [[vertex_id]], const device Vertex* v [[buffer(0)]], constant Scene& s [[buffer(1)]]) {
    return { s.sun * float4(stand(v[i], s), 1), float2(v[i].over.x, 1 - v[i].over.y) };
}
fragment void castFragment(Cast in [[stage_in]], texture2d<half> picture [[texture(0)]], sampler smp [[sampler(0)]]) {
    if (picture.sample(smp, in.over).a < 0.5h) discard_fragment();
}

static float lit(depth2d<float> map, float4x4 m, float3 world) {
    constexpr sampler s(filter::linear, address::clamp_to_edge, compare_func::less_equal);
    float4 p = m * float4(world, 1);
    float2 uv = float2(p.x * 0.5 + 0.5, 0.5 - p.y * 0.5);
    if (any(uv < 0) || any(uv > 1) || p.z > 1) return 1;
    float sum = 0, step = 1.0 / map.get_width();
    for (int y = -1; y < 2; y++) for (int x = -1; x < 2; x++) sum += map.sample_compare(s, uv + float2(x, y) * step, p.z - 0.0012);
    return sum / 9;
}

constant float cutAt [[function_constant(0)]];
constant bool sharp [[function_constant(1)]];

fragment float4 sceneryFragment(Seen in [[stage_in]], bool front [[front_facing]], constant Scene& s [[buffer(1)]], constant float& stays [[buffer(2)]],
    texture2d<float> picture [[texture(0)]], texture2d<float> shade [[texture(1)]], depth2d<float> sunMap [[texture(2)]], sampler smp [[sampler(0)]]) {
    constexpr sampler edge(filter::linear, address::clamp_to_edge);
    float4 t;
    if (in.loose > 0) {
        float2 uv = float2(in.over.x, 1 - in.over.y), lx = dfdx(uv), ly = dfdy(uv);
        float l = cloud(uv * 1.9) * 9, li = floor(l);
        t = mix(picture.sample(smp, uv + sin(float2(3, 7) * li) * 3, gradient2d(lx, ly)),
                picture.sample(smp, uv + sin(float2(3, 7) * (li + 1)) * 3, gradient2d(lx, ly)), smoothstep(0.2, 0.8, fract(l)));
    } else t = picture.sample(smp, in.over);
    if (cutAt > 0) {
        if (sharp) { float w = max(fwidth(t.a), 1e-4); t.a = smoothstep(cutAt, cutAt + w, t.a); if (t.a == 0) discard_fragment(); }
        else if (t.a < cutAt) discard_fragment();
    }
    float3 n = normalize(in.facing) * (front ? 1 : -1), light = mix(s.ground.rgb, s.sky.rgb, n.y * 0.5 + 0.5);
    light += s.sunlight.rgb * saturate(dot(n, s.sunward.xyz)) * lit(sunMap, s.sun, in.world);
    float3 glow = 0;
    for (int i = 0; i < int(s.land.y); i++) {
        float3 to = s.lamps[i].xyz - in.world;
        float d = max(length(to), 0.5), reach = s.lamps[i].w, q = saturate(1 - pow(d / (reach * 1.6), 4));
        // A flame lights all round it; what lies flat under it is lit a little from the side too.
        light += float3(1, 0.445, 0.112) * 26 * s.ground.w * pow(d, -1.1) * q * q * (0.25 + 0.75 * saturate(dot(n, to / d)));
        glow += float3(1, 0.337, 0.06) * 0.6 * s.ground.w * (1 - smoothstep(2.0, reach, d));
    }
    float risen = s.from.w, ao = 1;
    if (in.shade > 1.5) ao = mix(1.0, mix(0.62, 1.0, smoothstep(0.0, 3.2, in.world.y)), risen);
    else if (in.shade > 0.5) {
        float2 over = (in.world.xz - s.place.xy) / (2 * s.place.zw) + 0.5;
        ao = mix(1.0, 0.3 + 0.7 * shade.sample(edge, over).r, risen);
        // The place melts into the land around it over its last four feet (`Land.melts`); a room has no land.
        float2 within = s.place.zw - abs(in.world.xz - s.place.xy);
        if (s.land.x > 0) t.a *= smoothstep(0.0, 4.0, min(within.x, within.y));
    }
    float3 c = t.rgb * light / M_PI_F * ao;

    // Mist: a low thin layer in the place, a high one past its edge. Each is one sum along the ray.
    float3 ray = normalize(in.world - s.from.xyz);
    float down = max(-ray.y, 0.25), y = max(in.world.y, 0.0), time = s.sunward.w;
    float2 p = in.world.xz * float2(0.055, 0.09) + float2(time * 0.10, time * 0.035);
    float fog = s.mist.w * smoothstep(0.30, 0.72, cloud(p) * 0.6 + cloud(p * 2.3 + 7) * 0.28 + cloud(p * 5.1 - 3) * 0.12) * 2 * exp(-y) / down;
    // A pit, a peat cut or an open door stays dark under the low mist, which over black would read as water.
    fog *= mix(0.25, 1.0, smoothstep(0.02, 0.11, dot(t.rgb, float3(0.2126, 0.7152, 0.0722))));
    float2 q = in.world.xz * float2(0.021, 0.05) + float2(time * 0.05, 0);
    float bank = 0.55 + 0.9 * (cloud(q) * 0.7 + cloud(q * 2.7 + 5) * 0.3);
    float past = length(max(abs(in.world.xz - s.place.xy) - s.place.zw, 0.0));
    fog += s.land.x * smoothstep(-1.0, 44.0, past) * mix(0.4, 1.0, smoothstep(-20.0, 30.0, s.place.y - in.world.z)) * bank * 9 * exp(-y / 9) / down;
    c = mix(c, s.mist.rgb * (0.84 + 0.2 * bank) + glow, (1 - exp(-fog)) * risen);
    return float4(stored(c * s.sunlight.w), t.a * stays);
}

fragment float4 mistFragment(Seen in [[stage_in]], constant Scene& s [[buffer(1)]]) {
    float v = 1 - in.over.y;
    float2 p = float2(in.world.x * 0.034 + in.world.z * 0.7 + s.sunward.w * 0.09, v * 1.7 + in.world.z);
    float n = cloud(p) * 0.55 + cloud(p * float2(2.1, 1.6) + 3) * 0.3 + cloud(p * float2(4.7, 2.4)) * 0.15;
    float a = smoothstep(0.0, 0.5, v) * (1 - smoothstep(0.1 + 0.5 * n, 0.55 + 0.45 * n, v)) * 0.7;
    return float4(stored(s.mist.rgb * s.sunlight.w * mix(0.95, 1.08, n)), a * clamp(s.land.x * 9, 0.0, 0.95) * s.from.w);
}
