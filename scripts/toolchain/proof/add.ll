; A plain subset of LLVM IR, as the LLVM backend will write it: no triple, no data layout, opaque pointers.
define i32 @add(i32 %a, i32 %b) {
entry:
  %slot = alloca i32
  store i32 %a, ptr %slot
  %x = load i32, ptr %slot
  %r = add i32 %x, %b
  ret i32 %r
}
