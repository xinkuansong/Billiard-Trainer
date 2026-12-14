#include <metal_stdlib>
using namespace metal;

// Compare resolved storage, not sampled linear color. Exclude row padding.
kernel void delta(device const uint *prev [[buffer(0)]],
                  device const uint *curr [[buffer(1)]],
                  device atomic_uint *counts [[buffer(2)]],
                  constant uint4 &size [[buffer(3)]],
                  uint2 p [[thread_position_in_grid]],
                  uint lane [[thread_index_in_simdgroup]]) {
    bool valid = p.x < size.x && p.y < size.y;
    uint index = p.y * size.z + p.x;
    uint a = valid ? prev[index] : 0u;
    uint b = valid ? curr[index] : 0u;
    int4 diff = abs(int4(as_type<uchar4>(a)) - int4(as_type<uchar4>(b)));
    uint peak = simd_max(uint(max(max(diff.x,diff.y),max(diff.z,diff.w))));
    uint n = simd_sum(uint(a != b));
    uint total = simd_sum(uint(valid));
    if (lane == 0) {
        atomic_fetch_add_explicit(counts+size.w, total, memory_order_relaxed);
        if (n) {
            atomic_fetch_add_explicit(counts+size.w+1, n, memory_order_relaxed);
            atomic_fetch_max_explicit(counts+size.w+2, peak, memory_order_relaxed);
        }
    }
}
