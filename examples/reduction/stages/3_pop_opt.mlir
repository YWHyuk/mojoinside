kgen.func export @kernel_warp_reduce_Pointer6A6AoA6A6AcB6A6A_38496634fe5b90a4(%arg0: !kgen.pointer<none>, %arg1: !kgen.pointer<none>, %arg2: !kgen.scalar<index>) attributes {LLVMMetadata = {kgen.offload.kernelid = 0 : index}, convergent} {
    %simd = kgen.param.constant: scalar<ui32> = <16>
    %simd_0 = kgen.param.constant: scalar<si32> = <31>
    %simd_1 = kgen.param.constant: scalar<si32> = <-1>
    %simd_2 = kgen.param.constant: scalar<ui32> = <8>
    %simd_3 = kgen.param.constant: scalar<ui32> = <4>
    %simd_4 = kgen.param.constant: scalar<ui32> = <2>
    %simd_5 = kgen.param.constant: scalar<ui32> = <1>
    %struct = kgen.param.constant: struct<()> = <{  }>
    %simd_6 = kgen.param.constant: scalar<f32> = <"0">
    %0 = pop.pointer.bitcast %arg1 : !kgen.pointer<none> to !kgen.pointer<scalar<f32>>
    %1 = pop.pointer.bitcast %arg0 : !kgen.pointer<none> to !kgen.pointer<scalar<f32>>
    %2 = pop.call_llvm_intrinsic  "llvm.nvvm.read.ptx.sreg.tid.x", (%struct) : (!kgen.struct<()>) -> !kgen.scalar<ui32>
    %3 = pop.cast fast %2 : !kgen.scalar<ui32> to !kgen.scalar<index>
    %4 = pop.call_llvm_intrinsic  "llvm.nvvm.read.ptx.sreg.ctaid.x", (%struct) : (!kgen.struct<()>) -> !kgen.scalar<ui32>
    %5 = pop.cast fast %4 : !kgen.scalar<ui32> to !kgen.scalar<index>
    %6 = pop.call_llvm_intrinsic  "llvm.nvvm.read.ptx.sreg.ntid.x", (%struct) : (!kgen.struct<()>) -> !kgen.scalar<si32>
    %7 = pop.cast fast %6 : !kgen.scalar<si32> to !kgen.scalar<index>
    %8 = pop.mul %5, %7 : !kgen.scalar<index>
    %9 = pop.add %8, %3 : !kgen.scalar<index>
    %10 = pop.cast_to_builtin %9 : !kgen.scalar<index> to index
    %11 = pop.offset %0[%10] : !kgen.pointer<scalar<f32>>
    %12 = pop.offset %1[%10] : !kgen.pointer<scalar<f32>>
    %13 = pop.cmp lt(%9, %arg2) : <1, index>
    %14 = hlcf.if %13 -> !kgen.scalar<f32> {
      %30 = pop.load    %12 : !kgen.pointer<scalar<f32>>
      hlcf.yield %30 : !kgen.scalar<f32>
    } else {
      hlcf.yield %simd_6 : !kgen.scalar<f32>
    }
    %15 = kgen.struct.create(%simd_1, %14, %simd, %simd_0) : !kgen.struct<(scalar<si32>, scalar<f32>, scalar<ui32>, scalar<si32>)>
    %16 = pop.call_llvm_intrinsic side_effecting "llvm.nvvm.shfl.sync.bfly.f32", (%15) : (!kgen.struct<(scalar<si32>, scalar<f32>, scalar<ui32>, scalar<si32>)>) -> !kgen.scalar<f32>
    %17 = pop.add %14, %16 : !kgen.scalar<f32>
    %18 = kgen.struct.create(%simd_1, %17, %simd_2, %simd_0) : !kgen.struct<(scalar<si32>, scalar<f32>, scalar<ui32>, scalar<si32>)>
    %19 = pop.call_llvm_intrinsic side_effecting "llvm.nvvm.shfl.sync.bfly.f32", (%18) : (!kgen.struct<(scalar<si32>, scalar<f32>, scalar<ui32>, scalar<si32>)>) -> !kgen.scalar<f32>
    %20 = pop.add %17, %19 : !kgen.scalar<f32>
    %21 = kgen.struct.create(%simd_1, %20, %simd_3, %simd_0) : !kgen.struct<(scalar<si32>, scalar<f32>, scalar<ui32>, scalar<si32>)>
    %22 = pop.call_llvm_intrinsic side_effecting "llvm.nvvm.shfl.sync.bfly.f32", (%21) : (!kgen.struct<(scalar<si32>, scalar<f32>, scalar<ui32>, scalar<si32>)>) -> !kgen.scalar<f32>
    %23 = pop.add %20, %22 : !kgen.scalar<f32>
    %24 = kgen.struct.create(%simd_1, %23, %simd_4, %simd_0) : !kgen.struct<(scalar<si32>, scalar<f32>, scalar<ui32>, scalar<si32>)>
    %25 = pop.call_llvm_intrinsic side_effecting "llvm.nvvm.shfl.sync.bfly.f32", (%24) : (!kgen.struct<(scalar<si32>, scalar<f32>, scalar<ui32>, scalar<si32>)>) -> !kgen.scalar<f32>
    %26 = pop.add %23, %25 : !kgen.scalar<f32>
    %27 = kgen.struct.create(%simd_1, %26, %simd_5, %simd_0) : !kgen.struct<(scalar<si32>, scalar<f32>, scalar<ui32>, scalar<si32>)>
    %28 = pop.call_llvm_intrinsic side_effecting "llvm.nvvm.shfl.sync.bfly.f32", (%27) : (!kgen.struct<(scalar<si32>, scalar<f32>, scalar<ui32>, scalar<si32>)>) -> !kgen.scalar<f32>
    %29 = pop.add %26, %28 : !kgen.scalar<f32>
    hlcf.if %13 {
      pop.store   %29, %11 : !kgen.pointer<scalar<f32>>
      hlcf.yield
    } else {
      hlcf.yield
    }
    kgen.return
  }
}