// The edge glow in six styles. The renderer and its uniforms come from AppleIntelligenceGlowEffect's MusicGlow
// (github.com/jacobamobin/AppleIntelligenceGlowEffect, MIT, Jacob Mobin; licenses/).
#include <metal_stdlib>
using namespace metal;

struct GlowVertex { float4 position [[position]]; float2 uv; };
// 56 float4s, shared with MusicGlowRenderer.
struct GlowUniforms {
    float4 info;       // elapsed, opacity, logical width, logical height
    float4 response;   // loudness, kick, how much it flows (0...1), style (GlowStyle)
    float4 meters;     // bass, mids, treble, RMS
    float4 colors[4];
    float4 spectrum[16];
    float4 peaks[16];
    float4 trail[16];  // the last seconds of `beat`, newest first
    float4 pointer;    // how much (0...1), how far in (0...1), beat (0...1, a spike goes to 1.5), music reaction (0...1)
};

vertex GlowVertex musicGlowVertex(uint id [[vertex_id]]) {
    float2 p = float2((id << 1) & 2, id & 2);
    return {float4(p * 2.0 - 1.0, 0, 1), p};
}

static float3 gradient(int3 c) {
    uint3 v = uint3(c) * uint3(1597334673u, 3812015801u, 2798796415u);
    uint h = (v.x ^ v.y ^ v.z) * 1597334673u;
    uint3 n = h * uint3(1597334673u, 3812015801u, 2798796415u);
    return normalize(float3(n >> 8) / 8388608.0 - 1.0 + 0.0001);
}

// Gradient noise, about -1...1. Space and time are turned against the grid first: otherwise every swell
// slows to a stop at the same moment each time the clock crosses a grid step, which looked like a loop.
static float flow(float2 p, float t) {
    float3 x = float3x3(float3(0.00, 0.80, 0.60), float3(-0.80, 0.36, -0.48), float3(-0.60, -0.48, 0.64)) * float3(p, t);
    float3 cell = floor(x), f = x - cell;
    int3 i = int3(cell);
    float3 w = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    float v[8];
    for (int k = 0; k < 8; ++k) {
        int3 o = int3(k & 1, (k >> 1) & 1, k >> 2);
        v[k] = dot(gradient(i + o), f - float3(o));
    }
    return 1.6 * mix(mix(mix(v[0], v[1], w.x), mix(v[2], v[3], w.x), w.y),
                     mix(mix(v[4], v[5], w.x), mix(v[6], v[7], w.x), w.y), w.z);
}

// 0...1, for the styles that need patches rather than swells.
static float patch01(float2 p, float t) { return saturate(0.5 + 0.62 * flow(p, t)); }
static float cloud(float2 p, float t) {
    return patch01(p, t) * 0.55 + patch01(p * 2.1 + 7.0, t * 2.1) * 0.28 + patch01(p * 4.3 + 3.0, t * 4.3) * 0.17;
}

// Flow: a swell starts at the middle of the bottom and runs up both sides to the top.
static float flowing(float2 p, float2 z, constant GlowUniforms &u) {
    float wide = z.x * 0.5, across = min(length(float2(p.x - wide, 0.07)) - 0.03, wide);
    float3 along = float3(across, wide + p.y, wide + z.y + wide - across) / (2.0 * wide + z.y) * 62.0;
    float3 near = exp(-float3(p.y, min(p.x, z.x - p.x), z.y - p.y) / 0.05);
    float sum = 0;
    for (int i = 0; i < 3; ++i) {
        int k = int(clamp(along[i], 0.0, 62.0));
        sum += near[i] * mix(u.trail[k / 4][k % 4], u.trail[(k + 1) / 4][(k + 1) % 4], saturate(along[i] - float(k)));
    }
    return sum / max(near.x + near.y + near.z, 1e-6);
}

fragment float4 musicGlowFragment(GlowVertex in [[stage_in]], constant GlowUniforms &u [[buffer(0)]]) {
    float2 size = max(u.info.zw, float2(1));
    float2 z = size / size.y, p = in.uv * z;   // in window heights
    float t = u.info.x, amount = u.pointer.x, reach = max(u.pointer.y, 0.05);
    float beat = u.pointer.z, react = u.pointer.w;
    if (u.response.z > 0.001) { beat = mix(beat, flowing(p, z, u), u.response.z); }

    // Distance to the nearest side. The two sides melt together only within the glow's own thickness, so the
    // corner is neither brighter nor a visible round frame.
    float2 inset = min(p, z - p);
    float blend = 0.05 * reach;
    float h = saturate(0.5 + 0.5 * (inset.y - inset.x) / blend);
    float d = max(mix(inset.y, inset.x, h) - blend * h * (1.0 - h), 0.0) / reach;

    int style = int(u.response.w);
    float push = beat * (0.4 + 1.2 * react);
    float alpha = 0;
    float3 lights = 0;   // style 5 brings its own colors
    if (style == 1) {          // Liquid: three wave sheets with bright crests
        for (int i = 0; i < 3; ++i) {
            float f = float(i);
            float crest = 0.025 + (0.05 + 0.09 * push) * pow(patch01(p * (3.2 + f) + float2(t * 0.20, -t * 0.15) * (f + 1.0), t * 0.28 + f * 9.0), 1.6) * 2.0;
            alpha += 0.30 * (1.0 - smoothstep(crest * 0.55, crest, d)) + 0.35 * exp(-pow((d - crest * 0.72) / (0.008 + 0.004 * f), 2.0));
        }
    } else if (style == 2) {   // Swells: a few big slow ones
        float big = smoothstep(0.3, 0.75, patch01(p * 2.6 + 4.0, t * 0.25)), small = smoothstep(0.45, 0.85, patch01(p * 4.4 + 20.0, t * 0.38));
        float depth = 0.02 + (0.12 + 0.09 * push) * big + 0.05 * small;
        alpha = (0.30 + 0.60 * max(big, small)) * exp(-pow(d / depth, 1.6)) + 0.35 * big * exp(-pow((d - depth * 0.8) / 0.022, 2.0));
    } else if (style == 3) {   // Ribbon: three thin bright strands
        for (int i = 0; i < 3; ++i) {
            float f = float(i);
            float y = 0.022 + 0.05 * patch01(p * (2.6 + f * 0.7), t * 0.32 + f * 5.0) * (1.0 + 1.3 * push);
            float width = 0.0035 + 0.005 * patch01(p * 3.0, t * 0.6 + f);
            alpha += 0.65 * exp(-pow((d - y) / width, 2.0)) + 0.18 * exp(-abs(d - y) / 0.028);
        }
    } else if (style == 4) {   // Smoke: curling haze
        float2 q = p * 3.5;
        float curl = cloud(q + 2.2 * float2(cloud(q, t * 0.34), cloud(q + 5.0, t * 0.2)), t * 0.2);
        alpha = 1.15 * smoothstep(0.25, 0.85, curl + 0.42 - d / (0.15 + 0.13 * push)) * exp(-d * 5.0);
    } else if (style == 5) {   // Lights: soft spots that travel around the border
        float2 middle = z * 0.5;
        float total = 0, tints = 0;
        for (int i = 0; i < 9; ++i) {
            float f = float(i);
            float around = f * 0.698 + t * 0.12 * (i % 2 == 0 ? 1.0 : -1.0) + 0.05 * sin(t * 0.4 + f * 2.3);
            float2 way = float2(cos(around), sin(around));
            float2 spot = middle + way * min(middle.x / max(abs(way.x), 0.001), middle.y / max(abs(way.y), 0.001));
            float push = mix(u.pointer.z, flowing(spot, z, u), u.response.z) * (0.4 + 1.2 * react);
            float radius = (0.13 + 0.09 * sin(t * 0.6 + f * 1.9)) * (1.0 + 0.55 * push) * (0.25 + 0.75 * reach);
            float glow = exp(-pow(distance(p, spot) / radius, 2.0));
            float tint = pow(glow, 0.25);   // colors mix over a wider area than the light, or they meet in a hard line
            total += glow;
            tints += tint;
            lights += u.colors[i % 4].rgb * tint;
        }
        lights /= max(tints, 0.001);
        alpha = 0.95 * (1.0 - exp(-1.5 * total));
    } else if (style == 6) {   // Ambient: the halo under the picked style. It slowly swells and thins and never hears the music. Sides add up instead of meeting, so the corners have no crease
        float drift = flow(p * 1.1 + 9.0, t * 0.16);
        float2 fall = exp(-pow(inset / ((0.05 + 0.40 * reach) * (1.0 + 0.6 * drift)), 1.3));
        alpha = (0.85 + 0.35 * drift) * (1.0 - (1.0 - fall.x) * (1.0 - fall.y));
    } else {                   // Wave: soft swells along the border
        // Swells drift along the border in two directions at unrelated speeds, so no moment repeats.
        float2 bend = 0.10 * float2(flow(p * 1.7 + 3.0, t * 0.11), flow(p * 1.7 + 17.0, t * 0.13));
        float wide = flow((p + bend) * 2.3 + t * float2(0.132, -0.096), t * 0.226);
        float fine = flow((p - bend) * 4.7 + t * float2(-0.181, 0.141) + 31.0, t * 0.306);
        float swell = smoothstep(-0.55, 0.75, wide + 0.45 * fine);
        float height = 0.02 + (0.085 + 0.09 * beat) * swell + 0.03 * (0.5 + 0.5 * fine);
        // Peaks and dips are pulled halfway to a middle depth: full height reads as spikes, none as a flat gradient.
        float keep = 0.55, middle = 0.078 + 0.045 * beat;
        height = (middle + (height - middle) * keep) * (1.0 + 1.1 * react * beat);
        swell = mix(0.5, swell, keep);
        alpha = (0.40 + 0.60 * swell) * exp(-pow(d / height, 1.7)) + 0.28 * swell * exp(-pow(d / (height * 1.8), 2.0));
    }
    // The whole border brightens together, so no spot sticks out. A hit may go past the picked brightness:
    // capped at it, the edge was already full between beats and had no room to jump.
    alpha = min(alpha, 0.92) * min(amount * (style == 6 ? 1.0 : mix(1.0, 0.45 + 1.9 * beat, react)), 1.0) * u.info.y;
    if (alpha < 0.002) return 0;

    // The four palette colors drift around the border.
    float2 direction = p - z * 0.5;
    float angle = atan2(direction.y, direction.x) - t * 0.25 + 1.2 * flow(p * 1.3 + 50.0, t * 0.09);
    float3 color = 0;
    float total = 0;
    for (int i = 0; i < 4; ++i) {
        float weight = pow(0.5 + 0.5 * cos(angle - float(i) * 1.571), 3.0) + 0.02;
        color += u.colors[i].rgb * weight;
        total += weight;
    }
    color = style == 5 ? lights : color / total;
    color /= max(0.30, max(color.r, max(color.g, color.b)));   // dark album colors still glow
    return float4(color * alpha, alpha);
}
