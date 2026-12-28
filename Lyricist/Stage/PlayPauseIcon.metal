#include <metal_stdlib>
using namespace metal;

[[ stitchable ]] half4 hardEdge(float2 position, half4 color, float steepness) {
    float alpha = saturate((color.a - 0.5) * steepness + 0.5);
    return half4(color.rgb / max(color.a, 0.001h) * alpha, alpha);
}
