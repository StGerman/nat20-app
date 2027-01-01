#include <metal_stdlib>
using namespace metal;

// The yard's one shader, a port of the living page's: light by the hour, shade under walls, mist worked out from height and distance.
struct Vertex { packed_float3 p; packed_float3 n; packed_float2 uv; packed_float2 flags; };
struct Scene {
    float4x4 eye, sun, lamp;
    float4 at;        // the eye, side
    float4 sunDir;    // time
    float4 sunColor;  // gain
    float4 sky;       // gust
    float4 ground;    // lamp power
    float4 fog;       // haze in the yard
    float4 more;      // haze past it, the loose picture, width of the picture's smallest step, -
    float4 spotAt, spotDir;
};
struct Out { float4 position [[position]]; float3 w; float3 n; float2 uv; float ao [[flat]]; float loose [[flat]]; };

static float h2(float2 p) { return fract(sin(dot(p, float2(41.3, 289.1))) * 43758.5); }
static float vn(float2 p) {
    float2 i = floor(p), f = fract(p);
    f = f * f * (3 - 2 * f);
    return mix(mix(h2(i), h2(i + float2(1, 0)), f.x), mix(h2(i + float2(0, 1)), h2(i + float2(1, 1)), f.x), f.y);
}
static float3 stand(Vertex v, constant Scene& s) {
    float3 p = v.p;
    float kind = floor(v.flags.y), sway = fract(v.flags.y);
    if (sway > 0) {
        float a = p.x * 0.31 + p.z * 0.23;
        p.x += (sin(s.sunDir.w * 1.9 + a) + 0.5 * sin(s.sunDir.w * 3.7 + a * 2.3)) * s.sky.w * sway * smoothstep(0.0, 4.0, p.y);
    }
    if (kind > 0) p.y *= max(kind > 1.5 ? 0.001 : 0.012, s.at.w);
    return p;
}
static float3 encode(float3 c) { c = saturate(c); return select(1.055 * pow(c, 1 / 2.4) - 0.055, c * 12.92, c <= 0.0031308); }

vertex Out yardVertex(uint i [[vertex_id]], const device Vertex* v [[buffer(0)]], constant Scene& s [[buffer(1)]]) {
    Out o;
    o.w = stand(v[i], s);
    o.position = s.eye * float4(o.w, 1);
    o.n = v[i].n;
    o.uv = float2(v[i].uv.x, 1 - v[i].uv.y);
    float ao = v[i].flags.x;
    o.loose = ao >= 4 ? 1 : 0;
    o.ao = ao - 4 * o.loose;
    return o;
}

struct Cast { float4 position [[position]]; float2 uv; };
vertex Cast castVertex(uint i [[vertex_id]], const device Vertex* v [[buffer(0)]], constant Scene& s [[buffer(1)]], constant float4x4& m [[buffer(2)]]) {
    return { m * float4(stand(v[i], s), 1), float2(v[i].uv.x, 1 - v[i].uv.y) };
}
fragment void castFragment(Cast in [[stage_in]], texture2d<half> map [[texture(0)]], sampler smp [[sampler(0)]]) {
    if (map.sample(smp, in.uv).a < 0.5h) discard_fragment();
}

static float lit(depth2d<float> map, float4x4 m, float3 w, float bias) {
    constexpr sampler s(filter::linear, address::clamp_to_edge, compare_func::less_equal);
    float4 p = m * float4(w, 1);
    p.xyz /= p.w;
    float2 uv = float2(p.x * 0.5 + 0.5, 0.5 - p.y * 0.5);
    if (any(uv < 0) || any(uv > 1) || p.z > 1) return 1;
    float sum = 0, step = 1.0 / map.get_width();
    for (int y = -1; y < 2; y++) for (int x = -1; x < 2; x++) sum += map.sample_compare(s, uv + float2(x, y) * step, p.z - bias);
    return sum / 9;
}

struct Paint { float4 color [[color(0)]]; };
constant float cutAt [[function_constant(0)]];
constant bool sharp [[function_constant(1)]];

fragment Paint yardFragment(Out in [[stage_in]], bool front [[front_facing]], constant Scene& s [[buffer(1)]],
    texture2d<float> map [[texture(0)]], texture2d<float> shade [[texture(1)]], depth2d<float> sunMap [[texture(2)]], depth2d<float> lampMap [[texture(3)]],
    sampler smp [[sampler(0)]]) {
    constexpr sampler clampS(filter::linear, address::clamp_to_edge);
    float4 t;
    if (in.loose > 0) {
        float2 uv = float2(in.uv.x, 1 - in.uv.y), lx = dfdx(uv), ly = dfdy(uv);
        float l = vn(uv * 1.9) * 9, li = floor(l);
        t = mix(map.sample(smp, uv + sin(float2(3, 7) * li) * 3, gradient2d(lx, ly)), map.sample(smp, uv + sin(float2(3, 7) * (li + 1)) * 3, gradient2d(lx, ly)),
                smoothstep(0.2, 0.8, fract(l)));
    } else t = map.sample(smp, in.uv);
    if (cutAt > 0) {
        if (sharp) { float w = max(fwidth(t.a), 1e-4); t.a = smoothstep(cutAt, cutAt + w, t.a); if (t.a == 0) discard_fragment(); }
        else if (t.a < cutAt) discard_fragment();
    }
    float3 n = normalize(in.n) * (front ? 1 : -1), base = t.rgb, light = mix(s.ground.rgb, s.sky.rgb, n.y * 0.5 + 0.5);
    light += s.sunColor.rgb * saturate(dot(n, s.sunDir.xyz)) * lit(sunMap, s.sun, in.w, 0.0012);
    if (s.ground.w > 0) {
        float3 to = s.spotAt.xyz - in.w;
        float d = length(to), cone = smoothstep(cos(1.05), cos(0.315), dot(-to / d, s.spotDir.xyz)), q = saturate(1 - pow(d / 60, 4));
        if (cone > 0) light += float3(1, 0.445, 0.112) * 95 * s.ground.w * cone * pow(d, -1.1) * q * q * saturate(dot(n, to / d)) * lit(lampMap, s.lamp, in.w, 0.004);
    }
    float3 c = base * light / M_PI_F;
    float e = s.at.w, ao = 1;
    if (in.ao > 1.5) ao = mix(0.62, 1.0, smoothstep(0.0, 3.2, in.w.y));
    else if (in.ao > 0.5) ao = mix(1.0, 0.3 + 0.7 * shade.sample(clampS, float2((in.w.x + 55) / 107.5, 1 - (-in.w.z + 18) / 80.5)).r, e);
    c *= ao;

    float3 r = normalize(in.w - s.at.xyz);
    float dy = max(-r.y, 0.25), y = max(in.w.y, 0.0), time = s.sunDir.w, back = s.more.x;
    float2 p = in.w.xz * float2(0.055, 0.09) + float2(time * 0.10, time * 0.035);
    float k = s.fog.w * smoothstep(0.30, 0.72, vn(p) * 0.6 + vn(p * 2.3 + 7) * 0.28 + vn(p * 5.1 - 3) * 0.12) * 2;
    float dOut = length(max(abs(in.w.xz + float2(1.25, 22.25)) - float2(53.75, 40.25), 0.0));
    k *= 1 + 1.3 * smoothstep(-26.0, -44.0, in.w.x) * step(-60.0, in.w.x);
    float fog = k * exp(-y) / dy;
    float2 q = in.w.xz * float2(0.021, 0.05) + float2(time * 0.05, 0);
    float bank = 0.55 + 0.9 * (vn(q) * 0.7 + vn(q * 2.7 + 5) * 0.3), far = smoothstep(-1.0, 44.0, dOut) * mix(0.4, 1.0, smoothstep(0.0, 50.0, -in.w.z));
    fog += back * far * bank * 9 * exp(-y / 9) / dy;
    fog = 1 - exp(-fog);
    float3 glow = float3(1, 0.337, 0.06) * 1.1 * s.ground.w * 0.55 * (1 - smoothstep(2.0, 26.0, distance(in.w, float3(-2.4, 4, -45))));
    c = mix(c, s.fog.rgb * (0.84 + 0.2 * bank) + glow, fog * e);
    return { float4(encode(c * s.sunColor.w), t.a) };
}

fragment Paint mistFragment(Out in [[stage_in]], constant Scene& s [[buffer(1)]]) {
    float v = 1 - in.uv.y;
    float2 p = float2(in.w.x * 0.034 + in.w.z * 0.7 + s.sunDir.w * 0.09, v * 1.7 + in.w.z);
    float n = vn(p) * 0.55 + vn(p * float2(2.1, 1.6) + 3) * 0.3 + vn(p * float2(4.7, 2.4)) * 0.15;
    float a = smoothstep(0.0, 0.3, v) * (1 - smoothstep(0.15 + 0.75 * n, 0.45 + 0.75 * n, v));
    return { float4(encode(s.fog.rgb * s.sunColor.w * mix(0.95, 1.08, n)), a * clamp(s.more.x * 9, 0.0, 0.95) * s.at.w) };
}
fragment Paint glowFragment(Out in [[stage_in]], constant Scene& s [[buffer(1)]]) { return { float4(float3(1, 0.725, 0.392), 0.8 * s.ground.w * step(0.3, s.at.w)) }; }
