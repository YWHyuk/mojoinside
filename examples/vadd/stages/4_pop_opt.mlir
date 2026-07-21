module attributes {M.target_info = #M.target<triple = "nvptx64-nvidia-cuda", arch = "sm_80", features = "+ptx81,+sm_80", data_layout = "e-p3:32:32-p4:32:32-p5:32:32-p6:32:32-p7:32:32-i64:64-i128:128-i256:256-v16:16-v32:32-n16:32:64", simd_bit_width = 128, index_bit_width = 64, tune_cpu = "sm_80">, kgen.env = #kgen.env<{__OPTIMIZATION_LEVEL = 3 : index, __SANITIZE_ADDRESS = 0 : index}>} {
  kgen.func export @va_vadd_UnsafePointer_Bool6A6AoA6A6AcB6A6AoA_0fb4dc9429cb2bc0(%arg0: !kgen.pointer<none>, %arg1: !kgen.pointer<none>, %arg2: !kgen.pointer<none>, %arg3: index) attributes {LLVMMetadata = {kgen.offload.kernelid = 0 : index}} {
    %struct = kgen.param.constant: struct<()> = <{  }>
    %0 = pop.pointer.bitcast %arg1 : !kgen.pointer<none> to !kgen.pointer<scalar<f32>>
    %1 = pop.pointer.bitcast %arg0 : !kgen.pointer<none> to !kgen.pointer<scalar<f32>>
    %2 = pop.pointer.bitcast %arg2 : !kgen.pointer<none> to !kgen.pointer<scalar<f32>>
    %3 = pop.call_llvm_intrinsic side_effecting<0> "llvm.nvvm.read.ptx.sreg.tid.x", (%struct) : (!kgen.struct<()>) -> !kgen.scalar<ui32>
    %4 = pop.cast %3 : !kgen.scalar<ui32> to !kgen.scalar<uindex>
    %5 = pop.call_llvm_intrinsic side_effecting<0> "llvm.nvvm.read.ptx.sreg.ctaid.x", (%struct) : (!kgen.struct<()>) -> !kgen.scalar<ui32>
    %6 = pop.cast %5 : !kgen.scalar<ui32> to !kgen.scalar<uindex>
    %7 = pop.call_llvm_intrinsic side_effecting<0> "llvm.nvvm.read.ptx.sreg.ntid.x", (%struct) : (!kgen.struct<()>) -> !kgen.scalar<si32>
    %8 = pop.cast %7 : !kgen.scalar<si32> to !kgen.scalar<uindex>
    %9 = pop.fma %6, %8, %4 {fastmathFlags = #pop<fmf contract>} : !kgen.scalar<uindex>
    %10 = pop.cast fast %9 : !kgen.scalar<uindex> to !kgen.scalar<index>
    %11 = pop.cast_to_builtin %10 : !kgen.scalar<index> to index
    %12 = pop.offset %0[%11] : !kgen.pointer<scalar<f32>>
    %13 = pop.offset %1[%11] : !kgen.pointer<scalar<f32>>
    %14 = pop.offset %2[%11] : !kgen.pointer<scalar<f32>>
    %15 = index.cmp slt(%11, %arg3)
    %16 = pop.cast_from_builtin %15 : i1 to !kgen.scalar<bool>
    hlcf.if %16 {
      %17 = pop.load %13 : !kgen.pointer<scalar<f32>>
      %18 = pop.load %12 : !kgen.pointer<scalar<f32>>
      %19 = pop.add %17, %18 : !kgen.scalar<f32>
      pop.store %19, %14 : !kgen.pointer<scalar<f32>>
      hlcf.yield
    } else {
      hlcf.yield
    }
    kgen.return
  }
}
