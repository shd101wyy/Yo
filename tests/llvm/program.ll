@.d0 = private constant [20 x i8] c"the sum \22overflows\22\00", align 1
@yo_test_count = external global i8
@.d2 = private constant [12 x i8] c"%d|%.2f|%%\0A\00", align 1
declare void @yo_test_panic(ptr, i32) nounwind noreturn cold
define i64 @yo_sum(ptr %v0, i64 %v1) nounwind {
b0:
  %v2 = alloca [8 x i8], align 8
  %v3 = alloca [8 x i8], align 8
  store i64 0, ptr %v2, align 8
  store i64 0, ptr %v3, align 8
  br label %b1
b1:
  %v4 = load i64, ptr %v3, align 8
  %v5 = icmp slt i64 %v4, %v1
  br i1 %v5, label %b2, label %b5
b2:
  %v6 = mul i64 %v4, 8
  %v7 = getelementptr i8, ptr %v0, i64 %v6
  %v8 = load i64, ptr %v7, align 8
  %v9 = load i64, ptr %v2, align 8
  %v10 = call { i64, i1 } @llvm.sadd.with.overflow.i64(i64 %v9, i64 %v8)
  %v11 = extractvalue { i64, i1 } %v10, 0
  %v12 = extractvalue { i64, i1 } %v10, 1
  br i1 %v12, label %b4, label %b3
b3:
  store i64 %v11, ptr %v2, align 8
  %v13 = add i64 %v4, 1
  store i64 %v13, ptr %v3, align 8
  br label %b1
b4:
  call void @yo_test_panic(ptr @.d0, i32 42)
  unreachable
b5:
  %v14 = load i64, ptr %v2, align 8
  ret i64 %v14
}
define void @yo_make(ptr sret([24 x i8]) align 8 %v0, i64 %v1, i8 signext %v2) nounwind {
b0:
  %v3 = alloca [24 x i8], align 8
  call void @llvm.memset.p0.i64(ptr align 8 %v3, i8 0, i64 24, i1 false)
  %v4 = sext i8 %v2 to i32
  store i64 %v1, ptr %v3, align 8
  %v5 = getelementptr i8, ptr %v3, i64 8
  store i32 %v4, ptr %v5, align 4
  %v6 = sext i32 %v4 to i64
  %v7 = add i64 %v1, %v6
  %v8 = getelementptr i8, ptr %v3, i64 16
  store i64 %v7, ptr %v8, align 8
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %v0, ptr align 8 %v3, i64 24, i1 false)
  ret void
}
define i32 @yo_classify(i32 %v0) nounwind {
b0:
  switch i32 %v0, label %b4 [
    i32 7, label %b1
    i32 -1, label %b2
    i32 99, label %b3
  ]
b1:
  ret i32 1
b2:
  ret i32 2
b3:
  call void @llvm.trap()
  unreachable
b4:
  ret i32 0
}
define void @yo_ops_i32(i32 %v0, i32 %v1, ptr %v2) nounwind {
b0:
  %v3 = add i32 %v0, %v1
  %v4 = sub i32 %v0, %v1
  %v5 = mul i32 %v0, %v1
  %v6 = udiv i32 %v0, %v1
  %v7 = sdiv i32 %v0, %v1
  %v8 = urem i32 %v0, %v1
  %v9 = srem i32 %v0, %v1
  %v10 = shl i32 %v0, %v1
  %v11 = lshr i32 %v0, %v1
  %v12 = ashr i32 %v0, %v1
  %v13 = and i32 %v0, %v1
  %v14 = or i32 %v0, %v1
  %v15 = xor i32 %v0, %v1
  %v16 = sub i32 0, %v0
  %v17 = xor i32 %v0, -1
  %v18 = icmp eq i32 %v0, %v1
  %v19 = zext i1 %v18 to i32
  %v20 = icmp ne i32 %v0, %v1
  %v21 = zext i1 %v20 to i32
  %v22 = icmp ult i32 %v0, %v1
  %v23 = zext i1 %v22 to i32
  %v24 = icmp ule i32 %v0, %v1
  %v25 = zext i1 %v24 to i32
  %v26 = icmp ugt i32 %v0, %v1
  %v27 = zext i1 %v26 to i32
  %v28 = icmp uge i32 %v0, %v1
  %v29 = zext i1 %v28 to i32
  %v30 = icmp slt i32 %v0, %v1
  %v31 = zext i1 %v30 to i32
  %v32 = icmp sle i32 %v0, %v1
  %v33 = zext i1 %v32 to i32
  %v34 = icmp sgt i32 %v0, %v1
  %v35 = zext i1 %v34 to i32
  %v36 = icmp sge i32 %v0, %v1
  %v37 = zext i1 %v36 to i32
  %v38 = call { i32, i1 } @llvm.sadd.with.overflow.i32(i32 %v0, i32 %v1)
  %v39 = extractvalue { i32, i1 } %v38, 0
  %v40 = extractvalue { i32, i1 } %v38, 1
  %v41 = zext i1 %v40 to i32
  %v42 = call { i32, i1 } @llvm.uadd.with.overflow.i32(i32 %v0, i32 %v1)
  %v43 = extractvalue { i32, i1 } %v42, 0
  %v44 = extractvalue { i32, i1 } %v42, 1
  %v45 = xor i1 %v44, true
  %v46 = zext i1 %v45 to i32
  %v47 = call { i32, i1 } @llvm.ssub.with.overflow.i32(i32 %v0, i32 %v1)
  %v48 = extractvalue { i32, i1 } %v47, 0
  %v49 = extractvalue { i32, i1 } %v47, 1
  %v50 = zext i1 %v49 to i32
  %v51 = call { i32, i1 } @llvm.usub.with.overflow.i32(i32 %v0, i32 %v1)
  %v52 = extractvalue { i32, i1 } %v51, 0
  %v53 = extractvalue { i32, i1 } %v51, 1
  %v54 = xor i1 %v53, true
  %v55 = zext i1 %v54 to i32
  %v56 = call { i32, i1 } @llvm.smul.with.overflow.i32(i32 %v0, i32 %v1)
  %v57 = extractvalue { i32, i1 } %v56, 0
  %v58 = extractvalue { i32, i1 } %v56, 1
  %v59 = zext i1 %v58 to i32
  %v60 = call { i32, i1 } @llvm.umul.with.overflow.i32(i32 %v0, i32 %v1)
  %v61 = extractvalue { i32, i1 } %v60, 0
  %v62 = extractvalue { i32, i1 } %v60, 1
  %v63 = xor i1 %v62, true
  %v64 = zext i1 %v63 to i32
  store i32 %v3, ptr %v2, align 4
  %v65 = getelementptr i8, ptr %v2, i64 4
  store i32 %v4, ptr %v65, align 4
  %v66 = getelementptr i8, ptr %v2, i64 8
  store i32 %v5, ptr %v66, align 4
  %v67 = getelementptr i8, ptr %v2, i64 12
  store i32 %v6, ptr %v67, align 4
  %v68 = getelementptr i8, ptr %v2, i64 16
  store i32 %v7, ptr %v68, align 4
  %v69 = getelementptr i8, ptr %v2, i64 20
  store i32 %v8, ptr %v69, align 4
  %v70 = getelementptr i8, ptr %v2, i64 24
  store i32 %v9, ptr %v70, align 4
  %v71 = getelementptr i8, ptr %v2, i64 28
  store i32 %v10, ptr %v71, align 4
  %v72 = getelementptr i8, ptr %v2, i64 32
  store i32 %v11, ptr %v72, align 4
  %v73 = getelementptr i8, ptr %v2, i64 36
  store i32 %v12, ptr %v73, align 4
  %v74 = getelementptr i8, ptr %v2, i64 40
  store i32 %v13, ptr %v74, align 4
  %v75 = getelementptr i8, ptr %v2, i64 44
  store i32 %v14, ptr %v75, align 4
  %v76 = getelementptr i8, ptr %v2, i64 48
  store i32 %v15, ptr %v76, align 4
  %v77 = getelementptr i8, ptr %v2, i64 52
  store i32 %v16, ptr %v77, align 4
  %v78 = getelementptr i8, ptr %v2, i64 56
  store i32 %v17, ptr %v78, align 4
  %v79 = getelementptr i8, ptr %v2, i64 60
  store i32 %v19, ptr %v79, align 4
  %v80 = getelementptr i8, ptr %v2, i64 64
  store i32 %v21, ptr %v80, align 4
  %v81 = getelementptr i8, ptr %v2, i64 68
  store i32 %v23, ptr %v81, align 4
  %v82 = getelementptr i8, ptr %v2, i64 72
  store i32 %v25, ptr %v82, align 4
  %v83 = getelementptr i8, ptr %v2, i64 76
  store i32 %v27, ptr %v83, align 4
  %v84 = getelementptr i8, ptr %v2, i64 80
  store i32 %v29, ptr %v84, align 4
  %v85 = getelementptr i8, ptr %v2, i64 84
  store i32 %v31, ptr %v85, align 4
  %v86 = getelementptr i8, ptr %v2, i64 88
  store i32 %v33, ptr %v86, align 4
  %v87 = getelementptr i8, ptr %v2, i64 92
  store i32 %v35, ptr %v87, align 4
  %v88 = getelementptr i8, ptr %v2, i64 96
  store i32 %v37, ptr %v88, align 4
  %v89 = getelementptr i8, ptr %v2, i64 100
  store i32 %v41, ptr %v89, align 4
  %v90 = getelementptr i8, ptr %v2, i64 104
  store i32 %v46, ptr %v90, align 4
  %v91 = getelementptr i8, ptr %v2, i64 108
  store i32 %v50, ptr %v91, align 4
  %v92 = getelementptr i8, ptr %v2, i64 112
  store i32 %v55, ptr %v92, align 4
  %v93 = getelementptr i8, ptr %v2, i64 116
  store i32 %v59, ptr %v93, align 4
  %v94 = getelementptr i8, ptr %v2, i64 120
  store i32 %v64, ptr %v94, align 4
  ret void
}
define void @yo_ops_f64(double %v0, double %v1, ptr %v2) nounwind {
b0:
  %v3 = fadd double %v0, %v1
  %v4 = fsub double %v0, %v1
  %v5 = fmul double %v0, %v1
  %v6 = fdiv double %v0, %v1
  %v7 = frem double %v0, %v1
  %v8 = fneg double %v0
  %v9 = fcmp oeq double %v0, %v1
  %v10 = uitofp i1 %v9 to double
  %v11 = fcmp une double %v0, %v1
  %v12 = uitofp i1 %v11 to double
  %v13 = fcmp olt double %v0, %v1
  %v14 = uitofp i1 %v13 to double
  %v15 = fcmp ole double %v0, %v1
  %v16 = uitofp i1 %v15 to double
  %v17 = fcmp ogt double %v0, %v1
  %v18 = uitofp i1 %v17 to double
  %v19 = fcmp oge double %v0, %v1
  %v20 = uitofp i1 %v19 to double
  %v21 = fptrunc double %v0 to float
  %v22 = fpext float %v21 to double
  %v23 = fpext float 0x3FB99999A0000000 to double
  store double %v3, ptr %v2, align 8
  %v24 = getelementptr i8, ptr %v2, i64 8
  store double %v4, ptr %v24, align 8
  %v25 = getelementptr i8, ptr %v2, i64 16
  store double %v5, ptr %v25, align 8
  %v26 = getelementptr i8, ptr %v2, i64 24
  store double %v6, ptr %v26, align 8
  %v27 = getelementptr i8, ptr %v2, i64 32
  store double %v7, ptr %v27, align 8
  %v28 = getelementptr i8, ptr %v2, i64 40
  store double %v8, ptr %v28, align 8
  %v29 = getelementptr i8, ptr %v2, i64 48
  store double %v10, ptr %v29, align 8
  %v30 = getelementptr i8, ptr %v2, i64 56
  store double %v12, ptr %v30, align 8
  %v31 = getelementptr i8, ptr %v2, i64 64
  store double %v14, ptr %v31, align 8
  %v32 = getelementptr i8, ptr %v2, i64 72
  store double %v16, ptr %v32, align 8
  %v33 = getelementptr i8, ptr %v2, i64 80
  store double %v18, ptr %v33, align 8
  %v34 = getelementptr i8, ptr %v2, i64 88
  store double %v20, ptr %v34, align 8
  %v35 = getelementptr i8, ptr %v2, i64 96
  store double %v22, ptr %v35, align 8
  %v36 = getelementptr i8, ptr %v2, i64 104
  store double %v23, ptr %v36, align 8
  %v37 = getelementptr i8, ptr %v2, i64 112
  store double 0x3FB999999999999A, ptr %v37, align 8
  %v38 = getelementptr i8, ptr %v2, i64 120
  store double 0x8000000000000000, ptr %v38, align 8
  %v39 = getelementptr i8, ptr %v2, i64 128
  store double 0x0000000000000001, ptr %v39, align 8
  %v40 = getelementptr i8, ptr %v2, i64 136
  store double 0x000012688B70E62B, ptr %v40, align 8
  %v41 = getelementptr i8, ptr %v2, i64 144
  store double 0x7FF0000000000000, ptr %v41, align 8
  %v42 = getelementptr i8, ptr %v2, i64 152
  store double 0x7FEFFFFFFFFFFFFF, ptr %v42, align 8
  ret void
}
define i32 @yo_to_i32(double %v0) nounwind {
b0:
  %v1 = call i32 @llvm.fptosi.sat.i32.f64(double %v0)
  ret i32 %v1
}
define i32 @yo_to_u32(float %v0) nounwind {
b0:
  %v1 = call i32 @llvm.fptoui.sat.i32.f32(float %v0)
  ret i32 %v1
}
define double @yo_from_i64(i64 %v0) nounwind {
b0:
  %v1 = sitofp i64 %v0 to double
  ret double %v1
}
define i64 @yo_mul_high(i64 %v0, i64 %v1) nounwind {
b0:
  %v2 = zext i64 %v0 to i128
  %v3 = zext i64 %v1 to i128
  %v4 = mul i128 %v2, %v3
  %v5 = lshr i128 %v4, 64
  %v6 = add i128 %v5, -1
  %v7 = trunc i128 %v6 to i64
  ret i64 %v7
}
define ptr @yo_next_byte(ptr %v0) nounwind {
b0:
  %v1 = icmp eq ptr %v0, null
  br i1 %v1, label %b1, label %b2
b1:
  ret ptr null
b2:
  %v2 = ptrtoint ptr %v0 to i64
  %v3 = add i64 %v2, 1
  %v4 = inttoptr i64 %v3 to ptr
  ret ptr %v4
}
define zeroext i1 @yo_less(i16 signext %v0, i16 signext %v1) nounwind {
b0:
  %v2 = icmp slt i16 %v0, %v1
  ret i1 %v2
}
define i64 @yo_apply(ptr %v0, i64 %v1) nounwind {
b0:
  %v2 = call i64 %v0(i64 %v1)
  %v3 = call i64 %v0(i64 %v2)
  %v4 = load i32, ptr @yo_test_count, align 4
  %v5 = add i32 %v4, 2
  store i32 %v5, ptr @yo_test_count, align 4
  ret i64 %v3
}
define ptr @yo_less_address() nounwind {
b0:
  ret ptr @yo_less
}
declare i32 @yo_test_print(ptr, i64, ptr, ...) nounwind
define i32 @yo_print(ptr %v0, i64 %v1, i32 %v2, double %v3) nounwind {
b0:
  %v4 = call i32 (ptr, i64, ptr, ...) @yo_test_print(ptr %v0, i64 %v1, ptr @.d2, i32 %v2, double %v3)
  ret i32 %v4
}
define i64 @yo_total(ptr byval([24 x i8]) align 8 %v0) nounwind {
b0:
  %v1 = load i64, ptr %v0, align 8
  %v2 = getelementptr i8, ptr %v0, i64 16
  %v3 = load i64, ptr %v2, align 8
  %v4 = add i64 %v1, %v3
  ret i64 %v4
}
declare { i64, i32 } @yo_test_pair(i64) nounwind
define { i64, i32 } @yo_pair(i64 %v0) nounwind {
b0:
  %v4 = alloca [16 x i8], align 8
  %v1 = call { i64, i32 } @yo_test_pair(i64 %v0)
  %v2 = extractvalue { i64, i32 } %v1, 0
  %v3 = extractvalue { i64, i32 } %v1, 1
  %v5 = sub i64 0, %v2
  store i64 %v5, ptr %v4, align 8
  %v6 = getelementptr i8, ptr %v4, i64 8
  store i32 %v3, ptr %v6, align 4
  %v7 = load { i64, i32 }, ptr %v4, align 8
  ret { i64, i32 } %v7
}
define <2 x float> @yo_swap_floats(<2 x float> %v0) nounwind {
b0:
  %v1 = alloca [8 x i8], align 4
  store <2 x float> %v0, ptr %v1, align 4
  %v2 = load float, ptr %v1, align 4
  %v3 = getelementptr i8, ptr %v1, i64 4
  %v4 = load float, ptr %v3, align 4
  store float %v4, ptr %v1, align 4
  store float %v2, ptr %v3, align 4
  %v5 = load <2 x float>, ptr %v1, align 4
  ret <2 x float> %v5
}
declare { i64, i1 } @llvm.sadd.with.overflow.i64(i64, i64)
declare void @llvm.memset.p0.i64(ptr, i8, i64, i1)
declare void @llvm.memcpy.p0.p0.i64(ptr, ptr, i64, i1)
declare void @llvm.trap()
declare { i32, i1 } @llvm.sadd.with.overflow.i32(i32, i32)
declare { i32, i1 } @llvm.uadd.with.overflow.i32(i32, i32)
declare { i32, i1 } @llvm.ssub.with.overflow.i32(i32, i32)
declare { i32, i1 } @llvm.usub.with.overflow.i32(i32, i32)
declare { i32, i1 } @llvm.smul.with.overflow.i32(i32, i32)
declare { i32, i1 } @llvm.umul.with.overflow.i32(i32, i32)
declare i32 @llvm.fptosi.sat.i32.f64(double)
declare i32 @llvm.fptoui.sat.i32.f32(float)
