// GLSL requires an `input_attachment_index` on every `subpassInput`, and the array that a
// descriptor heap, a `DescriptorHandle<T>` or a `__DynamicResource` cast is lowered to has none.
// Reading a `SubpassInput<T>` through any of them must be diagnosed when emitting GLSL, instead of
// emitting index-less `subpassInput`s that glslang rejects. Each path is its own entry point
// because the heap and handle spellings share one lowered heap array.

//DIAGNOSTIC_TEST:SIMPLE(diag=HEAP): -target glsl -entry heapMain -stage fragment
//DIAGNOSTIC_TEST:SIMPLE(diag=HEAP): -target spirv -entry heapMain -stage fragment -emit-spirv-via-glsl
//DIAGNOSTIC_TEST:SIMPLE(diag=HANDLE): -target glsl -entry handleMain -stage fragment
//DIAGNOSTIC_TEST:SIMPLE(diag=DYN): -target glsl -entry dynamicResourceMain -stage fragment

struct Push
{
    uint inputIndex;
    uint handleIndex;
};

[[vk::push_constant]]
ConstantBuffer<Push> push;

[shader("fragment")]
float4 heapMain() : SV_Target0
{
    SubpassInput<float4> input = ResourceDescriptorHeap[push.inputIndex];
//HEAP:                                                ^ E39033
//HEAP:                                                ^ 'SubpassInput' cannot be read through a descriptor handle
    return input.SubpassLoad();
}

[shader("fragment")]
float4 handleMain() : SV_Target0
{
    SubpassInput<float4>.Handle handle = ResourceDescriptorHeap[push.handleIndex];
    return (*handle).SubpassLoad();
//HANDLE:   ^ E39033
//HANDLE:   ^ 'SubpassInput' cannot be read through a descriptor handle
}

[vk::binding(0, 100)]
__DynamicResource<__DynamicResourceKind.General> dynamicResources[];

[shader("fragment")]
float4 dynamicResourceMain() : SV_Target0
{
    SubpassInput<float4> implicitInput = dynamicResources[push.inputIndex];
//DYN:                                                   ^ E39033
//DYN:                                                   ^ 'SubpassInput' cannot be read through a descriptor handle
    let castInput = dynamicResources[push.handleIndex].asOpaqueDescriptor<SubpassInput<float4>>();
//DYN:                                                                                         ^ E39033
//DYN:                                                                                         ^ 'SubpassInput' cannot be read through a descriptor handle
    return implicitInput.SubpassLoad() + castInput.SubpassLoad();
}
