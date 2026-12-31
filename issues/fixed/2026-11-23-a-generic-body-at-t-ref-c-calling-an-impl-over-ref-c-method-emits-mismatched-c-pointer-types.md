# A generic body at `T := &C` that calls an `impl(&C, …)` method emits mismatched C pointer types

**Severity:** S1 (fixed 2026-12-01, see Resolution): `yo check` accepts the program and the C compiler rejects the emitted code. The program is safe user code: a user trait, an impl over `&C`, and a generic caller.

Found 2026-11-23 on branch `fix/receiver-riders` (VERDICTS-75 riders) while re-deriving `issues/fixed/2026-11-23-a-method-call-on-a-generic-t-bound-to-a-reference-type-unifies-the-receiver-with-the-referent.md`. On that branch the method spelling `t.view()` type-checks: rider r2 tries a receiver's own reference type first. The program then fails in C. The qualified spelling `View.view(t)` already passed check and failed in C on the v0.2.79 seed, with a different error, so the codegen fault predates the branch.

## Reproducer

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
X :: struct(s : String);
C :: struct(v : Rc(X));
View :: trait(view : (fn(self : Self) -> Option(&Rc(X))));
impl(&C, View(view : (fn(self : Self) -> Option(&Rc(X)))(.Some(&self.v))));
see :: (fn(generic(T : Type), t : T, where(T <: View)) -> Option(&Rc(X)))(t.view());
main :: (fn() -> unit)({
  c := C(v : Rc.new(X(s : String.from("abc"))));
  rc := &c;
  o := see(rc);
  match(o, .Some(r) => println(`OUT: ${r.*.*.s.len().to_string()}`), .None => println("none"));
});
export(main);
```

`t.view()` on `fix/receiver-riders` (check passes):

```text
error: passing 'const __yo_t_…_struct *' to parameter of type '__yo_t_… *' discards qualifiers [-Werror,-Wincompatible-pointer-types-discards-qualifiers]
static inline … __yo_fs_…(__yo_t_… const * __yo_v_t) { … yo_id_…(__yo_v_t); … }
static inline … yo_id_…(__yo_t_…* __yo_v_self) { … }
```

`View.view(t)` on the v0.2.79 seed and on the branch (check passes):

```text
error: use of undeclared identifier '__yo_t_2114479992896554854'
```

The concrete call `rc.view()` compiles and prints `OUT: 3` on both.

## Root cause (to confirm)

The specialization of `see` at `T := &C` lowers its by-value parameter `t : T` as `C const *`. The `impl(&C, View)` method's by-value `self : Self` (`Self = &C`) is lowered as a non-const `C *`. The two spellings of one type `&C` get two C types. The qualified spelling also names a C type that is never declared, so the specialization's type table misses the reference instance.

## Resolution (2026-12-01)

Confirmed on develop `99011e747`, where `t.view()` also type-checks: the specialization at `T := &C` holds its
by-value `t : T` (a `ValueSlot(&C)`) as `C const *`, the C row of a shared reference value, while the method's
`self : Self` at `Self = &C` is a projection's `&C` slot, which every `&T` slot lowers to `C *`
(`fn_abi_param_is_ptr`). `_apply_ref_amp` (`src/codegen/exprs/other-fn-call.yo`) reads a reference value at its own
slot as its place `(*p)` and folds the lend back to `p`, passing the `const` pointer unchanged. It now reads a
SHARED reference value's place through the slot's pointer type, `(*((C*)p))`, exactly as `generate_field_access`
already reads a `&` field; the checker keeps the place read-only. A `&mut` reference value is `C *` already and is
passed as before.

The reproducer compiles and prints `OUT: 3` under AddressSanitizer. `tests/impl-ref.test.yo`, "a generic body at
T := &C calls impl(&C, …)'s projection method", fails to build on the pre-fix compiler with the clang error above.

The qualified spelling `View.view(t)` is a different bug that is not specific to generics or reference receivers:
`Trait.member(x)` with a bare trait name passes check and reads an undeclared C type even for `impl(C, View)` in a
non-generic body. Filed as
`issues/fixed/2026-12-01-a-call-qualified-by-a-bare-trait-name-passes-check-and-reads-an-undeclared-c-type.md`.

