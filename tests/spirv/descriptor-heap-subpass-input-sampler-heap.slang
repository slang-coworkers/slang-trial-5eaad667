// An input attachment is a resource-heap descriptor, so `SubpassInput<T>` and its `.Handle` can be
// recovered from `ResourceDescriptorHeap[i]` only. A `SamplerDescriptorHeap[i]` handle must still be
// a type mismatch, for both the direct and the `DescriptorHandle<T>` spelling.

//DIAGNOSTIC_TEST:SIMPLE(diag=CHECK): -target spirv -profile spirv_1_6 -entry main -stage fragment -capability spvDescriptorHeapEXT

struct Push
{
    uint inputIndex;
    uint handleIndex;
};

[[vk::push_constant]]
ConstantBuffer<Push> push;

[shader("fragment")]
float4 main() : SV_Target0
{
    SubpassInput<float4> bad1 = SamplerDescriptorHeap[push.inputIndex];
//CHECK:                                             ^ E30019
//CHECK:                                             ^ expected an expression of type '__SubpassImpl<vector<float,4>, 0>', got 'UntypedSamplerHandle'
    SubpassInput<float4>.Handle bad2 = SamplerDescriptorHeap[push.handleIndex];
//CHECK:                                                    ^ E30019
//CHECK:                                                    ^ expected an expression of type 'DescriptorHandle<__SubpassImpl<vector<float,4>, 0>>', got 'UntypedSamplerHandle'
    return bad1.SubpassLoad() + (*bad2).SubpassLoad();
}
