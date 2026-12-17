# A user type constructor rejects a computed generic value (`Q(M + usize(1))`): E1101 in a signature, E0610 in an `impl` header

**Severity:** S2 — a valid dimension-typed program is rejected, so units of measure, fixed-size matrices and any type indexed by arithmetic on a generic value cannot be written, although the builtin `Array` accepts exactly that arithmetic.

- Filed: 2026-12-16 from the language-feature gap audit (G5, N6).
- Status: open.
- No duplicate: the E1101 docs in `issues/` are about runtime arguments to `comptime` parameters, not about a generic binder passed through `+`.
- Why it matters: `plans/reference/DEPENDENT_TYPES_POSITION.md` layer 1 promises units of measure "staged to comptime"; that is not expressible today.

## Reproducers

`tmp/fixme.yo`, a function signature:

```yo
{ assert } :: import("std/assert");
Q :: (fn(comptime(M) : usize) -> comptime(Type))(struct(v : f64));
up :: (fn(generic(M : usize), a : Q(M)) -> Q(M + usize(1)))(Q(M + usize(1))(v : a.v));
main :: (fn() -> unit)({
  d := Q(usize(1))(v : f64(2.0));
  (a : Q(usize(2))) = up(d);
  assert(a.v == f64(2.0), "user type constructor over a computed generic value");
});
export(main);
```

`yo check tmp/fixme.yo --std-path ./std`, tree binary `yo 0.2.89` (`75fb98bd8`) over the std of `92858b5c8`, 2026-12-16:

```text
error[E1101]: Parameter `M` is `comptime` and requires a compile-time argument, but the argument is a runtime value of type usize
  --> tmp/fixme.yo:9:48
  |
9 | up :: (fn(generic(M : usize), a : Q(M)) -> Q(M + usize(1)))(Q(M + usize(1))(v : a.v));
  |                                                ^
help: pass a literal or a `::` constant, or compute the value with a comptime function; drop `comptime(...)` from the parameter if it may be runtime
help: run `yo explain E1101` for more information
```

An `impl` header (`tmp/fixme.yo`):

```yo
{ assert } :: import("std/assert");
Q :: (fn(comptime(M) : usize) -> comptime(Type))(struct(v : f64));
impl(
  generic(M1 : usize, M2 : usize),
  Q(M1),
  Mul(Q(M2))(
    Output : Q(M1 + M2),
    (*) : (fn(lhs : Self, rhs : Q(M2)) -> Q(M1 + M2))(Q(M1 + M2)(v : (lhs.v * rhs.v)))
  )
);
main :: (fn() -> unit)({
  d := Q(usize(1))(v : f64(2.0));
  t := Q(usize(2))(v : f64(3.0));
  (a : Q(usize(3))) = (d * t);
  assert(a.v == f64(6.0), "dimension arithmetic in an impl header");
});
export(main);
```

```text
error[E0610]: No matching call found for operator "+" with receiver type "Type"
   --> tmp/fixme.yo:13:19
   |
13 |     Output : Q(M1 + M2),
   |                   ^
help: run `yo explain E0610` for more information
```

## Root cause

To confirm. The builtin `Array(u8, N + usize(1))` is accepted (`tests/array.test.yo`, the row around line 384), so the symbolic arithmetic over a generic binder exists for `Array`'s length. A user constructor's `comptime` parameter does not take the same symbolic value. The two messages suggest where it stops: in a signature the binder `M` reaches the constructor as a runtime value (E1101), and in an `impl` header the `+` is evaluated with a `Type`-typed operand (E0610); neither was traced in the evaluator. The fix is to make a user constructor's `comptime` parameter accept the symbolic value and to give types over normalized arithmetic one identity. The audit's scope: `+`, `-`, `*` on integers, no solver.

## Test

Lands with the fix: `tests/comptime-type-arithmetic.test.yo` (a new file, named by the fix) with the two programs above (the dimension product `Q(1) * Q(2)` is a `Q(3)`), an identity row (`Q(M + 1 + 1)` equals `Q(M + 2)` where normalization applies, or the documented limit), and a negative row where the dimensions do not match.
