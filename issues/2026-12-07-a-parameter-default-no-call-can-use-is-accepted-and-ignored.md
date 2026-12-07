# A parameter default no call can use is accepted and ignored

**Severity:** S3 — a `?=` on a parameter in three positions gives no diagnostic at the declaration and is never applied; a call that relies on it fails with E0603, which names no default.

**Found by:** the probes made for the design question
`issues/questions/2026-12-06-should-a-declaration-give-a-parameter-a-default-value.md`
(2026-12-07, `~/Workspace/Yo-wt/v0273/fable/default-params-probes/`). Re-run on 2026-12-07 with the tree binary of `integ/v0285-b3`.

The three positions:

1. in the `fn` type of a parameter or of a struct field;
2. on a parameter of a trait method requirement (not the trait member default
   `(m : (fn(...) -> T)) ?= body`, which is a different `?=`);
3. before `...` in a variadic `extern` signature.

## Reproducer

Position 1 (`tmp/fixme.yo`):

```yo ignore
add :: (fn(n : i32, (k : i32) ?= i32(7)) -> i32)(n + k);
Op :: struct(cb : (fn(n : i32, (k : i32) ?= i32(7)) -> i32));
apply :: (fn(f : (fn(n : i32, (k : i32) ?= i32(7)) -> i32)) -> i32)(f(i32(1)));
main :: (fn() -> unit)({
  o := Op(cb : add);
  _a := o.cb(i32(1));
  _b := apply(add);
});
export(main);
```

Positions 2 and 3:

```yo ignore
pragma(Pragma.AllowUnsafe);
extern("C", printf : (fn(fmt : *u8, (k : i32) ?= i32(7), ...) -> i32));
T :: trait(get : (fn(self : &Self, (k : i32) ?= i32(7)) -> i32));
P :: struct(x : i32);
impl(P, T(get : (fn(self : &Self, k : i32) -> i32)(self.x + k)));
main :: (fn() -> unit)({
  p := P(x : i32(1));
  _a := p.get();
});
export(main);
```

## Observed

`yo check`, position 1 (the first error the checker reports):

```text
error[E0603]: Argument count mismatch: expected 2 arguments, got 1
  --> default-in-fn-typed-parameter-ignored.yo:3:69
  |
3 | apply :: (fn(f : (fn(n : i32, (k : i32) ?= i32(7)) -> i32)) -> i32)(f(i32(1)));
  |                                                                     ^
help: run `yo explain E0603` for more information
```

Positions 2 and 3: the variadic `extern` gives no diagnostic, and the trait call fails:

```text
error[E0603]: Argument count mismatch: expected 2 arguments, got 1
  --> default-in-variadic-and-trait-requirement-ignored.yo:8:10
  |
8 |   _a := p.get();
  |          ^
help: run `yo explain E0603` for more information
```

## Root cause

A default belongs to a declared function name: the count check reads the defaults recorded for a
function value's id (`get_func_param_defaults`, `src/evaluator/types/function.yo`). A `fn` type
that is only a parameter's, a field's or a trait requirement's type makes no function value, so
its `?=` is recorded under the type expression and never read. A variadic signature skips the
count check, so an omitted argument cannot be told from a variadic one. Nothing rejects a `?=` in
these positions.

## Next step

A coded error at the `?=` in each of the three positions (rule 5 of the question doc's
`## Ruling`, step D-1, v0.2.86; the trait requirement case is an error by the maintainer's answer
to Q2), with registry text in both languages, `yo explain`, and a cli-case; a census shows no
`?=` in `std/`, `src/` or `tests/` sits in one of them.
