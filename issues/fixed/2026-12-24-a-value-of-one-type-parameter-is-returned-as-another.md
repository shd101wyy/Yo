# A value typed by one type parameter is returned as another, and its loan is lost

**Severity:** S1 — a generic function may return a `U` where it declares `T`; the caller then reads freed memory with no error.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/extra-r-r1.yo` (E0923), `tests/origins/facts/review/f04b-u-field-as-t.yo` (E0923).

- Filed: 2026-12-24. Found by an independent review of the borrow rules (the review's hole H2); the
  programs are the reviewer's, kept as written.

## Reproducer

`tests/origins/facts/review/f04b-u-field-as-t.yo` (a field), `f04-u-returned-as-t.yo` (through `&Option(U)`),
`extra-r-r1.yo` (a member's `I.Item` returned as `Option(T)`).

```yo ignore
S :: (fn(comptime(E) : Type) -> comptime(Type))(struct(v : E));
get :: (fn(generic(T : Type, U : Type), d : T, x : S(U)) -> Option(T))(.Some(x.v));
// o = get(&a.*, S(&i32)(v : &b.*));  then `b` ends and `o` is read
```

## What happens

`yo check` accepts `f04b-u-field-as-t.yo` (v0.2.92 and develop), and the program built with
`--optimize 2 --sanitize address` reads freed memory:

```text
ERROR: AddressSanitizer: heap-use-after-free on address 0x… at pc 0x… bp 0x… sp 0x…
READ of size 4 at 0x… thread T1
freed by thread T1 here:
previously allocated by thread T1 here:
```

`f04-u-returned-as-t.yo` is E0923 on v0.2.92 and on develop. `extra-r-r1.yo` is accepted by develop and is the same
use-after-free there (the reviewer's run; v0.2.92 cannot build it for an unrelated C error).

## Root cause

The tree checker (`src/evaluator/utils.yo`, `unnamed_held_in_result` and `_return_check_held_origin`) accepts any
unnamed held entry at a result that writes any type variable: the entry does not record WHICH variable it came
from, so a value of `U` passes for a `T`. At `T := &i32`, `U := &i32` the caller relates the result to `d` alone.

## Where it closes

The facts pass keeps one origin for each position of each type variable. `get`'s body is rejected under rule N1
(E0923, `f04b-u-field-as-t.yo:8`: `'U.0` flows into the result's `'T.0` and nothing is known between them), and
so are `f04` and `f05`. It is closed by the facts pass at B4 (`plans/backlog/LOAN_FACTS_PASS.md`); the tree
checker gets no fix of its own. `extra-r-r1.yo` is NOT judged yet: the body of `f` is skipped ("the origin p is not
in scope" at the call of an impl member whose impl binds `p`), which the relate lane is closing.

## Test

The units `review/f04-u-returned-as-t`, `review/f04b-u-field-as-t` and `review/extra-r-r1` of
`scripts/yir-facts-gate.sh` (`--only review`): each expects E0923 of the pass. The `hole` row of
`tests/origins/facts/DISAGREEMENTS.tsv` for `f04b` names this file.
