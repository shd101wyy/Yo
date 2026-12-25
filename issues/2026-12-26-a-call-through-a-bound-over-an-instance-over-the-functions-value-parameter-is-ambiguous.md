# A call through a bound over an instance over the function's value parameter is ambiguous

**Severity:** S3: a valid program is refused with E0616. The call that names the trait compiles.

**Status:** OPEN. Found 2026-12-26 by the tests of
[the bound over a function's value parameter](fixed/2026-12-26-a-bound-over-a-functions-value-parameter-runs-the-first-instance-of-the-trait.md).

Reproducer: `issues/repros/2026-12-26-a-call-through-a-bound-over-an-instance-over-the-functions-value-parameter-is-ambiguous.yo`.

```yo
Grid :: (fn(comptime(T) : Type, comptime(N) : usize) -> comptime(Type))(struct(cells : Array(T, N)));
f :: (fn(generic(X : Type, N : usize), x : &X, _a : &Array(u8, N), where(X <: Over(Grid(u8, N)))) -> i32)(x.over());
```

With `P` an implementer of `Over(Grid(u8, 4))` and `Over(Grid(u8, 5))`, a call of `f` with an `Array(u8, 4)`:

```text
error[E0616]: The call to "over" is ambiguous: impl(P, …) (over : fn(self : &Self)) and impl(P, …) (over : fn(self : &Self)) both take the receiver as &P, and nothing says which one is meant.
```

Expected: `Over(Grid(u8, 4))`'s member. `Over(Array(u8, N))` as the bound finds it, and
`(X <: Over(Grid(u8, N))).over(x)` as the call compiles.

## Root cause

A specialization reads the names of the bound's value parameters from the types in it. In `Array(u8, N)` the length keeps its
name. The value argument of `Grid(u8, N)` is recorded as open, without the name
(`_trait_value_argument`, `src/evaluator/calls/comptime-fn.yo`), so the specialization has no name to look up.

## Fix direction

Record the parameter's name with the open value argument, and give it to `trait_instance_key`.
