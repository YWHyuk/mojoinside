kgen.func export @kernel_transcend_Pointer_Bo6A6AoA6A6AcB6A6A_23303940e66d20e9(%arg0: !kgen.pointer<none>, %arg1: !kgen.pointer<none>, %arg2: !kgen.scalar<index>) attributes {LLVMMetadata = {kgen.offload.kernelid = 0 : index}} {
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
  hlcf.if %8 {
    %9 = pop.pointer.bitcast %arg1 : !kgen.pointer<none> to !kgen.pointer<scalar<f32>>
    %10 = pop.cast_to_builtin %7 : !kgen.scalar<index> to index
    %11 = pop.offset %9[%10] : !kgen.pointer<scalar<f32>>
    %12 = pop.pointer.bitcast %arg0 : !kgen.pointer<none> to !kgen.pointer<scalar<f32>>
    %13 = pop.cast_to_builtin %7 : !kgen.scalar<index> to index
    %14 = pop.offset %12[%13] : !kgen.pointer<scalar<f32>>
    %15 = pop.load    %14 : !kgen.pointer<scalar<f32>>
    %simd = kgen.param.constant: scalar<f32> = <"1.44269502">
    %16 = pop.mul %15, %simd : !kgen.scalar<f32>
    %17 = kgen.struct.create(%16) : !kgen.struct<(scalar<f32>)>
    %18 = pop.inline_asm   "ex2.approx.ftz.f32 $0, $1;", "=f,f", (%17) : (!kgen.struct<(scalar<f32>)>) -> !kgen.scalar<f32>
    %19 = pop.cast_to_builtin %7 : !kgen.scalar<index> to index
    %20 = pop.offset %12[%19] : !kgen.pointer<scalar<f32>>
    %21 = pop.load    %20 : !kgen.pointer<scalar<f32>>
    %simd_0 = kgen.param.constant: scalar<f32> = <"0">
    %index0 = kgen.param.constant = <0>
    %22 = kgen.struct.create(%21) : !kgen.struct<(scalar<f32>)>
    %23 = pop.call_llvm_intrinsic  "llvm.nvvm.sqrt.approx.ftz.f", (%22) : (!kgen.struct<(scalar<f32>)>) -> !kgen.scalar<f32>
    %24 = pop.simd.insertelement %23, %simd_0[%index0] : !kgen.scalar<f32>
    %25 = pop.add %18, %24 : !kgen.scalar<f32>
    pop.store   %25, %11 : !kgen.pointer<scalar<f32>>
    pop.stack_alloc.lifetime.end()
    hlcf.yield
  } else {
    pop.stack_alloc.lifetime.end()
    hlcf.yield
  }
  kgen.return
}