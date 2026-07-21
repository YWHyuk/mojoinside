kgen.func export @kernel_vadd_Pointer_Bool_Tr6A6AoA6A6AcB6A6AoA_b780efd92c13ab4e(%arg0: !kgen.pointer<none>, %arg1: !kgen.pointer<none>, %arg2: !kgen.pointer<none>, %arg3: !kgen.scalar<index>) attributes {LLVMMetadata = {kgen.offload.kernelid = 0 : index}} {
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
  %8 = pop.cmp lt(%7, %arg3) : <1, index>
  hlcf.if %8 {
    %9 = pop.pointer.bitcast %arg2 : !kgen.pointer<none> to !kgen.pointer<scalar<f32>>
    %10 = pop.cast_to_builtin %7 : !kgen.scalar<index> to index
    %11 = pop.offset %9[%10] : !kgen.pointer<scalar<f32>>
    %12 = pop.pointer.bitcast %arg0 : !kgen.pointer<none> to !kgen.pointer<scalar<f32>>
    %13 = pop.cast_to_builtin %7 : !kgen.scalar<index> to index
    %14 = pop.offset %12[%13] : !kgen.pointer<scalar<f32>>
    %15 = pop.pointer.bitcast %arg1 : !kgen.pointer<none> to !kgen.pointer<scalar<f32>>
    %16 = pop.cast_to_builtin %7 : !kgen.scalar<index> to index
    %17 = pop.offset %15[%16] : !kgen.pointer<scalar<f32>>
    %18 = pop.load    %14 : !kgen.pointer<scalar<f32>>
    %19 = pop.load    %17 : !kgen.pointer<scalar<f32>>
    %20 = pop.add %18, %19 : !kgen.scalar<f32>
    pop.store   %20, %11 : !kgen.pointer<scalar<f32>>
    pop.stack_alloc.lifetime.end()
    hlcf.yield
  } else {
    pop.stack_alloc.lifetime.end()
    hlcf.yield
  }
  kgen.return
}