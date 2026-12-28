// Liquid metal in a circle, for the dots of the name. Ported from Paper Shaders 0.0.84 (github.com/paper-design/shaders),
// Apache-2.0: licenses/PaperShaders.txt. Changed: Metal, the circle only, fixed settings, no color shift in red.
#include <metal_stdlib>
using namespace metal;

static float3 permute(float3 x) { return fmod(((x * 34.0) + 1.0) * x, 289.0); }
static float simplex(float2 v) {
    const float4 C = float4(0.211324865405187, 0.366025403784439, -0.577350269189626, 0.024390243902439);
    float2 i = floor(v + dot(v, C.yy)), x0 = v - i + dot(i, C.xx);
    float2 i1 = x0.x > x0.y ? float2(1, 0) : float2(0, 1);
    float4 x12 = x0.xyxy + C.xxzz;
    x12.xy -= i1;
    i = i - 289.0 * floor(i / 289.0);
    float3 p = permute(permute(i.y + float3(0, i1.y, 1)) + i.x + float3(0, i1.x, 1));
    float3 m = max(0.5 - float3(dot(x0, x0), dot(x12.xy, x12.xy), dot(x12.zw, x12.zw)), 0.0);
    m = m * m; m = m * m;
    float3 x = 2.0 * fract(p * C.www) - 1.0, h = abs(x) - 0.5, a0 = x - floor(x + 0.5);
    m *= 1.79284291400159 - 0.85373472095314 * (a0 * a0 + h * h);
    float3 g = float3(a0.x * x0.x + h.x * x0.y, a0.yz * x12.xz + h.yz * x12.yw);
    return 130.0 * dot(m, g);
}
static float between(float a, float b, float c, float d, float x) { return smoothstep(a, b, x) * (1.0 - smoothstep(c, d, x)); }

static float stripes(float c1, float c2, float at, float3 w, float blur, float bump) {
    float ch = mix(c2, c1, smoothstep(0.0, 2.0 * blur, at));
    float border = w.x;
    ch = mix(ch, c2, smoothstep(border, border + 2.0 * blur, at));
    border = w.x + 0.4 * (1.0 - bump) * w.y;
    ch = mix(ch, c1, smoothstep(border, border + 2.0 * blur, at));
    border = w.x + 0.5 * (1.0 - bump) * w.y;
    ch = mix(ch, c2, smoothstep(border, border + 2.0 * blur, at));
    border = w.x + w.y;
    ch = mix(ch, c1, smoothstep(border, border + 2.0 * blur, at));
    float fade = mix(c1, c2, smoothstep(0.0, 1.0, (at - w.x - w.y) / w.z));
    return mix(ch, fade, smoothstep(border, border + 0.5 * blur, at));
}

[[ stitchable ]] half4 liquidMetal(float2 position, half4 color, float4 box, float time) {
    const float cycle = 1.6, softness = 0.25, distortion = 0.12, contour = 0.6, shiftBlue = 0.04;
    float2 uv = (position - box.xy) / box.zw;
    float t = 0.3 * (time + 2.8), pixel = 1.0 / box.z;

    float angle = 70.0 * M_PI_F / 180.0, ca = cos(angle), sa = sin(angle);
    float2 q = uv - 0.5;
    q = float2(q.x * ca - q.y * sa, q.x * sa + q.y * ca) + 0.5;
    float rising = q.x - q.y, falling = q.x + q.y;

    float radius = length(uv - 0.5);
    float edge = 1.2 * pow(saturate(3.0 * 0.67 * radius), 18.0);
    float alpha = 1.0 - smoothstep(0.5 - 1.5 * pixel, 0.5, radius);

    float2 g = uv - 0.5;
    float dist = length(g + float2(0, 0.2 * rising));
    float turn = (0.25 - 0.2 * rising) * M_PI_F;
    float direction = cos(turn) * g.x - sin(turn) * g.y;
    float bump = (1.0 - pow(1.8 * dist, 1.2)) * pow(max(uv.y, 0.0), 0.3);

    float thin1 = 0.12 / cycle * (1.0 - 0.4 * bump), thin2 = 0.07 / cycle * (1.0 + 0.4 * bump);
    float3 w = float3(cycle * thin1, cycle * thin2, 1.0 - thin1 - thin2);

    float noise = simplex(uv - t);
    edge += (1.0 - edge) * distortion * noise;
    float rim = smoothstep(0.0, 1.0, edge), warp = smoothstep(0.5, 1.0, contour);
    direction += rising;
    direction -= 2.0 * noise * rising * rim * (1.0 - rim);
    direction *= mix(1.0, 1.0 - edge, warp);
    direction -= 1.7 * edge * warp;
    direction += 0.2 * pow(contour, 4.0) * (1.0 - rim);
    bump *= clamp(pow(max(uv.y, 0.0), 0.1), 0.3, 1.0);
    direction *= 0.1 + (1.1 - edge) * bump;
    direction *= 0.4 + 0.6 * (1.0 - smoothstep(0.5, 1.0, edge));
    direction += 0.18 * between(0.1, 0.2, 0.2, 0.4, uv.y) + 0.03 * between(0.1, 0.2, 0.2, 0.4, 1.0 - uv.y);
    direction *= (0.5 + 0.5 * uv.y * uv.y) * cycle;
    direction -= t;

    float blue = saturate(1.0 - bump) * 1.3 + between(0.0, 0.4, 0.1, 0.8, uv.y) * between(0.4, 0.6, 0.4, 0.8, bump) - 0.2 * edge;
    blue *= shiftBlue / 20.0;
    float blur = softness / 15.0 + 3.0 * pixel;
    w.y -= 0.02 * smoothstep(0.0, 1.0, edge + bump);
    float gray = stripes(0.98, 0.1, fract(direction), w, blur, bump);
    float b = stripes(1.0, 0.1 + 0.1 * smoothstep(0.7, 1.3, falling), fract(direction - blue), w, blur, bump);
    return half4(half3(gray, gray, b) * alpha, alpha) * color.a;
}
