# A borrow is kept of the wrong argument beside a `comptime` parameter or a written type argument

**Severity:** S1: safe code changes or frees a value while a reference into it is live, and no error is reported.
**Status:** FIXED 2026-12-26 on `v0295/join3-opaque`
**Found:** 2026-12-26 on `v0295/join3-opaque`; the released v0.2.94 has it too (not looked for in older releases).

## Reproducer

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
H :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(r : &(String, p)));
hd :: (fn(comptime(U) : Type, a : &String, b : &String) -> H(b))({
  _n := (a.len() + size_of(U));
  H(b)(r : b)
});
main :: (fn() -> unit)({
  mut(c) := String.from("a string on the heap, long enough");
  d := String.from("other");
  x := hd(u16, &d, &c);
  c = String.from("another string that takes its place");
  println(`${x.r.*}`);
});
export(main);
```

It compiles and prints `another string that takes its place`. Expected: E0911 at `c = …`, as without `comptime(U)`. The same
for `comptime(N) : usize`, and for `hg(generic(u16), &d, &c)` with `hg : fn(generic(U : Type), a : &String, b : &String) -> H(b)`.

The checks of a call's own arguments miss for the same reason:

- a store that the callee makes through a `&mut` parameter, `put(generic(u16), &mut o, &y)`: `o` holds `&y` after `y` is dropped;
- a `static` parameter, `keep(generic(u16), &y)`: a reference to a local is taken;
- a list passed bare to a `&mut` parameter beside a reference to one of its elements, `two(u16, &xs(usize(0)), xs)`;
- the receiver of such a method, `l.grow(u16, &l.xs(usize(0)))` with `self : &mut Self`;
- a future, `f := work(u16, &x, io)`: `x` may be freed before `f` is awaited;
- a write through a `&T`, `grow(u16, n, xs)` with `b : &mut ArrayList(String)` and `xs : &ArrayList(String)` (E0908 without
  `comptime(U)`), and the write of an `Arc`'s payload, `grow(u16, n, &mut a.*)`, which is a data race;
- the same write one call further, `f : fn(l : &mut L)` whose body is `l.grow(u16, n)`: the summary of `f` said that it writes
  nothing, so `f(l)` was accepted for an `l : &L`.

The other direction is a false error: with a type that is a parameter of the caller, `rf2(V, &d, &c)` with
`rf2 : fn(comptime(U) : Type, a : &C, b : &C) -> &(C, b)` is E0951 ("the projection borrows no argument").

## Root cause

The origin walks count a call's arguments and the callee's slots separately. A specialized signature has no slot for a
`comptime` parameter, and no signature has one for a written `generic(...)`, but the written arguments hold both, so `&d` was read
at the slot of `b`. Where the callee is not specialized the slots hold the `comptime` parameter and the run-time arguments do
not, and the shift goes the other way.

## Fix

`CallParams` (`src/evaluator/utils.yo`) says which slot each argument of a call fills, from the `comptime` flags of the declared
signature. A receiver fills the first parameter, a written `generic(...)` none, and a `comptime` argument is no place. Every
reader that counted for itself asks it: `projection_call_root_args`, `_origin_carrying_roots_shallow`, `call_origin_operands` and
`generic_result_binder_modes` there, and `_written_argument_slots`, `_lend_through_args`, `_lend_through_spec_slots`
and `_future_call_labels` (`src/evaluator/calls/function.yo`), and `_arg_slot` (`src/evaluator/builtins/gen.yo`). `_call_lends`
takes the receiver as lent whatever the number of written arguments.

The summary of what a function writes is by the slots of the specialization. `fn_params` gives the same map for a function id:
`d3_check_pending` (`src/evaluator/exprs/assignment.yo`) reads the summary by declared parameter through `_mask_by_declared`, and
the summary's own walk (`src/evaluator/effects/mutation-summary.yo`) drops the arguments without a slot in `labelled_args` before
it lines the rest up.

A call that names a type before the dot has no receiver, also when the type is a constructor without its arguments
(`Arc.make_mut(&mut b)`). The dispatch of the call records which one it is (`record_type_qualified_call`), and
`method_call_receiver` answers from that.

Regression tests: `tests/origins/unsound/arg-slot-*.yo`, each accepted unsound program with its valid twin, and "a callee does not write an Arc's payload beside a comptime argument" in
`tests/arc.test.yo`.
