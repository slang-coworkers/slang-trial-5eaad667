#pragma once

namespace Slang
{

struct IRModule;
struct IRType;
class TargetProgram;
class DiagnosticSink;
class SourceLoc;

/// Report an error if `type` is an input attachment and `targetProgram` emits GLSL.
/// Descriptor handles, `ResourceDescriptorHeap[i]` and `__DynamicResource` casts are lowered to a
/// global of the resource type (an array for a heap), and GLSL requires an
/// `input_attachment_index` on every `subpassInput`, which such a global does not have.
/// SPIR-V emitted directly declares input attachments without that index.
void diagnoseSubpassInputDescriptorForGLSL(
    TargetProgram* targetProgram,
    IRType* type,
    SourceLoc loc,
    DiagnosticSink* sink);

/// Replace `GetDynamicResourceHeap` insts with an actual array of resources.
void lowerDynamicResourceHeap(IRModule* module, TargetProgram* targetProgram, DiagnosticSink* sink);

/// Lower any surviving untyped descriptor-heap handle (`UntypedResourceHandleType` /
/// `UntypedSamplerHandleType`) to its underlying `uint` heap index, so emit and layout never
/// observe an untyped handle.
void lowerUntypedResourceHandleToUInt(IRModule* module);

} // namespace Slang
