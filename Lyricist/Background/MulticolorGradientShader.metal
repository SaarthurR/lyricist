//
//  MulticolorGradientShader.metal
//  RandomPathAinmation
//
//  Created by Alexey Vorobyov on 09.09.2023.
//

#include <metal_stdlib>
using namespace metal;

struct Spots {
    float2 places[8];
    float3 colors[8];
};

float2 hash23(float3 p3) {
    p3 = fract(p3 * float3(443.897, 441.423, .0973));
    p3 += dot(p3, p3.yzx + 19.19);
    return fract((p3.xx + p3.yz) * p3.zy);
}


[[ stitchable ]] half4 gradient(
    float2 position,
    half4 currentColor,
    float4 box,
    constant Spots& spots [[buffer(0)]],
    int size_in_bytes
) {
    float2 size = box.zw;
    float2 noise = hash23(float3(position / size.x, 0));  // a little grain, or the soft colors show steps
    float2 uv = (position + sin(noise * 2 * M_PI_F) * 2) / size.x;
    float2 tall = float2(1, size.y / size.x);

    float3 color = 0;
    float total = 0;
    for (int i = 0; i < 8; i++) {
        float2 way = uv - spots.places[i] * tall;
        float near = dot(way, way);
        float weight = 1 / (0.002 + near * sqrt(sqrt(near)));  // distance to the power of 2.5
        color += weight * spots.colors[i];
        total += weight;
    }
    return half4(half3(color / total), 1);
}
