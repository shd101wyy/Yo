# A result that reborrows through a nested reference emits a `const` pointer that fails the C build

**Severity:** S2 — a valid program passes `yo check` and fails in the C compiler.

**Status:** FIXED in v0.2.99.

**Found:** 2026-12-22, by lane `v91-fix-k1-origins` while probing `issues/fixed/2026-12-22-a-reference-read-out-of-a-parameters-referent-is-stored-under-another-origin.md`. The v0.2.90 seed and H2's stage 1 (`66bf555783`) both fail with `--cc clang`.

## Reproducer

```yo
{ assert } :: import("std/assert");
_g :: (fn(generic(q : Origin), b : &mut&(i32, q)) -> &(i32, q))({
  &b.*.*
});
main :: (fn() -> unit)({
  mut(x) := i32(3);
  mut(r) := &x;
  assert(_g(&mut r) == i32(3), "read");
});
export(main);
```

```text
error: returning 'const int32_t *' (aka 'const int *') from a function with result type 'int32_t *' (aka 'int *') discards qualifiers [-Werror,-Wincompatible-pointer-types-discards-qualifiers]
```

`b : & &(i32, q)` fails the same way, and `return(&b.*.*);` fails at the initialization of the return temporary.

## Root cause

The emitted function returns `int32_t*`, and the body returns `(&(*(*__yo_v_b)))`. The inner reference `&(i32, q)` is stored as `const int32_t*`, so the address of its pointee is a `const` pointer. The place that emits the result does not cast it to the function's result type.

`issues/fixed/2026-12-20-a-cell-reached-through-a-shared-reference-is-passed-as-a-const-pointer-to-a-non-const-parameter.md` and `issues/fixed/2026-12-16-an-element-read-through-a-shared-reference-values-star-passes-a-const-pointer.md` are the same C error at a call argument.

## The same error from a destructured holder

Found 2026-12-24 beside the rows `tests/origins/unsound/generic-holder-method-*`. v0.2.92 and train A's compiler pass `check` and fail in the C compiler: a reference bound by taking a struct apart is a `const` pointer too, and its reborrow is returned without a cast.

```yo
{ assert } :: import("std/assert");
{ String } :: import("std/string");
H :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(r : &(String, p)));
_get :: (fn(generic(p : Origin), h : H(p)) -> &(String, p))({
  { r } := h;
  &r.*
});
main :: (fn() -> unit)({
  x := String.from("text");
  a := _get(H(x)(r : &x));
  assert(a.*.len() == usize(4), "len");
});
export(main);
```

```text
error: returning 'const __yo_t_16849441036679567273 *' (aka 'const struct __yo_t_10126826245264336666_struct *') from a function with result type '__yo_t_16849441036679567273 *' (aka 'struct __yo_t_10126826245264336666_struct *') discards qualifiers
```

`&h.r.*` compiles. The row `generic-holder-method-two-origins-pos` uses that form until this is fixed.

## The same error from `addr_of` of what a stored static reference refers to

Found 2026-12-27 while testing `issues/fixed/2026-12-26-a-static-reference-parameter-returned-by-its-name-is-emitted-as-its-referent.md`. v0.2.94 and the tree at `d9bebba199` pass `check` and fail in the C compiler: the raw pointer of `addr_of(r.*)` is an `int32_t *`, and the reference that `r` holds is a `const int32_t *`.

```yo
{ assert } :: import("std/assert");
G :: i32(7);
H :: struct(r : &(i32, static));
give :: (fn(h : &H) -> &(i32, static))(h.r);
main :: (fn() -> unit)({
  h := H(r : &G);
  assert(unsafe(addr_of(give(&h).*) == addr_of(G)), "same");
});
export(main);
```

```text
error: initializing 'int32_t *' (aka 'int *') with an expression of type 'const int32_t *' (aka 'const int *') discards qualifiers [-Werror,-Wincompatible-pointer-types-discards-qualifiers]
```

`r := give(&h); addr_of(r.*)` fails the same way. `addr_of(x.*)` for a parameter `x : &(i32, static)` compiles, and `tests/ref-of-ref.test.yo` compares addresses that way until this is fixed.

## The same error at a comparison

Found 2026-12-30. `==` on two `&&i32` calls the blanket `Eq(&T)` at `T := &i32`, whose body passes `*lhs` on. The C of v0.2.97 is refused; the lowered body prints `true`.

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  a := i32(3);
  b := i32(3);
  ra := &a;
  rb := &b;
  ra2 := &ra;
  rb2 := &rb;
  println(ra2 == rb2);
});
export(main);
```

```text
error: passing 'const int32_t *const *' (aka 'const int *const *') to parameter of type 'const int32_t **' (aka 'const int **') discards qualifiers
```

## Fixed

The tree emitter lost the reference: it printed a field, an element or a parameter that holds a reference as the place it refers to, and each consumer had to take the address again. A body that is lowered to YIR states each read as the reference, a loan of its slot or its referent, and the printer writes that. With one compiler (e298e7ce56) the reproducer fails through the tree emitter (`YO_EMIT_VIA=tree`) and runs, with the right value, through the default printer and with `--backend llvm`.

Test: `tests/reference-type-arguments.test.yo`, "a reborrow through a reference that another one holds".
