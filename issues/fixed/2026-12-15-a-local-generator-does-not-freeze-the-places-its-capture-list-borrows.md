# A local generator does not freeze the places its capture list borrows

**Severity:** S1 — safe code moves and drops a list while a generator bound in the same function still holds a `&mut` borrow of it; the generator then writes freed memory (AddressSanitizer: heap-use-after-free).

Found 2026-12-15 by lane `v90-gen-loan` (Claude Opus 5.5) beside
`issues/fixed/2026-12-15-a-generator-functions-result-does-not-keep-its-mut-arguments-loan.md`, whose fix covers a
generator that a CALL returns (an opaque `Impl(...)` result) and not one written in the function that uses it.
Reproduced on the stage 1 of develop `6619f383e` built by the v0.2.88 seed.

## Reproducer

`issues/repros/2026-12-15-local-generator-capture-move.yo`:

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections");
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(1));
  g := gen({ &mut xs }() => {
    xs.push(i32(42));
    yield(i32(xs.len()));
  });
  ys := xs;
  drop(ys);
  for(g, v => {
    println(&v);
  });
});
export(main);
```

`yo check` accepts it. Compiled with `--sanitize address` and run:

```text
==553390==ERROR: AddressSanitizer: heap-use-after-free on address 0x7c1ff63e0014 at pc 0x5555556774a5 bp 0x7bfff3ffe810 sp 0x7bfff3ffdfd0
SUMMARY: AddressSanitizer: heap-use-after-free
```

The same holds when the capture is a reference binding (`b := &mut xs; g := gen({ b }() => { b.push(…); … });`):
`b`'s loan ends at the capture, and nothing keeps `xs` frozen while `g` lives. The closure form of the same program,
`(mut(f) : Impl(FnMut() -> unit)) = ({ &mut xs }() => { xs.push(i32(42)); }); ys := xs; f();`, is E0910.

## Root cause

A closure's capture-list borrows live on its capture struct (`register_capture_borrows`), so the binding of the closure
is second-class and freezes them (E0910). A generator value is typed by the struct `gen@…` that `_new_gen_type`
(`src/evaluator/builtins/gen.yo`) writes, which has no fields: the capture struct's borrows are not reachable from it
(`collect_type_borrows` finds none), and the elided origin argument `_new_gen_type` gives a borrowing generator is not
present in this case (`yo check` with `YO_DEBUG_N2B=1` shows no `bind g`, so `type_carries_origin` of the
generator's type is false at the binding). GENERATORS G7: "A binding freezes those places until the generator's last
use". The design of how a generator carries its captures' origins is the open question
`issues/questions/2026-12-10-how-does-a-borrowing-generator-carry-its-origin.md` (option A: the origin on the opaque
value; for a local generator, on the generator's own type).

The same gap lets `Rc.new(items(&xs))` through (`tests/generators/corpus/gen-borrowing-in-rc`, still `ACCEPT`) after
the call-site fix: the call's type now carries the origin, but `Rc.new`'s `where(V <: Escapable)` is judged at `V`
bound to the call's resolution, the generator's own type, which carries none (the same bound on `xs.iter()`'s
`ArrayListIter(i32, origin(p))` is E0909).

## Test

`tests/origins/unsound/` gets the reproducer with `// expect: E0911` (or E0910, as the closure form) and a positive
control whose last use of `g` precedes the move; `tests/generators/corpus/gen-borrowed-place-written` covers the
`&` variant through a call.

## Fix

Fixed 2026-12-16 on `v0290/gen-capture` (stacked on `v0290/gen-loan`), by GENERATORS G7's rule for a borrowing
future: a generator's value carries the origins of its borrowing captures, so the existing machinery for an
origin-carrying value (`bind`'s freeze, `return_check`, the `Escapable` bound) applies to it unchanged.

- `capture_borrow_origin` (`src/evaluator/utils.yo`) reads the borrows the closure's capture struct records
  (`collect_type_borrows`): a `{ &mut xs }` or `{ &s.items }` entry, the places a captured reference binding refers to
  (`{ b }`, R-CAP-1), and a borrow a captured value holds. It gives them as places in the scope that writes the `gen`,
  each in its entry's mode. `evaluate_gen` and `evaluate_coro` record that set as the value's origin
  (`_gen_value_origin`, `ExprInfo.origin`), so `g := gen(...)` freezes those places until `g`'s last use.
- `_captures_borrow` (`src/evaluator/builtins/gen.yo`) also counts the borrows the capture struct records, not only a
  field whose type carries an origin. A capture-list borrow is a mode, so its field is a pointer, and before the fix
  only a by-value field could give the generator's type its elided origin argument. `_may_capture_borrow` counts a
  borrow entry for the generator a recursive call makes. The generator's own type now carries an origin, so it is not
  `Escapable`: `Rc.new` or a box of a borrowing generator is E0909, and so is a spawn of a future that captures one. A
  sub-generator borrowing a body's local is walked as a borrow across a `yield` (E0942).
- A generator's `Drop` is the compiler's (`__yo_gen_drop`). It drops what the frame owns and reads through no
  capture, so it uses the origin's roots only through a frame value that reaches such a drop
  (`note_gen_drop_uses_roots`, read by `nominal_drop_uses_roots`). Without this, every binding of a borrowing generator
  kept its loans to the end of its scope (O-4): a write to a borrowed place after the generator's last use was E0911.
- A generator that borrows a parameter, bound and then returned (`g := gen({ ys : &mut xs.* }() => …); g`), or returned
  from a function with an `ensures` (whose checked exit binds the result to a hidden name), was E0912 once its value
  carried the origin. Two older bugs caused it, and both are fixed here:
  `issues/fixed/2026-12-16-a-holder-of-a-parameters-lend-cannot-be-returned-by-its-name.md` and
  `issues/fixed/2026-12-14-an-ensures-on-a-function-returning-a-mut-holder-is-e0912-on-the-hidden-result.md`. The
  spec fixture `yields-mut-param-generator`'s `h` is that shape.

Verdicts: the reproducer, the `{ b }` form and a coroutine's `{ &mut log }` are E0911. A borrowing local generator
returned is E0912, and one bound to a block result that outlives the place is E0911. A boxed one is E0909, and so is
`Rc.new(items(&xs))` (`gen-borrowing-in-rc`). `gen-sub-generator-borrows-local` is E0942. A `for` over a `gen` temporary
freezes the places it borrows for the loop.

Tests: `tests/generators.test.yo` ("G7 where a generator is written"), and `tests/origins/unsound/g7-local-generator-*`
(four programs with a `-pos` control each). Corpus: `gen-borrowing-in-rc` and `gen-sub-generator-borrows-local` hold
their expected verdicts, and their deferrals are dropped.
