  kgen.generator export @"kernel::warp_reduce(::Pointer[::Bool(True), MutUnsafeAnyOrigin, ::SIMD[::DType(float32), ::SIMDSize(1)], *?, ::AddressSpace(::SIMDSize(0)), ::Bool(False)],::Pointer[::Bool(True), MutUnsafeAnyOrigin, ::SIMD[::DType(float32), ::SIMDSize(1)], *?, ::AddressSpace(::SIMDSize(0)), ::Bool(False)],::SIMD[::DType(int), ::SIMDSize(1)])"(%arg0: !kgen.pointer<none>, %arg1: !kgen.pointer<none>, %arg2: !kgen.scalar<index>) -> !kgen.none attributes {LLVMMetadataArray = ["kgen.offload.kernelid", 0 : index], sourceFuncTypeGenerator = #kgen.type<(!kgen.typevalue<#kgen.genref<@"std::memory::unsafe_pointer::Pointer"<:scalar<bool> true, :struct<()> {  }, :type [typevalue<#kgen.genref<@"std::builtin::simd::SIMD"<:dtype f32, 1>>>, scalar<f32>], :struct<()> {  }, 0, :scalar<bool> false>>>, !kgen.typevalue<#kgen.genref<@"std::memory::unsafe_pointer::Pointer"<:scalar<bool> true, :struct<()> {  }, :type [typevalue<#kgen.genref<@"std::builtin::simd::SIMD"<:dtype f32, 1>>>, scalar<f32>], :struct<()> {  }, 0, :scalar<bool> false>>>, !kgen.typevalue<#kgen.genref<@"std::builtin::simd::SIMD"<:dtype index, 1>>>) -> !kgen.none, (!kgen.pointer<none>, !kgen.pointer<none>, !kgen.scalar<index>) -> !kgen.none> : !kgen.type, sourceName = "warp_reduce", sourceParamList = #kgen.pog_list<[]>} {
    %simd = kgen.param.constant: scalar<f32> = <"0">
    %none = kgen.param.constant: none = <#kgen.none>
    %0 = pop.stack_allocation 1 x scalar<index> align 1 marked
    pop.stack_alloc.lifetime.start(%0) : !kgen.pointer<scalar<index>>
    %1 = kgen.call @"std::gpu::primitives::id::_GlobalIdx::__getattr_param__[!kgen.string,::StringLiteral[$1]](::_GlobalIdx[$0])_REMOVED_ARG"<:type [typevalue<#kgen.genref<@"std::builtin::simd::SIMD"<:dtype index, 1>>>, scalar<index>], :string "x">(%0) : (!kgen.pointer<scalar<index>> byref_result) -> !kgen.none
    %2 = pop.load    %0 : !kgen.pointer<scalar<index>>
    %3 = pop.cmp lt(%2, %arg2) : <1, index>
    %4 = hlcf.if %3 -> !kgen.scalar<f32> {
      %6 = pop.pointer.bitcast %arg0 : !kgen.pointer<none> to !kgen.pointer<scalar<f32>>
      %7 = kgen.call @"std::builtin::simd::SIMD::__mlir_index__(::SIMD[$0, $1])"<:dtype index, 1>(%2) : (!kgen.scalar<index>) -> index
      %8 = pop.offset %6[%7] : !kgen.pointer<scalar<f32>>
      %9 = pop.load    %8 : !kgen.pointer<scalar<f32>>
      hlcf.yield %9 : !kgen.scalar<f32>
    } else {
      hlcf.yield %simd : !kgen.scalar<f32>
    }
    %5 = kgen.call tail @"std::gpu::primitives::warp::sum[::DType,::SIMDSize](::SIMD[$0, $1])"<:dtype f32, 1>(%4) : (!kgen.scalar<f32>) -> !kgen.scalar<f32>
    hlcf.if %3 {
      %6 = pop.pointer.bitcast %arg1 : !kgen.pointer<none> to !kgen.pointer<scalar<f32>>
      %7 = kgen.call @"std::builtin::simd::SIMD::__mlir_index__(::SIMD[$0, $1])"<:dtype index, 1>(%2) : (!kgen.scalar<index>) -> index
      %8 = pop.offset %6[%7] : !kgen.pointer<scalar<f32>>
      pop.store   %5, %8 : !kgen.pointer<scalar<f32>>
      pop.stack_alloc.lifetime.end(%0) : !kgen.pointer<scalar<index>>
      hlcf.yield
    } else {
      pop.stack_alloc.lifetime.end(%0) : !kgen.pointer<scalar<index>>
      hlcf.yield
    }
    kgen.return %none : !kgen.none
  }