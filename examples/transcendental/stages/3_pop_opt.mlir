kgen.func export @kernel_transcend_Pointer_Bo6A6AoA6A6AcB6A6A_23303940e66d20e9(%arg0: !kgen.pointer<none>, %arg1: !kgen.pointer<none>, %arg2: !kgen.scalar<index>) attributes {LLVMMetadata = {kgen.offload.kernelid = 0 : index}} {
    %index0 = kgen.param.constant = <0>
    %simd = kgen.param.constant: scalar<f32> = <"0">
    %simd_0 = kgen.param.constant: scalar<f32> = <"1.44269502">
    %struct = kgen.param.constant: struct<()> = <{  }>
    %0 = pop.pointer.bitcast %arg0 : !kgen.pointer<none> to !kgen.pointer<scalar<f32>>
    %1 = pop.pointer.bitcast %arg1 : !kgen.pointer<none> to !kgen.pointer<scalar<f32>>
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
    hlcf.if %13 {
      %14 = pop.load    %11 : !kgen.pointer<scalar<f32>>
      %15 = pop.mul %14, %simd_0 : !kgen.scalar<f32>
      %16 = kgen.struct.create(%15) : !kgen.struct<(scalar<f32>)>
      %17 = pop.inline_asm   "ex2.approx.ftz.f32 $0, $1;", "=f,f", (%16) : (!kgen.struct<(scalar<f32>)>) -> !kgen.scalar<f32>
      %18 = pop.load    %11 : !kgen.pointer<scalar<f32>>
      %19 = kgen.struct.create(%18) : !kgen.struct<(scalar<f32>)>
      %20 = pop.call_llvm_intrinsic  "llvm.nvvm.sqrt.approx.ftz.f", (%19) : (!kgen.struct<(scalar<f32>)>) -> !kgen.scalar<f32>
      %21 = pop.simd.insertelement %20, %simd[%index0] : !kgen.scalar<f32>
      %22 = pop.add %17, %21 : !kgen.scalar<f32>
      pop.store   %22, %12 : !kgen.pointer<scalar<f32>>
      hlcf.yield
    } else {
      hlcf.yield
    }
    kgen.return
  }
}