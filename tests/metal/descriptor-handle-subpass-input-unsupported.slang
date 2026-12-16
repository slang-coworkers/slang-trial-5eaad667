// Metal reads input attachments only through framebuffer fetch on fragment-shader inputs, and a
// `DescriptorHandle<T>` on Metal has the layout of the resource itself in an argument buffer, so a
// handle to a `SubpassInput<T>` must be diagnosed instead of reaching Metal emit as an unlowered
// input attachment.

//DIAGNOSTIC_TEST:SIMPLE(diag=CHECK): -target metal -entry main -stage fragment

struct Params
{
    DescriptorHandle<SubpassInput<float4>> input;
};

ConstantBuffer<Params> params;

[shader("fragment")]
float4 main() : SV_Target0
{
    return (*params.input).SubpassLoad();
//CHECK:    ^ E39033
//CHECK:    ^ 'SubpassInput' cannot be read through a descriptor handle, 'ResourceDescriptorHeap' or '__DynamicResource' when compiling to Metal
}
