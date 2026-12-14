// 32 receiver points, 8 lanes of work per point. Threadgroup storage only for live bases.
kernel void tile16(device const float4 *weights [[buffer(0)]],
    device const uchar4 *index16 [[buffer(1)]],device const ushort4 *rows16 [[buffer(2)]],
    device const ushort2 *ranges16 [[buffer(3)]],device float* result [[buffer(4)]],
    constant float4& eye [[buffer(5)]],uint tid [[thread_index_in_threadgroup]],
    uint3 tg [[threadgroup_position_in_grid]]){
    threadgroup float basis[245*32];
    uint lane=tid%32, w16=tid/32, node=tg.x*32+lane;
    if(w16==0u){
        uint i=min(node,2144u);
        // FEATURES
        for(uint j=0;j<10;j++)basis[j*32+lane]=X[j];
        for(uint j=0;j<6;j++)basis[(10+j)*32+lane]=Z[j];
        for(uint j=0;j<227;j++){
            uint p16=active16[j];
            basis[(16+j)*32+lane]=A[p16/32]*F[p16%32];
        }
        basis[243*32+lane]=1.f/(1.f-eye.w+eye.w*dot(delta,delta));
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    for(uint ch=w16;ch<20;ch+=8){
        uint k=jobs16[ch];
        ushort2 span=ranges16[k];
        float total=0;
        for(uint row=span.x;row<span.y;row++){
            ushort4 attr=rows16[row];
            float4 sums=0;
            for(uint j=attr.x;j<attr.y;j++){
                uint4 ix=uint4(index16[j])*32+(16*32+lane);
                float4 vals=float4(basis[ix.x],basis[ix.y],basis[ix.z],basis[ix.w]);
                sums=fma(vals,weights[j],sums);
            }
            float pos=basis[uint(attr.z)*32+lane]*basis[uint(attr.w)*32+lane];
            total=fma(dot(sums,float4(1.f)),pos,total);
        }
        if(k==0)basis[244*32+lane]=exp(total)*basis[243*32+lane];
        if(node<2145)result[20*node+k]=total;
    }
    threadgroup_barrier(mem_flags::mem_threadgroup | mem_flags::mem_device);
    if(node<2145){
        float factor=basis[244*32+lane];
        for(uint k=w16;k<20;k+=8)result[20*node+k]=k==0?factor:result[20*node+k]*factor;
    }
}
kernel void packed16(device const float4 *weights [[buffer(0)]],
    device const uchar4 *index16 [[buffer(1)]],device const ushort4 *rows16 [[buffer(2)]],
    device const ushort2 *ranges16 [[buffer(3)]],device float* result [[buffer(4)]],
    device const float *basis [[buffer(5)]],uint2 gid [[thread_position_in_grid]]){
    uint i=gid.x,k=gid.y;
    float total=0;
    ushort2 span=ranges16[k];
    for(uint row=span.x;row<span.y;row++){
        ushort4 attr=rows16[row];
        float4 sums=0;
        for(uint j=attr.x;j<attr.y;j++){
            uint4 ix=uint4(index16[j])*stride15+(16*stride15+i);
            float4 vals=float4(basis[ix.x],basis[ix.y],basis[ix.z],basis[ix.w]);
            sums=fma(vals,weights[j],sums);
        }
        float pos=basis[uint(attr.z)*stride15+i]*basis[uint(attr.w)*stride15+i];
        total=fma(dot(sums,float4(1.f)),pos,total);
    }
    result[20*i+k]=total;
}
