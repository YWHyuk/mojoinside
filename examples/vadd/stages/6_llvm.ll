define dso_local ptx_kernel void @va_llvm_vadd_UnsafePointer6A6AoA6A6AcB6A6A_3f46300b12b2e6f1(ptr noundef %0, ptr noundef %1, ptr noundef %2, i64 noundef %3) #0 {
  %5 = call i32 @llvm.nvvm.read.ptx.sreg.tid.x()
  %6 = zext i32 %5 to i64
  %7 = call i32 @llvm.nvvm.read.ptx.sreg.ctaid.x()
  %8 = zext i32 %7 to i64
  %9 = call i32 @llvm.nvvm.read.ptx.sreg.ntid.x()
  %10 = sext i32 %9 to i64
  %11 = mul i64 %8, %10
  %12 = add i64 %11, %6
  %13 = getelementptr inbounds float, ptr %1, i64 %12
  %14 = getelementptr inbounds float, ptr %0, i64 %12
  %15 = getelementptr inbounds float, ptr %2, i64 %12
  %16 = icmp slt i64 %12, %3
  br i1 %16, label %17, label %21

17:                                               ; preds = %4
  %18 = load float, ptr %14, align 4
  %19 = load float, ptr %13, align 4
  %20 = fadd contract float %18, %19
  store float %20, ptr %15, align 4
  br label %22

21:                                               ; preds = %4
  br label %22

22:                                               ; preds = %17, %21
  ret void
}
