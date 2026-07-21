  kgen.func export @kernel_vadd_Pointer_Bool_Tr6A6AoA6A6AcB6A6AoA_b780efd92c13ab4e(%arg0: !kgen.pointer<none>, %arg1: !kgen.pointer<none>, %arg2: !kgen.pointer<none>, %arg3: !kgen.scalar<index>) attributes {LLVMMetadata = {kgen.offload.kernelid = 0 : index}} {
    %struct = kgen.param.constant: struct<()> = <{  }>
    %0 = pop.pointer.bitcast %arg1 : !kgen.pointer<none> to !kgen.pointer<scalar<f32>>
    %1 = pop.pointer.bitcast %arg0 : !kgen.pointer<none> to !kgen.pointer<scalar<f32>>
    %2 = pop.pointer.bitcast %arg2 : !kgen.pointer<none> to !kgen.pointer<scalar<f32>>
    %3 = pop.call_llvm_intrinsic  "llvm.nvvm.read.ptx.sreg.tid.x", (%struct) : (!kgen.struct<()>) -> !kgen.scalar<ui32>
    %4 = pop.cast fast %3 : !kgen.scalar<ui32> to !kgen.scalar<index>
    %5 = pop.call_llvm_intrinsic  "llvm.nvvm.read.ptx.sreg.ctaid.x", (%struct) : (!kgen.struct<()>) -> !kgen.scalar<ui32>
    %6 = pop.cast fast %5 : !kgen.scalar<ui32> to !kgen.scalar<index>
    %7 = pop.call_llvm_intrinsic  "llvm.nvvm.read.ptx.sreg.ntid.x", (%struct) : (!kgen.struct<()>) -> !kgen.scalar<si32>
    %8 = pop.cast fast %7 : !kgen.scalar<si32> to !kgen.scalar<index>
    %9 = pop.mul %6, %8 : !kgen.scalar<index>
    %10 = pop.add %9, %4 : !kgen.scalar<index>
    %11 = pop.cast_to_builtin %10 : !kgen.scalar<index> to index
    %12 = pop.offset %0[%11] : !kgen.pointer<scalar<f32>>
    %13 = pop.offset %1[%11] : !kgen.pointer<scalar<f32>>
    %14 = pop.offset %2[%11] : !kgen.pointer<scalar<f32>>
    %15 = pop.cmp lt(%10, %arg3) : <1, index>
    hlcf.if %15 {
      %16 = pop.load    %13 : !kgen.pointer<scalar<f32>>
      %17 = pop.load    %12 : !kgen.pointer<scalar<f32>>
      %18 = pop.add %16, %17 : !kgen.scalar<f32>
      pop.store   %18, %14 : !kgen.pointer<scalar<f32>>
      hlcf.yield
    } else {
      hlcf.yield
    }
    kgen.return
  }