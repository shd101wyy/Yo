# A local `fn` definition cannot call itself by its own name

**Severity:** S2 — a valid program is rejected: a `::` function written in a block body that calls itself by name is E0401 "Variable … not found", while `docs/en-US/FUNCTIONS.md` says a named function recurses by name and reserves `recur` for a literal with no name. The workaround is `recur`, or declare-then-assign (`comptime(fact) : (fn(n : i32) -> i32); fact = _(… fact(n - i32(1)) …);`, which runs inside a function body), so the program can be written, but not in the spelling the documentation promises. The fix carries a hazard (below) that a program of the second shape changes meaning.

- Filed: 2026-12-03, from the design ruling on the SICP audit's local-definition finding (`2026-12-03-a-local-fn-definition-silently-reads-a-shadowed-module-level-name.md`). SICP's internal definitions are almost all self-recursive.
**Status:** FIXED 2026-12-28 on `v0296/drop-and-names`

- A follow-up of the E0408 PR, not part of it: neither depends on the capture mechanism.
- No duplicate: `issues/` holds no doc about self-reference of a block-level definition.

## Reproducer

`issues/repros/2026-12-03-a-local-fn-definition-cannot-call-itself-by-name.yo`:

```yo
{ assert } :: import("std/assert");

outer :: (fn(k : i32) -> i32)({
  fact :: (fn(n : i32) -> i32)(cond((n <= i32(1)) => i32(1), true => (n * fact(n - i32(1)))));
  fact(k)
});
main :: (fn() -> unit)({
  assert(outer(i32(4)) == i32(24), "self-reference");
});
export(main);
```

Expected: the program runs and the assertion holds (`4! = 24`).

## Output

v0.2.82, 2026-12-03:

```text
error[E0401]: Variable "fact" not found.
  --> issues/repros/2026-12-03-a-local-fn-definition-cannot-call-itself-by-name.yo:6:75
  |
6 |   fact :: (fn(n : i32) -> i32)(cond((n <= i32(1)) => i32(1), true => (n * fact(n - i32(1)))));
  |                                                                           ^^^^
help: did you mean "not"?
help: run `yo explain E0401` for more information
yo: error: check: 1 file(s) failed evaluator coverage
```

The `did you mean "not"?` help is the separate defect `2026-12-03-the-e0401-did-you-mean-help-suggests-operator-names.md`.

## Root cause

The module-level mechanism that lets a definition see itself, `publish_pending_phase_a` (`src/evaluator/calls/function-type.yo`), runs only for a pending **module** definition. A block definition has no equivalent: the name is bound after the body's environment is built, so the body does not see it. A local item does not depend on the enclosing frame (a `fn` definition has no environment), so it is safe to publish the name with its head before the body environment is built.

## The hazard to sweep

A local `f` whose body calls a **module-level** `f` of the same name binds the module's today and would bind itself afterwards. It only compiles when the module-level `f` is defined **below** the block (above it, "variable shadowing is not allowed"). `issues/repros/2026-12-03-a-local-fn-definition-cannot-call-itself-by-name-shadow.yo`:

```yo
{ println } :: import("std/fmt");

outer :: (fn() -> i32)({
  f :: (fn(n : i32) -> i32)(cond((n <= i32(0)) => i32(0), true => f(n - i32(1))));
  f(i32(3))
});
f :: (fn(n : i32) -> i32)(n + i32(1000));
main :: (fn() -> unit)({
  println(outer());
});
export(main);
```

Compiled and run on v0.2.82 it prints `1002` (the module's `f`); after the fix it would print `0`. The fix sweeps `src/`, `std/` and `tests/` for the shape, and a program that trips it was reading the wrong function.

Forward references between sibling block definitions stay ordered (`is_even` calling an `is_odd` below it is E0401); the spelling is declare, then assign (`tests/fn.test.yo:641`). Not in this issue.

## Fix

A `::` whose right-hand side is a function literal, in a block, names the function before its body's environment is
built (`begin_local_fn_def`, `bind_local_fn_def` and `publish_local_fn_def`, `src/evaluator/context.yo`): the name is
bound in the block's frame with the function's type, gets its value as soon as the value exists, and the statement
then fills that binding in place, as phase A does for a module-level definition. The self-call is a call of the local
function, whatever the module defines under the name. A name bound with `:=` stays out of scope in its own initializer,
as in Rust's `let`.

Regression test: "a local fn definition calls itself by name" in `tests/fn.test.yo`: concrete, evaluated at compile
time, generic, from a closure of the body, and with a module function of the same name below.
