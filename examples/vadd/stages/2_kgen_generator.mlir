kgen.generator export @"va::vadd(::UnsafePointer[::Bool(True), MutAnyOrigin, ::SIMD[::DType(float32), ::Int(1)], *?, ::AddressSpace(::Int(0))],::UnsafePointer[::Bool(True), MutAnyOrigin, ::SIMD[::DType(float32), ::Int(1)], *?, ::AddressSpace(::Int(0))],::UnsafePointer[::Bool(True), MutAnyOrigin, ::SIMD[::DType(float32), ::Int(1)], *?, ::AddressSpace(::Int(0))],::Int)"(%arg0: !kgen.pointer<none>, %arg1: !kgen.pointer<none>, %arg2: !kgen.pointer<none>, %arg3: index) -> !kgen.none attributes {LLVMMetadataArray = ["kgen.offload.kernelid", 0 : index], sourceName = "vadd", sourceParamList = #kgen.pog_list<[]>} {
    %none = kgen.param.constant: none = <#kgen.none>
    %0 = pop.stack_allocation 1 x index align 1 marked
    pop.stack_alloc.lifetime.start(%0) : !kgen.pointer<index>
    %1 = kgen.call @"std::gpu::primitives::id::_GlobalIdx::__getattr_param__[!kgen.string,::StringLiteral[$1]](::_GlobalIdx[$0])_REMOVED_ARG"<:type [typevalue<#kgen.genref<@"std::builtin::int::Int">>, index], :string "x">(%0) : (!kgen.pointer<index> byref_result) -> !kgen.none
    %2 = pop.load %0 : !kgen.pointer<index>
    %3 = kgen.call @"std::builtin::int::Int::__int__(::Int)"(%2) : (index) -> index
    %4 = pop.stack_allocation 1 x index align 1 marked
    pop.stack_alloc.lifetime.start(%4) : !kgen.pointer<index>
    pop.store %3, %4 : !kgen.pointer<index>
    %5 = index.cmp slt(%3, %arg3)
    %6 = pop.cast_from_builtin %5 : i1 to !kgen.scalar<bool>
    hlcf.if %6 {
      %7 = pop.pointer.bitcast %arg2 : !kgen.pointer<none> to !kgen.pointer<scalar<f32>>
      %8 = kgen.call @"def(self: ::Int) -> index|def(self: ::Int) -> index|27c5e7f2beeb2958[def(self: ::Int) -> index](::Int)"<:(index) -> index @"std::builtin::int::Int::__mlir_index__(::Int)">(%4) : (!kgen.pointer<index> read_mem) -> index
      %9 = pop.offset %7[%8] : !kgen.pointer<scalar<f32>>
      %10 = pop.pointer.bitcast %arg0 : !kgen.pointer<none> to !kgen.pointer<scalar<f32>>
      %11 = kgen.call @"def(self: ::Int) -> index|def(self: ::Int) -> index|27c5e7f2beeb2958[def(self: ::Int) -> index](::Int)"<:(index) -> index @"std::builtin::int::Int::__mlir_index__(::Int)">(%4) : (!kgen.pointer<index> read_mem) -> index
      %12 = pop.offset %10[%11] : !kgen.pointer<scalar<f32>>
      %13 = pop.pointer.bitcast %arg1 : !kgen.pointer<none> to !kgen.pointer<scalar<f32>>
      %14 = kgen.call @"def(self: ::Int) -> index|def(self: ::Int) -> index|27c5e7f2beeb2958[def(self: ::Int) -> index](::Int)"<:(index) -> index @"std::builtin::int::Int::__mlir_index__(::Int)">(%4) : (!kgen.pointer<index> read_mem) -> index
      %15 = pop.offset %13[%14] : !kgen.pointer<scalar<f32>>
      %16 = pop.load %12 : !kgen.pointer<scalar<f32>>
      %17 = pop.load %15 : !kgen.pointer<scalar<f32>>
      %18 = pop.add %16, %17 : !kgen.scalar<f32>
      pop.store %18, %9 : !kgen.pointer<scalar<f32>>
      pop.stack_alloc.lifetime.end(%4) : !kgen.pointer<index>
      pop.stack_alloc.lifetime.end(%0) : !kgen.pointer<index>
      hlcf.yield
    } else {
      pop.stack_alloc.lifetime.end(%4) : !kgen.po