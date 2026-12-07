# A parameter default no call can use is accepted and ignored

**Status:** FIXED 2026-12-07 (v0.2.86, `v0286/defaults-d1`).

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

## Fix

Rule 5 of the ruling in
`issues/questions/2026-12-06-should-a-declaration-give-a-parameter-a-default-value.md` (step
D-1): a parameter `?=` no call can use is E1107 at the `?=`.

- `param_default_in_type_expr` (`src/evaluator/utils.yo`) finds a `?=` parameter inside a `fn(...)`
  type in a TYPE expression (a `fn(...)` that is the callee of a call is a definition and is not
  looked into). `evaluate_function_parameter` (a parameter's type), `evaluate_type_field` (a
  struct, enum, union or tuple field's type) and `_evaluate_trait_field` (a trait requirement)
  reject it.
- `evaluate_function_type` rejects a `?=` in a signature that ends in `...`.
- The trait member default `(m : (fn(...) -> T)) ?= body` is a different `?=` and is untouched.
- The code is in the registry in both languages (`yo explain E1107`); `yo explain E0603` says a
  parameter may be omitted only in a call of the name that declares it.

## Verification

- `tests/cli-cases/a-parameter-default-no-call-can-use-is-e1107`: the four positions are E1107; a
  trait member default checks.
- Census: the tree binary's `check ./src`, `check ./std` and the touched tests pass, so no `?=` in
  `src/`, `std/` or `tests/` sits in a rule-5 position.
