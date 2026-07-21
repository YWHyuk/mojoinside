kgen.func export @va_vadd_UnsafePointer_Bool6A6AoA6A6AcB6A6AoA_0fb4dc9429cb2bc0(%arg0: !kgen.pointer<none>, %arg1: !kgen.pointer<none>, %arg2: !kgen.pointer<none>, %arg3: index) attributes {LLVMMetadata = {kgen.offload.kernelid = 0 : index}} {
  %none = kgen.param.constant: none = <#kgen.none>
  pop.stack_alloc.lifetime.start()
  %struct = kgen.param.constant: struct<()> = <{  }>
  %0 = pop.call_llvm_intrinsic side_effecting<0> "llvm.nvvm.read.ptx.sreg.tid.x", (%struct) : (!kgen.struct<()>) -> !kgen.scalar<ui32>
  %1 = pop.cast %0 : !kgen.scalar<ui32> to !kgen.scalar<uindex>
  %2 = pop.call_llvm_intrinsic side_effecting<0> "llvm.nvvm.read.ptx.sreg.ctaid.x", (%struct) : (!kgen.struct<()>) -> !kgen.scalar<ui32>
  %3 = pop.cast %2 : !kgen.scalar<ui32> to !kgen.scalar<uindex>
  %4 = pop.call_llvm_intrinsic side_effecting<0> "llvm.nvvm.read.ptx.sreg.ntid.x", (%struct) : (!kgen.struct<()>) -> !kgen.scalar<si32>
  %5 = pop.cast %4 : !kgen.scalar<si32> to !kgen.scalar<uindex>
  %6 = pop.fma %3, %5, %1 {fastmathFlags = #pop<fmf contract>} : !kgen.scalar<uindex>
  %7 = pop.cast fast %6 : !kgen.scalar<uindex> to !kgen.scalar<index>
  %8 = pop.cast_to_builtin %7 : !kgen.scalar<index> to index
  pop.stack_alloc.lifetime.start()
  %9 = index.cmp slt(%8, %arg3)
  %10 = pop.cast_from_builtin %9 : i1 to !kgen.scalar<bool>
  hlcf.if %10 {
    %11 = pop.pointer.bitcast %arg2 : !kgen.pointer<none> to !kgen.pointer<scalar<f32>>
    %12 = pop.offset %11[%8] : !kgen.pointer<scalar<f32>>
    %13 = pop.pointer.bitcast %arg0 : !kgen.pointer<none> to !kgen.pointer<scalar<f32>>
    %14 = pop.offset %13[%8] : !kgen.pointer<scalar<f32>>
    %15 = pop.pointer.bitcast %arg1 : !kgen.pointer<none> to !kgen.pointer<scalar<f32>>
    %16 = pop.offset %15[%8] : !kgen.pointer<scalar<f32>>
    %17 = pop.load %14 : !kgen.pointer<scalar<f32>>
    %18 = pop.load %16 : !kgen.pointer<scalar<f32>>
    %19 = pop.add %17, %18 : !kgen.scalar<f32>
    pop.store %19, %12 : !kgen.pointer<scalar<f32>>
    pop.stack_alloc.lifetime.end()
    pop.stack_alloc.lifetime.end()
    hlcf.yield
  } else {
    pop.stack_alloc.lifetime.end()
    pop.stack_alloc.lifetime.end()
    hlcf.yield
  }
  kgen.return
}
