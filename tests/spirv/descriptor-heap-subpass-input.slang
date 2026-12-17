// Regression test for descriptor-heap sourced SubpassInput values:
// `ResourceDescriptorHeap[i]` must recover a `SubpassInput<T>` / `SubpassInputMS<T>`
// from the untyped heap handle via the core-module implicit conversion, and the
// resulting heap load must classify the subpass input as an image descriptor: an
// `OpUntypedAccessChainKHR` into the heap followed by an `OpLoad` of the
// `SubpassData` image, then `OpImageRead` from the `SubpassLoad`. A heap-sourced
// subpass input has no `Binding` / `DescriptorSet` decorations.

//TEST:SIMPLE(filecheck=CHECK): -target spirv-asm -entry main -stage fragment -profile spirv_1_6 -capability spvDescriptorHeapEXT -emit-spirv-directly
//TEST:SIMPLE(filecheck=MS): -target spirv-asm -entry mainMS -stage fragment -profile spirv_1_6 -capability spvDescriptorHeapEXT -emit-spirv-directly
//TEST:SIMPLE(filecheck=HANDLE): -target spirv-asm -entry mainHandle -stage fragment -profile spirv_1_6 -capability spvDescriptorHeapEXT -emit-spirv-directly

struct Push
{
    uint inputIndex;
    uint multisampleIndex;
};

[[vk::push_constant]]
ConstantBuffer<Push> push;

[shader("fragment")]
float4 main() : SV_Target0
{
    SubpassInput<float4> input = ResourceDescriptorHeap[push.inputIndex];
    return input.SubpassLoad();
}

[shader("fragment")]
float4 mainMS() : SV_Target0
{
    SubpassInputMS<float4> input = ResourceDescriptorHeap[push.multisampleIndex];
    return input.SubpassLoad(1);
}

// The `DescriptorHandle<SubpassInput<T>>` spelling: `__SubpassImpl` conforms to
// `IOpaqueDescriptor`, so the generic heap-handle-to-DescriptorHandle conversion
// applies, and dereferencing converts the handle back into the subpass input.
[shader("fragment")]
float4 mainHandle() : SV_Target0
{
    DescriptorHandle<SubpassInput<float4>> handle = ResourceDescriptorHeap[push.inputIndex];
    SubpassInput<float4> input = *handle;
    return input.SubpassLoad();
}

// CHECK: OpCapability InputAttachment
// CHECK: OpCapability DescriptorHeapEXT
// CHECK: OpExtension "SPV_KHR_untyped_pointers"
// CHECK: OpExtension "SPV_EXT_descriptor_heap"
// CHECK: OpTypeImage {{.*}} SubpassData
// CHECK: BuiltIn ResourceHeapEXT
// CHECK-NOT: OpDecorate {{.*}} Binding
// CHECK-NOT: OpDecorate {{.*}} DescriptorSet
// CHECK: OpUntypedAccessChainKHR
// CHECK: OpLoad
// CHECK: OpImageRead

// The multisampled variant must take the same image-descriptor heap path, with
// the `Sample` image operand on the `OpImageRead`.
// MS: OpCapability InputAttachment
// MS: OpCapability DescriptorHeapEXT
// MS: OpTypeImage {{.*}} SubpassData 2 0 1 2 Unknown
// MS: BuiltIn ResourceHeapEXT
// MS-NOT: OpDecorate {{.*}} Binding
// MS-NOT: OpDecorate {{.*}} DescriptorSet
// MS: OpUntypedAccessChainKHR
// MS: OpLoad
// MS: OpImageRead {{.*}} Sample

// The handle spelling takes the same image-descriptor heap path.
// HANDLE: OpCapability InputAttachment
// HANDLE: OpCapability DescriptorHeapEXT
// HANDLE: OpTypeImage {{.*}} SubpassData
// HANDLE: BuiltIn ResourceHeapEXT
// HANDLE-NOT: OpDecorate {{.*}} Binding
// HANDLE-NOT: OpDecorate {{.*}} DescriptorSet
// HANDLE: OpUntypedAccessChainKHR
// HANDLE: OpLoad
// HANDLE: OpImageRead
