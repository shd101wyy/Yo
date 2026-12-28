# A store at `I.Item` is not related to the argument `i : &I` it came from

**Severity:** S1 — a generic function may store what `i.get()` returns through `&mut Option(I.Item)`; the caller does not know the slot now holds `i`'s loan and reads freed memory.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/f07-assoc-item-store.yo` (E0911).

- Filed: 2026-12-24. Found by an independent review of the borrow rules (the review's hole H7); the
  programs are the reviewer's, kept as written.

## Reproducer

`tests/origins/facts/review/f07-assoc-item-store.yo`.

```yo ignore
Get :: trait(Item : Type, get : (fn(self : &Self) -> Option(Self.Item)));
f :: (fn(generic(I : Type), d : &mut Option(I.Item), i : &I, where(I <: Get)) -> unit)({
  d.* = i.get();
});
// g := G(b)(r : &b.*); mut(k) := Option(&i32).None; f(&mut k, &g); o = k;  then `b` ends and `o` is read
```

## What happens

develop accepts the program and it is a `heap-use-after-free` under `--sanitize address` (the reviewer's run with
a develop build; v0.2.92 accepts it too and then emits C that does not compile, for an unrelated reason). The body
is right; the CALLER is wrong.

## Root cause

`_lend_through_solve` (`src/evaluator/calls/function.yo`) has no counterpart of the `is_unplaced` rule that
`generic_result_binder_modes` has for results: a parameter typed `I.Item` is related to nothing at the call.

## Where it closes

NOT closed yet. The facts pass has no verdict on either body today: `f` is skipped ("the origin p is not in scope"
at the call of `get`, whose impl binds `p`), and `main` is skipped for a shape (`&mut Option(&i32)` against
`&mut Option(Item)`: `I.Item` is not projected at the call). Both are being closed in the pass (an impl's origin
binder is a fresh origin at the call; `I.Item` is one variable with `I`), and the program is then to be rejected
in `main` (E0911). The tree checker gets no fix of its own.

## Test

The unit `review/f07-assoc-item-store` of `scripts/yir-facts-gate.sh --only review` expects E0911 of the pass and
fails until the pass judges both bodies.
