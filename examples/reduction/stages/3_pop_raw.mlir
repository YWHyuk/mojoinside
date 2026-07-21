kgen.func export @kernel_warp_reduce_Pointer6A6AoA6A6AcB6A6A_38496634fe5b90a4(%arg0: !kgen.pointer<none>, %arg1: !kgen.pointer<none>, %arg2: !kgen.scalar<index>) attributes {LLVMMetadata = {kgen.offload.kernelid = 0 : index}, convergent} {
  %simd = kgen.param.constant: scalar<f32> = <"0">
  %none = kgen.param.constant: none = <#kgen.none>
  pop.stack_alloc.lifetime.start()
  %struct = kgen.param.constant: struct<()> = <{  }>
  %0 = pop.call_llvm_intrinsic  "llvm.nvvm.read.ptx.sreg.tid.x", (%struct) : (!kgen.struct<()>) -> !kgen.scalar<ui32>
  %1 = pop.cast fast %0 : !kgen.scalar<ui32> to !kgen.scalar<index>
  %2 = pop.call_llvm_intrinsic  "llvm.nvvm.read.ptx.sreg.ctaid.x", (%struct) : (!kgen.struct<()>) -> !kgen.scalar<ui32>
  %3 = pop.cast fast %2 : !kgen.scalar<ui32> to !kgen.scalar<index>
  %4 = pop.call_llvm_intrinsic  "llvm.nvvm.read.ptx.sreg.ntid.x", (%struct) : (!kgen.struct<()>) -> !kgen.scalar<si32>
  %5 = pop.cast fast %4 : !kgen.scalar<si32> to !kgen.scalar<index>
  %6 = pop.mul %3, %5 : !kgen.scalar<index>
  %7 = pop.add %6, %1 : !kgen.scalar<index>
  %8 = pop.cmp lt(%7, %arg2) : <1, index>
  %9 = hlcf.if %8 -> !kgen.scalar<f32> {
    %25 = pop.pointer.bitcast %arg0 : !kgen.pointer<none> to !kgen.pointer<scalar<f32>>
    %26 = pop.cast_to_builtin %7 : !kgen.scalar<index> to index
    %27 = pop.offset %25[%26] : !kgen.pointer<scalar<f32>>
    %28 = pop.load    %27 : !kgen.pointer<scalar<f32>>
    hlcf.yield %28 : !kgen.scalar<f32>
  } else {
    hlcf.yield %simd : !kgen.scalar<f32>
  }
  %simd_0 = kgen.param.constant: scalar<ui32> = <1>
  %simd_1 = kgen.param.constant: scalar<ui32> = <2>
  %simd_2 = kgen.param.constant: scalar<ui32> = <4>
  %simd_3 = kgen.param.constant: scalar<ui32> = <8>
  %simd_4 = kgen.param.constant: scalar<si32> = <-1>
  %simd_5 = kgen.param.constant: scalar<si32> = <31>
  %simd_6 = kgen.param.constant: scalar<ui32> = <16>
  %10 = kgen.struct.create(%simd_4, %9, %simd_6, %simd_5) : !kgen.struct<(scalar<si32>, scalar<f32>, scalar<ui32>, scalar<si32>)>
  %11 = pop.call_llvm_intrinsic side_effecting "llvm.nvvm.shfl.sync.bfly.f32", (%10) : (!kgen.struct<(scalar<si32>, scalar<f32>, scalar<ui32>, scalar<si32>)>) -> !kgen.scalar<f32>
  %12 = pop.add %9, %11 : !kgen.scalar<f32>
  %13 = kgen.struct.create(%simd_4, %12, %simd_3, %simd_5) : !kgen.struct<(scalar<si32>, scalar<f32>, scalar<ui32>, scalar<si32>)>
  %14 = pop.call_llvm_intrinsic side_effecting "llvm.nvvm.shfl.sync.bfly.f32", (%13) : (!kgen.struct<(scalar<si32>, scalar<f32>, scalar<ui32>, scalar<si32>)>) -> !kgen.scalar<f32>
  %15 = pop.add %12, %14 : !kgen.scalar<f32>
  %16 = kgen.struct.create(%simd_4, %15, %simd_2, %simd_5) : !kgen.struct<(scalar<si32>, scalar<f32>, scalar<ui32>, scalar<si32>)>
  %17 = pop.call_llvm_intrinsic side_effecting "llvm.nvvm.shfl.sync.bfly.f32", (%16) : (!kgen.struct<(scalar<si32>, scalar<f32>, scalar<ui32>, scalar<si32>)>) -> !kgen.scalar<f32>
  %18 = pop.add %15, %17 : !kgen.scalar<f32>
  %19 = kgen.struct.create(%simd_4, %18, %simd_1, %simd_5) : !kgen.struct<(scalar<si32>, scalar<f32>, scalar<ui32>, scalar<si32>)>
  %20 = pop.call_llvm_intrinsic side_effecting "llvm.nvvm.shfl.sync.bfly.f32", (%19) : (!kgen.struct<(scalar<si32>, scalar<f32>, scalar<ui32>, scalar<si32>)>) -> !kgen.scalar<f32>
  %21 = pop.add %18, %20 : !kgen.scalar<f32>
  %22 = kgen.struct.create(%simd_4, %21, %simd_0, %simd_5) : !kgen.struct<(scalar<si32>, scalar<f32>, scalar<ui32>, scalar<si32>)>
  %23 = pop.call_llvm_intrinsic side_effecting "llvm.nvvm.shfl.sync.bfly.f32", (%22) : (!kgen.struct<(scalar<si32>, scalar<f32>, scalar<ui32>, scalar<si32>)>) -> !kgen.scalar<f32>
  %24 = pop.add %21, %23 : !kgen.scalar<f32>
  hlcf.if %8 {
    %25 = pop.pointer.bitcast %arg1 : !kgen.pointer<none> to !kgen.pointer<scalar<f32>>
    %26 = pop.cast_to_builtin %7 : !kgen.scalar<index> to index
    %27 = pop.offset %25[%26] : !kgen.pointer<scalar<f32>>
    pop.store   %24, %27 : !kgen.pointer<scalar<f32>>
    pop.stack_alloc.lifetime.end()
    hlcf.yield
  } else {
    pop.stack_alloc.lifetime.end()
    hlcf.yield
  }
  kgen.return
}