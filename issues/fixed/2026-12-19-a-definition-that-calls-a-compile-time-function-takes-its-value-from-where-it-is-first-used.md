# A definition that calls a compile-time function takes its value from where it is first used

**Severity:** S2: a `::` definition gets a different compile-time value depending on which statement first uses
it, with no diagnostic. The value is folded into the program, so a moved line changes what is compiled. It needs a
module-level `mut(x) ::` binding, which nothing in `std/` or `src/` has.

Filed 2026-12-19 by the second audit of Rattle
([`RATTLE_ADOPTION_CANDIDATES.md`](../../plans/backlog/RATTLE_ADOPTION_CANDIDATES.md) §13, Q3), which asked whether
compile-time evaluation is pure. The rule that would close it is a design decision:
[`should a compile-time function be pure`](../questions/2026-12-19-should-a-compile-time-function-be-pure.md).

## Reproducers

A compile-time function reads a module-level mutable compile-time binding, and two definitions call it with the
same argument:

```yo
mut(COUNTER) :: i32(5);
peek :: (fn(comptime(k) : i32) -> comptime(i32))(COUNTER + k);
A :: peek(i32(1));
COUNTER = i32(7);
B :: peek(i32(1));
comptime_print(A);
comptime_print(B);
main :: (fn() -> unit)({});
export(main);
```

With `yo 0.2.89` (the seed) and with `yo 0.2.90` built at `d4a19e69fc` (develop `429ffd0717` merged), and the
tree's std:

```text
$ yo check a.yo --std-path ./std
6
8
check: a.yo — evaluator OK
```

One call, `peek(i32(1))`, has two values. Now use `B` once before the assignment:

```yo
mut(COUNTER) :: i32(5);
peek :: (fn(comptime(k) : i32) -> comptime(i32))(COUNTER + k);
comptime_print(B);
COUNTER = i32(7);
B :: peek(i32(1));
comptime_print(B);
main :: (fn() -> unit)({});
export(main);
```

```text
$ yo check b.yo --std-path ./std
6
6
check: b.yo — evaluator OK
```

`B` is 6 where it was 8. The definition did not change; the place of its first use did.

A compile-time function that assigns the binding is accepted too, and its results stop being values:

```yo
mut(COUNTER) :: i32(0);
bump :: (fn(comptime(k) : i32) -> comptime(i32))({
  COUNTER = (COUNTER + k);
  COUNTER
});
A :: bump(i32(1));
comptime_print(A);
comptime_print(COUNTER);
main :: (fn() -> unit)({});
export(main);
```

```text
$ yo check c.yo --std-path ./std
<unknown: i32>
<unknown: i32>
check: c.yo — evaluator OK
```

A function declared `-> comptime(i32)` returned no compile-time value, and `COUNTER` lost its own, with no
error.

## Root cause

Two rules meet and neither covers the case.

- `::` definitions are lazy and order-independent, and statements keep source order
  ([`LAZY_TOPLEVEL_BINDINGS.md`](../../plans/reference/LAZY_TOPLEVEL_BINDINGS.md) `:73-78`). Its rule 7 (`:125-129`)
  keeps the two apart: "A deferred binding's RHS must not READ a module-level mutable global's value at comptime
  … The evaluator rejects it explicitly … instead of producing an order-dependent result." The rule was written
  for a runtime global, `(g : T) = v`, whose value is not known while compiling.
- A module-level `mut(x) ::` is a compile-time binding that statements may reassign, "Writes that run while
  compiling stay legal: module level" (`tests/comptime.test.yo:3652`). Its value is known while compiling, so the
  check of rule 7 does not see it, and a compile-time function body may read and assign it. E0918 guards the
  other direction only, a runtime write to a compile-time binding (`src/evaluator/exprs/assignment.yo`).

So a definition forced by its first use reads whatever value the statements before that use have left. The
manual already says a function that "accesses mutable global state" cannot be used in CTFE
(`docs/en-US/CTFE.md:296`); nothing enforces the sentence.

## Fix (not decided)

The question doc recommends the rule: a function evaluated at compile time assigns only what its own body
declares, and reads a module-level binding only if it is immutable; a violation is a compile error at the read or
the write. The narrower repair, if the rule is declined, is rule 7's own: reject a definition whose forcing reads
a module-level `mut ::` binding. A test lands with the fix: `comptime_expect_error` over the three reproducers in
`tests/comptime.test.yo`, which pass `yo check` before it and are rejected after.

## Fix (2026-12-28)

The narrow repair, which the reference plan already rules (`LAZY_TOPLEVEL_BINDINGS.md` rule 7): while a `::`
definition is being evaluated, a read of a module-level `mut(x) ::` binding is an error (E0906), from the
definition's right side or from a compile-time function it calls
(`src/evaluator/exprs/identifer-and-operator.yo`). Statements still read and reassign such a binding. Whether a
compile-time function may assign one at all, and whether the binding should exist, stays
[an open question](../questions/2026-12-19-should-a-compile-time-function-be-pure.md).

Test: `tests/cli-cases/check-a-definition-reading-a-reassigned-binding-is-e0906`.
