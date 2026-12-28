# A value captured by an `io.async` body does not hold what it holds when a part of it is read

**Severity:** S1 — `yo check` accepts a store of a reference read out of a value captured by an `io.async` body, under an origin it does not have, and the reader's next use is a stack-use-after-scope in safe code.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/match-binding-payload-stored-in-async.yo` (E0923).

**Found:** 2026-12-22, by lane `array-origins`, in a probe of every origin walk against every type constructor.

## Reproducer

`issues/repros/2026-12-22-a-match-binding-does-not-hold-what-its-payload-holds.yo`. Check it where it is: copied into `tmp/`, the written-spec rule (E0953) refuses it first. In short:

```yo ignore
_put :: (fn(generic(p : Origin, q : Origin), a : &mut&(T, p), io : Io, xs : Array(&(T, q), usize(1))) -> unit)({
  io.await(
    io.async({ a, xs }(io : Io) => {
      a.* = xs(usize(0));
    })
  );
});
```

`yo check` exits 0, though nothing relates `q` to `p`. Compiled with `--sanitize address --optimize 1 --cc clang` and run with a `q` that ends first:

```text
ERROR: AddressSanitizer: stack-use-after-scope on address 0x7bffb36ff0d0 at pc 0x5555556cdb9f bp 0x7bfff3ffc9f0 sp 0x7bfff3ffc9e8
READ of size 8 at 0x7bffb36ff0d0 thread T1
```

## Root cause

A by-value `match` binding and a by-value capture record the origins of what they took (`note_ref_payload_held`, `src/evaluator/utils.yo`). Only a read of the binding as a reference asks for them (`_ref_payload_held_of`). A read of a part of it, `xs(i)` or `w.r`, goes through `origin_held_by` and `_origin_held_into`, which look at the binding's holder roots alone. A binding that is no reference has none, so the element holds nothing and the store is not judged.

## Fix

Both walks add the recorded payload origins. A fix of this shape was written on `v0293/array-origins-wall`, which never merged. Test: the reproducer as a row of `tests/origins/unsound/` (E0923).
