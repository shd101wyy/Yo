# A generator function's result does not keep its `&mut` argument's loan in the caller

**Severity:** S1 — safe code is accepted that moves and drops a list while a generator still holds a `&mut` borrow of it; the generator then writes freed memory (AddressSanitizer: heap-use-after-free).

**Status: FIXED** (`v0290/gen-loan`): an opaque value result of a function that takes a reference parameter carries
the elided origin at the call, so the binding that receives it freezes every argument the call lent (E0911).

Found 2026-12-15 by lane `v90-s1-vpin` (Claude Opus 5.5) while probing which results keep a `&mut` parameter's borrow
(`issues/fixed/2026-12-14-the-verifier-pins-a-mut-argument-whose-borrow-a-non-generator-result-carries-past-the-call.md`).
Reproduced on the stage 1 of develop `239c917dc` built by the v0.2.88 seed.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections");
o :: (fn(buf : &mut ArrayList(i32)) -> Impl(Iterator(Item := i32)))({
  gen({ buf }() => {
    buf.push(i32(42));
    yield(i32(buf.len()));
  })
});
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(1));
  q := o(&mut xs);
  ys := xs;
  drop(ys);
  for(q, v => {
    println(&v);
  });
});
export(main);
```

`yo check` accepts it (no diagnostic). `yo compile --sanitize address`, run:

```text
==3321441==ERROR: AddressSanitizer: heap-use-after-free on address 0x6e72dcfe0014 at pc 0x63773e7eb4a5 bp 0x6e52db1fe830 sp 0x6e52db1fdff0
0x6e72dcfe0014 is located 4 bytes inside of 16-byte region [0x6e72dcfe0010,0x6e72dcfe0020)
SUMMARY: AddressSanitizer: heap-use-after-free
```

The same holds for a read: `q := o(&mut x); y := x; _ := q;` with `x : i32` checks clean, and so does a result of
type `Option(Impl(Iterator(Item := i32)))` whose payload is such a generator.

## Root cause (to confirm)

The caller's borrow checker gives the call's result no loan of the `&mut` argument when the result is an opaque
`Impl(...)` value: GENERATORS G7 says the elided origin of an opaque result is every reference parameter
(`_result_may_point_into_params` reads it so for the ABI), but the loan the caller records for the binding `q` does not
include `xs`. So `ys := xs` (a move out of a place a live `&mut` borrows, E0911) and the drop pass. The verifier's walk
has the matching gap (fixed in the doc above); the checker's is the memory-safety one.

## Test

A `tests/` case (or a `tests/generators/corpus/` row) with the reproducer's `ys := xs` and the read variant: E0911
naming `q` as the live borrow of `xs`.

## Root cause, confirmed

`v90-gen-loan` reproduced the report on the stage 1 of develop `6619f383e`: `yo check` accepts the reproducer and the
`Option` twin, and the ASan run of the reproducer prints the heap-use-after-free above. `YO_DEBUG_N2B=1` shows no
`bind q`: the `:=` gate (`initialization-assignment.yo`, N2b's binding freeze) runs `bind` only for a value whose type
carries an origin (`type_carries_origin`), and the call's type did not:

- For `-> Impl(Iterator(...))` the call's type is the declared `SomeT`, its resolution the callee body's type (the
  `gen@…` struct). That struct carries no origin for a `{ buf }` capture of a reference parameter, so the walk through
  the resolution found none. A body that returns `xs.iter()` does (its `ArrayListIter` carries one), which is why
  `-> Impl(Iterator(Item := &i32))` over `xs.iter()` was already E0911 while a generator was not: the verdict
  depended on the body the caller cannot see.
- For `-> Option(Impl(Iterator(...)))` the payload's `SomeT` gets no resolution at all (only a top-level opaque
  result is stamped), so even `.Some(xs.iter())` passed. The same program with `&` and `xs.push(…)` while `q` lives
  passed too.

The plan's rule is the signature's, not the body's: an opaque result's elided origin is every reference parameter
(GENERATORS G7, §11 Q4, "elided means every reference parameter, as for a projection"), which is how the ABI already
reads it (`_result_may_point_into_params`, `src/types/utils.yo`) and how the verifier lane `v0290/s1-vpin` reads it
(`_mut_param_kept_by_result`).

## Fix

`v0290/gen-loan`:

- `note_opaque_result_origins` (`src/types/utils.yo`): when a callee's type takes a parameter its result's elided
  origin names (a reference, or a by-value parameter whose type carries an origin, O2's union), every opaque value
  `Impl(...)` its result type holds (the result itself, a struct's or an enum's type argument, a tuple field; bound to
  neither a `Fn` trait nor `Future`, `_is_opaque_iterator_like_result`) is recorded by its `SomeT` id, and
  `type_carries_origin` answers true for it. The id is the declaration's, shared by every copy of the result type,
  so the call's resolution-stamped type, a holder copied from the binding and the `for` cursor over it all carry it.
- `note_opaque_call_result` (`src/evaluator/utils.yo`), called from `evaluate_function_call` on both of its paths
  before anything reads the call's type, applies it with the callee type `projection_call_callee_type` reads.

From there the existing machinery does the rest: `bind` freezes `origin_of(call)`, R-CALL over the arguments with
an elided origin (every `&`/`&mut` lend, each with its marker's mode), so `ys := xs` is E0911 while `q` lives, and a
binding that ends before the move passes. A `&` argument is frozen read-only (`xs.push(…)` while the generator lives
is E0911), as G7 says.

What changes besides the reproducer, all as G7 says: such a result is not `Escapable` (`io.spawn` of a task that
captures it, `Rc.new(...)` of it: E0909), and returning one that borrows a local is E0912. A function that takes no
reference parameter is unaffected (`countdown(n : i32)`'s boxed recursion, `Box.new(...)` of its result).

Not covered here, filed: a generator written in the function that uses it does not freeze what its capture list
borrows (`issues/fixed/2026-12-15-a-local-generator-does-not-freeze-the-places-its-capture-list-borrows.md`), and a call of
a function returning `Option(Impl(Iterator(...)))` is an internal compiler error at codegen
(`issues/2026-12-15-a-call-of-a-function-returning-an-option-of-an-impl-iterator-is-an-internal-compiler-error.md`),
so the `Option` twin is tested at check time only.

## Tests

- `tests/generators.test.yo`: "a generator result keeps its `&mut` argument's loan (G7, E0911)" (the reproducer's
  move and a read while the generator lives), "a generator inside an Option result keeps its `&mut` argument's loan",
  "a generator result freezes its `&` argument", and "a generator result's loan ends at its last use" (the borrow
  ends before the move; it runs). The first fails on the base stage 1 (the expected error is not raised).
- `tests/origins/unsound/g7-generator-result-mut-argument.yo` and its `-pos` control,
  `g7-generator-in-option-result-mut-argument.yo` (`scripts/origins-unsound.sh`).
- `tests/generators/corpus.tsv`: the rows whose `today` verdict this changes (see the PR).
