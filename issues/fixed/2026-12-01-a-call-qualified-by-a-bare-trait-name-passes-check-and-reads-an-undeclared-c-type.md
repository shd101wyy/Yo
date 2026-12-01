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

## Resolution 2026-12-02 (lane v83-cg3r): rejected, E0628

Fable's ruling (`cg3` ruling 2): `(T <: Tr).m(a)` stays the only qualification. Resolving the bare form would add
a second spelling that works only when a `self` argument exists (`Default.default()` could never resolve). The
check is at the member read, not the call, since `f := View.view; f(c)` failed in C the same way, and it covers
any requirement (method, associated fn, type, constant) read off a trait value. `Self.X`, `T.X` and
`(T <: Tr).X` are reads off a type and are untouched; `Drop.drop(..)` keeps E0915.

The new E0628 `E_TRAIT_MEMBER_UNQUALIFIED` (`reject_bare_trait_member`, `src/evaluator/calls/function.yo`) is
raised for a called read after the callee is evaluated, and for an uncalled read beside E0915's member-read check:

```text
error[E0628]: `View.view` names a requirement of trait `View`, not an implementation
help: name the implementing type: `(C <: View).view(c)`, or call it on the value: `c.view()`
```

The help is built from the first argument's type and carries a repair replacing the trait name with
`(C <: View)`, which `yo fix` applies. With no `self` argument, or for an uncalled read, it reads
`(T <: View).view`, "where `T` is the implementing type", with no repair. `yo explain E0628`, both doc languages
(`TRAITS.md`, `ERROR_DIAGNOSTICS.md`'s repair table) and the pack carry it.

Tests: `tests/impl-ref.test.yo`, "a requirement read off the bare trait is E0628; the qualified call is accepted"
(the reproducer, a generic body at `T := C` and `T := &C`, the uncalled read and `Default.default()`, beside
`(C <: View).view(c)` and `(&C <: View).view(&c)`). Every rejection passes `check` on the pre-fix compiler.
