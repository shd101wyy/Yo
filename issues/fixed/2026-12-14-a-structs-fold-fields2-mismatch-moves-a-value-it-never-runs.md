# A struct's `fold_fields2` `mismatch` moves a value it never runs, and the value leaks

**Severity:** S1. Memory unsafety in generated code: a value the `mismatch` operand names is marked moved, though no
code is emitted for it, so nothing drops it. It leaks once per evaluation, without bound in a loop. The same marking
rejects a correct program: a later use of the value is E0901, and so is a `mismatch` that names a value `init` moves.

Found 2026-12-14 by the `v0289/rf1bfix` lane, settling a second reader's question (Q3) on the struct-only `mismatch`
check in `evaluate_shape_form` (`src/evaluator/builtins/derive.yo`). It reproduces on the `rf1bfix` stage 1 at
`d375467cb`.

## Reproducer

`issues/repros/2026-12-14-a-structs-fold-fields2-mismatch-moves-a-value-it-never-runs.yo`:

```yo
{ assert } :: import("std/assert");
{ String } :: import("std/string");
eq_field :: (fn(generic(F : Type), acc : bool, name : &str, x : &F, y : &F, where(F <: Eq(F))) -> bool)(acc && (x.* == y.*));
_P :: struct(x : i32, y : i32);
eat :: (fn(s : String) -> bool)(s.len() > usize(100));
main :: (fn() -> unit)({
  s := String.from("a heap string that must be dropped once");
  a := _P(x : i32(1), y : i32(2));
  assert(Type.fold_fields2(&a, &a, true, eq_field, eat(s)), "equal");
});
export(main);
```

`yo compile --sanitize address` with the `d375467cb` stage 1, then the binary:

```text
==3480339==ERROR: LeakSanitizer: detected memory leaks

Direct leak of 39 byte(s) in 1 object(s) allocated from:
    #0 0x55555567afa7  (…/old-a-structs-fold-fields2-mismatch-moves-a-value-it-never-runs.out+0x126fa7)
    #1 0x5555556cd809  (…/old-a-structs-fold-fields2-mismatch-moves-a-value-it-never-runs.out+0x179809)
    #2 0x5555556ccb86  (…/old-a-structs-fold-fields2-mismatch-moves-a-value-it-never-runs.out+0x178b86)
    #3 0x5555556cc842  (…/old-a-structs-fold-fields2-mismatch-moves-a-value-it-never-runs.out+0x178842)
    #4 0x5555556cd065  (…/old-a-structs-fold-fields2-mismatch-moves-a-value-it-never-runs.out+0x179065)
    #5 0x5555555ad006  (…/old-a-structs-fold-fields2-mismatch-moves-a-value-it-never-runs.out+0x59006)

SUMMARY: AddressSanitizer: 39 byte(s) leaked in 1 allocation(s).
```

With `println(s.len())` after the form, the program is rejected instead with E0901, "use of moved value: `s`", at
that line, and "value moved here" at `eat(s)`.

## Root cause

VERDICTS-116 §1: over a struct, `mismatch` "is checked and no code is emitted for it". The check evaluated a copy of
the operand in the live environment. A binding is a shared reference-semantics `Variable`, and the evaluation's
`set_expr_as_consumed` marks the binding consumed in place. So the operand's moves happened for the rest of the
scope with no code: the drop list skips the value, and any later use is E0901. The check also ran after the fold's
own lowering, so a value `init` moved was already gone when `mismatch` named it, though only one of the two runs.

## Fix

The check evaluates `mismatch` as the branch the fold does not take. It starts from the move states the form started
from, and the states the fold left are put back after it. The record and the restore are one shared pair,
`save_move_states` and `restore_move_states` (`src/evaluator/utils.yo`), which the overloaded-operator probe and the
overload trial in `src/evaluator/calls/function.yo` already used as private helpers.

## Test

`tests/shape-forms.test.yo`, "a struct's mismatch is checked without moving what it names": a `String` named by a
struct's `mismatch` is read after the form (and dropped once: the test binary runs under the leak check), and a
`String` is both the fold's `init` and its `mismatch`. The batch fails to compile before the fix (E0901) and passes
after it.
