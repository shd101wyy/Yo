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

## Root cause (to confirm)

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
