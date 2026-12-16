// `ResourceDescriptorHeap[i]` must recover `SubpassInput<T>` and `SubpassInputMS<T>` from the
// untyped resource-heap handle, in both the direct and the `.Handle` (`DescriptorHandle<T>`)
// spelling, the same way it recovers textures and buffers. With `spvDescriptorHeapEXT` each input
// attachment is then loaded as a `SubpassData` image from the resource heap, with no descriptor
// set or binding.

//TEST:SIMPLE(filecheck=CHECK): -target spirv-asm -profile spirv_1_6 -entry main -stage fragment -capability spvDescriptorHeapEXT -emit-spirv-directly
//TEST:SIMPLE(filecheck=NOBIND): -target spirv-asm -profile spirv_1_6 -entry main -stage fragment -capability spvDescriptorHeapEXT -emit-spirv-directly
//TEST:SIMPLE(filecheck=DYN): -target spirv-asm -profile spirv_1_6 -entry dynamicResourceMain -stage fragment -emit-spirv-directly
//TEST:SIMPLE(filecheck=BINDLESS): -target spirv-asm -profile spirv_1_6 -entry main -stage fragment -emit-spirv-directly

struct Push
{
    uint inputIndex;
    uint msInputIndex;
    uint handleIndex;
};

[[vk::push_constant]]
ConstantBuffer<Push> push;

[shader("fragment")]
float4 main() : SV_Target0
{
    SubpassInput<float4> input = ResourceDescriptorHeap[push.inputIndex];
    SubpassInputMS<float4> inputMS = ResourceDescriptorHeap[push.msInputIndex];
    SubpassInput<float4>.Handle handle = ResourceDescriptorHeap[push.handleIndex];
    SubpassInput<float4> fromHandle = handle;
    return input.SubpassLoad() + inputMS.SubpassLoad(1) + fromHandle.SubpassLoad();
}

// CHECK-DAG: OpCapability InputAttachment
// CHECK-DAG: OpCapability DescriptorHeapEXT
// CHECK-DAG: OpExtension "SPV_KHR_untyped_pointers"
// CHECK-DAG: OpExtension "SPV_EXT_descriptor_heap"
// CHECK-DAG: OpDecorate %[[HEAP:[A-Za-z0-9_]+]] BuiltIn ResourceHeapEXT
// CHECK-DAG: %[[SUBPASS:[A-Za-z0-9_]+]] = OpTypeImage %float SubpassData 2 0 0 2 Unknown
// CHECK-DAG: %[[SUBPASS_MS:[A-Za-z0-9_]+]] = OpTypeImage %float SubpassData 2 0 1 2 Unknown
// CHECK-DAG: %[[SUBPASS_HEAP:[A-Za-z0-9_]+]] = OpTypeRuntimeArray %[[SUBPASS]]
// CHECK-DAG: %[[SUBPASS_MS_HEAP:[A-Za-z0-9_]+]] = OpTypeRuntimeArray %[[SUBPASS_MS]]

// Each input attachment is an untyped access chain into the resource heap, then a load of the
// `SubpassData` image through that pointer, which `SubpassLoad` reads.
// CHECK: %main = OpFunction
// CHECK-DAG: %[[INPUT_PTR:[A-Za-z0-9_]+]] = OpUntypedAccessChainKHR %{{[A-Za-z0-9_]+}} %[[SUBPASS_HEAP]] %[[HEAP]]
// CHECK-DAG: %[[INPUT_MS_PTR:[A-Za-z0-9_]+]] = OpUntypedAccessChainKHR %{{[A-Za-z0-9_]+}} %[[SUBPASS_MS_HEAP]] %[[HEAP]]
// CHECK-DAG: %[[FROM_HANDLE_PTR:[A-Za-z0-9_]+]] = OpUntypedAccessChainKHR %{{[A-Za-z0-9_]+}} %[[SUBPASS_HEAP]] %[[HEAP]]
// CHECK-DAG: %[[INPUT:[A-Za-z0-9_]+]] = OpLoad %[[SUBPASS]] %[[INPUT_PTR]]
// CHECK-DAG: %[[INPUT_MS:[A-Za-z0-9_]+]] = OpLoad %[[SUBPASS_MS]] %[[INPUT_MS_PTR]]
// CHECK-DAG: %[[FROM_HANDLE:[A-Za-z0-9_]+]] = OpLoad %[[SUBPASS]] %[[FROM_HANDLE_PTR]]
// CHECK-DAG: OpImageRead %v4float %[[INPUT]] %{{[A-Za-z0-9_]+}}{{$}}
// CHECK-DAG: OpImageRead %v4float %[[INPUT_MS]] %{{[A-Za-z0-9_]+}} Sample %int_1
// CHECK-DAG: OpImageRead %v4float %[[FROM_HANDLE]] %{{[A-Za-z0-9_]+}}{{$}}

// Heap-indexed input attachments are not descriptor-set bindings. The decorations all precede
// the first function, so checking that region covers the whole module.
// NOBIND-NOT: DescriptorSet
// NOBIND-NOT: Binding
// NOBIND: OpFunction

// Without `spvDescriptorHeapEXT`, input attachments come from the default bindless descriptor
// arrays. Vulkan has no bindless binding slot for them, so they use the binding for other
// descriptor types (3 with the default `VkMutable` layout).
// BINDLESS-DAG: OpDecorate %[[BINDLESS_HEAP:[A-Za-z0-9_]+]] Binding 3
// BINDLESS-DAG: %[[BINDLESS_SUBPASS:[A-Za-z0-9_]+]] = OpTypeImage %float SubpassData 2 0 0 2 Unknown
// BINDLESS-DAG: %[[BINDLESS_ARRAY:[A-Za-z0-9_]+]] = OpTypeRuntimeArray %[[BINDLESS_SUBPASS]]
// BINDLESS: %main = OpFunction
// BINDLESS: OpAccessChain %{{[A-Za-z0-9_]+}} %[[BINDLESS_HEAP]]
// BINDLESS: OpImageRead %v4float

// An input attachment is also a general `__DynamicResource` cast target, like a texture: both the
// implicit conversion and `.as<T>()` read it from the dynamic resource array.
[vk::binding(0, 100)]
__DynamicResource<__DynamicResourceKind.General> dynamicResources[];

[shader("fragment")]
float4 dynamicResourceMain() : SV_Target0
{
    SubpassInput<float4> implicitInput = dynamicResources[push.inputIndex];
    SubpassInput<float4> castInput = dynamicResources[push.handleIndex].as<SubpassInput<float4>>();
    return implicitInput.SubpassLoad() + castInput.SubpassLoad();
}

// DYN-DAG: OpDecorate %[[DYN_ARRAY:[A-Za-z0-9_]+]] DescriptorSet 100
// DYN-DAG: %[[DYN_SUBPASS:[A-Za-z0-9_]+]] = OpTypeImage %float SubpassData 2 0 0 2 Unknown
// DYN-DAG: %[[DYN_SUBPASS_ARRAY:[A-Za-z0-9_]+]] = OpTypeRuntimeArray %[[DYN_SUBPASS]]
// DYN: %dynamicResourceMain = OpFunction
// DYN-DAG: %[[DYN_IMPLICIT_PTR:[A-Za-z0-9_]+]] = OpAccessChain %{{[A-Za-z0-9_]+}} %[[DYN_ARRAY]]
// DYN-DAG: %[[DYN_CAST_PTR:[A-Za-z0-9_]+]] = OpAccessChain %{{[A-Za-z0-9_]+}} %[[DYN_ARRAY]]
// DYN-DAG: %[[DYN_IMPLICIT:[A-Za-z0-9_]+]] = OpLoad %[[DYN_SUBPASS]] %[[DYN_IMPLICIT_PTR]]
// DYN-DAG: %[[DYN_CAST:[A-Za-z0-9_]+]] = OpLoad %[[DYN_SUBPASS]] %[[DYN_CAST_PTR]]
// DYN-DAG: OpImageRead %v4float %[[DYN_IMPLICIT]]
// DYN-DAG: OpImageRead %v4float %[[DYN_CAST]]
