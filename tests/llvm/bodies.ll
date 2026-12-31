; x86_64-unknown-linux-gnu
@.d0 = private constant [26 x i8] c"integer addition overflow\00", align 1
@.d1 = private constant [10 x i8] c"bodies.yo\00", align 1
@.d2 = private constant [6 x i8] c"a\22\5C0b\00", align 1
@.d3 = private global [12 x i8] c"\FF\FF\FF\FF\02\00\00\00\FF\FF\FF\7F", align 4
@.d4 = private global [4 x i8] c"\07\00\00\00", align 4
@.d5 = private global <{ [8 x i8], ptr, [8 x i8], ptr, [8 x i8], ptr, ptr, [32 x i8] }> <{ [8 x i8] c"\FF\00\00\00\00\00\00\00", ptr @.d2, [8 x i8] c"\05\00\00\00\00\00\00\00", ptr @.d3, [8 x i8] c"\03\00\00\00\00\00\00\00", ptr @.d4, ptr @.d4, [32 x i8] c"\00\00\00\00\00\00\00\00\00\00\00?\00\00\00\00\FF\FF\FF\FF\00\00\00\00\00\00\01\00\00\00\00\00" }>, align 8
@.d6 = private global [104 x i8] c"\01\00\00\00\00\00\00\00\09\00\00\00\00\00\00\00\0A\00\00\00\00\00\00\00\01\00\0A\00\00\00\C0?\09\00\00\00\00\00\00\00\0A\00\00\00\00\00\00\00\01\00\0A\00\00\00\C0?\09\00\00\00\00\00\00\00\14\00\00\00\00\00\00\00\01\00\14\00\00\00\C0?\09\00\00\00\00\00\00\00\1E\00\00\00\00\00\00\00\01\00\1E\00\00\00\C0?", align 8
@.d7 = private constant <{ ptr, ptr, [8 x i8] }> <{ ptr getelementptr (i8, ptr @.d6, i64 74), ptr getelementptr (i8, ptr @.d6, i64 32), [8 x i8] c"\03\00\00\00\00\00\00\00" }>, align 8
define i32 @checked_add(i32 %v0, i32 %v1) nounwind {
b0:
  %v2 = alloca [4 x i8], align 4
  %v3 = alloca [4 x i8], align 4
  %v10 = alloca [1 x i8], align 1
  %v17 = alloca [4 x i8], align 4
  store i32 %v0, ptr %v2, align 4
  store i32 %v1, ptr %v3, align 4
  %v4 = load i32, ptr %v2, align 4
  %v5 = load i32, ptr %v3, align 4
  %v6 = call { i32, i1 } @llvm.sadd.with.overflow.i32(i32 %v4, i32 %v5)
  %v7 = extractvalue { i32, i1 } %v6, 0
  %v8 = extractvalue { i32, i1 } %v6, 1
  %v9 = xor i1 %v8, true
  %v11 = zext i1 %v9 to i8
  store i8 %v11, ptr %v10, align 1
  %v12 = load i8, ptr %v10, align 1
  %v13 = trunc i8 %v12 to i1
  br i1 %v13, label %b1, label %b2
b2:
  call void @__yo_ll_check_failed(ptr @.d0, i64 25, ptr @.d1, i64 9, i32 41, i32 7, i32 0, i64 0, i64 0)
  unreachable
b1:
  %v14 = load i32, ptr %v2, align 4
  %v15 = load i32, ptr %v3, align 4
  %v16 = add i32 %v14, %v15
  store i32 %v16, ptr %v17, align 4
  %v18 = load i32, ptr %v17, align 4
  ret i32 %v18
}
declare void @__yo_ll_check_failed(ptr, i64, ptr, i64, i32, i32, i32, i64, i64) nounwind noreturn cold
define i32 @color_number(i32 %v0) nounwind {
b0:
  %v1 = alloca [4 x i8], align 4
  %v3 = alloca [8 x i8], align 8
  %v5 = alloca [8 x i8], align 8
  %v7 = alloca [4 x i8], align 4
  store i32 %v0, ptr %v1, align 4
  %v2 = load i32, ptr %v1, align 4
  switch i32 %v2, label %b6 [
    i32 7, label %b7
    i32 -1, label %b8
    i32 3, label %b9
  ]
b7:
  store i64 0, ptr %v3, align 8
  br label %b5
b8:
  store i64 1, ptr %v3, align 8
  br label %b5
b9:
  store i64 2, ptr %v3, align 8
  br label %b5
b6:
  call void @llvm.trap()
  unreachable
b5:
  %v4 = load i64, ptr %v3, align 8
  store i64 %v4, ptr %v5, align 8
  %v6 = load i64, ptr %v5, align 8
  switch i64 %v6, label %b10 [
    i64 0, label %b1
    i64 1, label %b2
    i64 2, label %b3
  ]
b10:
  call void @llvm.trap()
  unreachable
b1:
  store i32 10, ptr %v7, align 4
  br label %b4
b2:
  store i32 20, ptr %v7, align 4
  br label %b4
b3:
  store i32 30, ptr %v7, align 4
  br label %b4
b4:
  %v8 = load i32, ptr %v7, align 4
  ret i32 %v8
}
define i64 @slice_at(ptr %v0, i64 %v1) nounwind {
b0:
  %v2 = alloca [8 x i8], align 8
  %v3 = alloca [8 x i8], align 8
  %v13 = alloca [8 x i8], align 8
  store ptr %v0, ptr %v2, align 8
  store i64 %v1, ptr %v3, align 8
  %v4 = load ptr, ptr %v2, align 8
  %v5 = load ptr, ptr %v4, align 8
  %v6 = getelementptr i8, ptr %v4, i64 8
  %v7 = load i64, ptr %v6, align 8
  %v8 = load i64, ptr %v3, align 8
  %v9 = mul i64 %v8, 24
  %v10 = getelementptr i8, ptr %v5, i64 %v9
  %v11 = getelementptr i8, ptr %v10, i64 8
  %v12 = load i64, ptr %v11, align 8
  store i64 %v12, ptr %v13, align 8
  %v14 = load i64, ptr %v13, align 8
  ret i64 %v14
}
define void @known_all(ptr %v0) nounwind {
b0:
  %v1 = alloca [8 x i8], align 8
  %v2 = alloca [8 x i8], align 8
  %v5 = alloca [0 x i8], align 1
  store ptr %v0, ptr %v1, align 8
  store ptr @.d5, ptr %v2, align 8
  %v3 = load ptr, ptr %v2, align 8
  %v4 = load ptr, ptr %v1, align 8
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %v4, ptr align 8 %v3, i64 88, i1 false)
  ret void
}
define void @known_inside(ptr %v0) nounwind {
b0:
  %v1 = alloca [8 x i8], align 8
  %v3 = alloca [0 x i8], align 1
  store ptr %v0, ptr %v1, align 8
  %v2 = load ptr, ptr %v1, align 8
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %v2, ptr align 8 @.d7, i64 24, i1 false)
  ret void
}
define signext i8 @narrow(i64 %v0) nounwind {
b0:
  %v1 = alloca [8 x i8], align 8
  %v4 = alloca [1 x i8], align 1
  store i64 %v0, ptr %v1, align 8
  %v2 = load i64, ptr %v1, align 8
  %v3 = trunc i64 %v2 to i8
  store i8 %v3, ptr %v4, align 1
  %v5 = load i8, ptr %v4, align 1
  ret i8 %v5
}
define void @whole(ptr sret([24 x i8]) align 8 %v0, ptr byval([24 x i8]) align 8 %v1, i8 zeroext %v2, ptr %v3, i64 %v4) nounwind {
b0:
  %v5 = alloca [0 x i8], align 1
  %v6 = alloca [16 x i8], align 8
  store ptr %v3, ptr %v6, align 8
  %v7 = getelementptr i8, ptr %v6, i64 8
  store i64 %v4, ptr %v7, align 8
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %v0, ptr align 8 %v1, i64 24, i1 false)
  ret void
}
declare { i32, i1 } @llvm.sadd.with.overflow.i32(i32, i32)
declare void @llvm.trap()
declare void @llvm.memcpy.p0.p0.i64(ptr, ptr, i64, i1)
; wasm32-wasip1
@.d0 = private constant [26 x i8] c"integer addition overflow\00", align 1
@.d1 = private constant [10 x i8] c"bodies.yo\00", align 1
@.d2 = private constant [6 x i8] c"a\22\5C0b\00", align 1
@.d3 = private global [12 x i8] c"\FF\FF\FF\FF\02\00\00\00\FF\FF\FF\7F", align 4
@.d4 = private global [4 x i8] c"\07\00\00\00", align 4
@.d5 = private global <{ [4 x i8], ptr, [4 x i8], ptr, [4 x i8], ptr, ptr, [28 x i8] }> <{ [4 x i8] c"\FF\00\00\00", ptr @.d2, [4 x i8] c"\05\00\00\00", ptr @.d3, [4 x i8] c"\03\00\00\00", ptr @.d4, ptr @.d4, [28 x i8] c"\00\00\00\00\00\00\00?\00\00\00\00\FF\FF\FF\FF\00\00\00\00\00\00\01\00\00\00\00\00" }>, align 8
@.d6 = private global [104 x i8] c"\01\00\00\00\00\00\00\00\09\00\00\00\00\00\00\00\0A\00\00\00\00\00\00\00\01\00\0A\00\00\00\C0?\09\00\00\00\00\00\00\00\0A\00\00\00\00\00\00\00\01\00\0A\00\00\00\C0?\09\00\00\00\00\00\00\00\14\00\00\00\00\00\00\00\01\00\14\00\00\00\C0?\09\00\00\00\00\00\00\00\1E\00\00\00\00\00\00\00\01\00\1E\00\00\00\C0?", align 8
@.d7 = private constant <{ ptr, ptr, [4 x i8] }> <{ ptr getelementptr (i8, ptr @.d6, i64 74), ptr getelementptr (i8, ptr @.d6, i64 32), [4 x i8] c"\03\00\00\00" }>, align 4
define i32 @checked_add(i32 %v0, i32 %v1) nounwind {
b0:
  %v2 = alloca [4 x i8], align 4
  %v3 = alloca [4 x i8], align 4
  %v10 = alloca [1 x i8], align 1
  %v17 = alloca [4 x i8], align 4
  store i32 %v0, ptr %v2, align 4
  store i32 %v1, ptr %v3, align 4
  %v4 = load i32, ptr %v2, align 4
  %v5 = load i32, ptr %v3, align 4
  %v6 = call { i32, i1 } @llvm.sadd.with.overflow.i32(i32 %v4, i32 %v5)
  %v7 = extractvalue { i32, i1 } %v6, 0
  %v8 = extractvalue { i32, i1 } %v6, 1
  %v9 = xor i1 %v8, true
  %v11 = zext i1 %v9 to i8
  store i8 %v11, ptr %v10, align 1
  %v12 = load i8, ptr %v10, align 1
  %v13 = trunc i8 %v12 to i1
  br i1 %v13, label %b1, label %b2
b2:
  call void @__yo_ll_check_failed(ptr @.d0, i32 25, ptr @.d1, i32 9, i32 41, i32 7, i32 0, i64 0, i64 0)
  unreachable
b1:
  %v14 = load i32, ptr %v2, align 4
  %v15 = load i32, ptr %v3, align 4
  %v16 = add i32 %v14, %v15
  store i32 %v16, ptr %v17, align 4
  %v18 = load i32, ptr %v17, align 4
  ret i32 %v18
}
declare void @__yo_ll_check_failed(ptr, i32, ptr, i32, i32, i32, i32, i64, i64) nounwind noreturn cold
define i32 @color_number(i32 %v0) nounwind {
b0:
  %v1 = alloca [4 x i8], align 4
  %v3 = alloca [4 x i8], align 4
  %v5 = alloca [4 x i8], align 4
  %v7 = alloca [4 x i8], align 4
  store i32 %v0, ptr %v1, align 4
  %v2 = load i32, ptr %v1, align 4
  switch i32 %v2, label %b6 [
    i32 7, label %b7
    i32 -1, label %b8
    i32 3, label %b9
  ]
b7:
  store i32 0, ptr %v3, align 4
  br label %b5
b8:
  store i32 1, ptr %v3, align 4
  br label %b5
b9:
  store i32 2, ptr %v3, align 4
  br label %b5
b6:
  call void @llvm.trap()
  unreachable
b5:
  %v4 = load i32, ptr %v3, align 4
  store i32 %v4, ptr %v5, align 4
  %v6 = load i32, ptr %v5, align 4
  switch i32 %v6, label %b10 [
    i32 0, label %b1
    i32 1, label %b2
    i32 2, label %b3
  ]
b10:
  call void @llvm.trap()
  unreachable
b1:
  store i32 10, ptr %v7, align 4
  br label %b4
b2:
  store i32 20, ptr %v7, align 4
  br label %b4
b3:
  store i32 30, ptr %v7, align 4
  br label %b4
b4:
  %v8 = load i32, ptr %v7, align 4
  ret i32 %v8
}
define i64 @slice_at(ptr %v0, i32 %v1) nounwind {
b0:
  %v2 = alloca [4 x i8], align 4
  %v3 = alloca [4 x i8], align 4
  %v13 = alloca [8 x i8], align 8
  store ptr %v0, ptr %v2, align 4
  store i32 %v1, ptr %v3, align 4
  %v4 = load ptr, ptr %v2, align 4
  %v5 = load ptr, ptr %v4, align 4
  %v6 = getelementptr i8, ptr %v4, i64 4
  %v7 = load i32, ptr %v6, align 4
  %v8 = load i32, ptr %v3, align 4
  %v9 = mul i32 %v8, 24
  %v10 = getelementptr i8, ptr %v5, i32 %v9
  %v11 = getelementptr i8, ptr %v10, i64 8
  %v12 = load i64, ptr %v11, align 8
  store i64 %v12, ptr %v13, align 8
  %v14 = load i64, ptr %v13, align 8
  ret i64 %v14
}
define void @known_all(ptr %v0) nounwind {
b0:
  %v1 = alloca [4 x i8], align 4
  %v2 = alloca [4 x i8], align 4
  %v5 = alloca [0 x i8], align 1
  store ptr %v0, ptr %v1, align 4
  store ptr @.d5, ptr %v2, align 4
  %v3 = load ptr, ptr %v2, align 4
  %v4 = load ptr, ptr %v1, align 4
  call void @llvm.memcpy.p0.p0.i32(ptr align 8 %v4, ptr align 8 %v3, i32 56, i1 false)
  ret void
}
define void @known_inside(ptr %v0) nounwind {
b0:
  %v1 = alloca [4 x i8], align 4
  %v3 = alloca [0 x i8], align 1
  store ptr %v0, ptr %v1, align 4
  %v2 = load ptr, ptr %v1, align 4
  call void @llvm.memcpy.p0.p0.i32(ptr align 4 %v2, ptr align 4 @.d7, i32 12, i1 false)
  ret void
}
define signext i8 @narrow(i64 %v0) nounwind {
b0:
  %v1 = alloca [8 x i8], align 8
  %v4 = alloca [1 x i8], align 1
  store i64 %v0, ptr %v1, align 8
  %v2 = load i64, ptr %v1, align 8
  %v3 = trunc i64 %v2 to i8
  store i8 %v3, ptr %v4, align 1
  %v5 = load i8, ptr %v4, align 1
  ret i8 %v5
}
define void @whole(ptr sret([24 x i8]) align 8 %v0, ptr byval([24 x i8]) align 8 %v1, i8 zeroext %v2, ptr byval([8 x i8]) align 4 %v3) nounwind {
b0:
  %v4 = alloca [0 x i8], align 1
  call void @llvm.memcpy.p0.p0.i32(ptr align 8 %v0, ptr align 8 %v1, i32 24, i1 false)
  ret void
}
declare { i32, i1 } @llvm.sadd.with.overflow.i32(i32, i32)
declare void @llvm.trap()
declare void @llvm.memcpy.p0.p0.i32(ptr, ptr, i32, i1)
