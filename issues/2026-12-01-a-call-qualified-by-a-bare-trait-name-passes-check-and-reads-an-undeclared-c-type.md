# A call qualified by a bare trait name passes check and reads an undeclared C type

**Severity:** S1: `yo check` accepts the program and the C compiler rejects the emitted code.

Found 2026-12-01 by lane v83-cg3 while closing
`issues/fixed/2026-11-23-a-generic-body-at-t-ref-c-calling-an-impl-over-ref-c-method-emits-mismatched-c-pointer-types.md`,
whose second spelling (`View.view(t)` in a generic body) is this bug. It is not specific to generics, to
reference receivers or to `impl(&C, …)`: the plainest program shows it.

## Reproducer

`issues/repros/2026-12-01-a-call-qualified-by-a-bare-trait-name-passes-check-and-reads-an-undeclared-c-type.yo`:

```yo
{ println } :: import("std/fmt");
C :: struct(v : i32);
derive(C, Copy, Clone);
View :: trait(view : (fn(self : Self) -> i32));
impl(C, View(view : (fn(self : Self) -> i32)(self.v)));
main :: (fn() -> unit)({
  c := C(v : i32(4));
  println(`OUT: ${View.view(c).to_string()}`);
});
export(main);
```

On develop `99011e747` (stage 1):

```text
$ yo check repro.yo --std-path ./std
check: repro.yo — evaluator OK
$ yo compile repro.yo --std-path ./std
repro.c:2476:78: error: use of undeclared identifier '__yo_t_14235540987636904076'
repro.c:2476:126: error: operand of type '__yo_t_3319642439595479909' (aka 'struct __yo_t_3319642439595479909_struct') where arithmetic or pointer type is required
```

The emitted call reads the member as a function-pointer field of the trait's type, and casts the receiver
struct to `void*`:

```text
(((int32_t (*)(void*))__yo_t_14235540987636904076.__yo_v_view)((void*)(__yo_v_c)))
```

The spelled qualification `(C <: View).view(c)` compiles and runs, as do `c.view()` and, in a generic body,
`(T <: View).view(t)`. The same failure shows with `t : &C` over `impl(&C, View)` and in a generic body at
`T := C` or `T := &C`.

## Root cause (to confirm)

The evaluator types `View.view(c)` as a call through the declared member type of the trait value `View`
(`fn(self : Self) -> i32`, `Self` bound from the argument) and records no impl method for the call, so
codegen takes the indirect-call route on a field read of a compile-time trait value, which has no C object.

## Design point

Which of two repairs is wanted is a language decision: resolve `Trait.member(x)` to the implementing impl
of `x`'s type (Rust's `View::view(c)`), or reject it with a diagnostic naming the spelled qualification
`(C <: View).view(c)`, which the syntax docs and the tests use (`tests/impl-ref.test.yo` (ii)). Either way
`check` must not accept what codegen cannot emit.

## Test to add with the fix

The reproducer as a case in `tests/impl-ref.test.yo`: accepted and run to `4`, or `comptime_expect_error` on
the call if the spelling is rejected; plus the generic-body form at `T := C` and `T := &C`.
