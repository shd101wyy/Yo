# A binding of a consuming `match` in a coroutine body is dropped after a `yield`, reading a dead argument

**Severity:** S1 — accepted programs run a `Drop` against a world the consumer lent for an earlier resume (ASan: `stack-use-after-scope`).

**Status: FIXED** on `v0289/coro` (round 2 of the C-1 review fixes, 2026-12-14), before C-1 merged; verified on the round-2 stage 1 (`v89-coro-logs/r2-s1.yo`, built from `cc39cabc9`).

Found by the second reader of `v0289/coro` (`824cfc4e3..48d51b027`, finding F-C); confirmed on the round-1 stage 1 (`v89-coro-logs/fx-s1.yo`, built from `53a7db573`).

## Symptom

`tmp/fixme.yo`:

```yo
{ println } :: import("std/fmt");
World :: struct(load : i64);
Watcher :: struct(w : &World);
impl(
  Watcher,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      println(`drop reads ${self.w.load}`);
    })
  )
);
watch :: (fn() -> Impl(Coroutine(Option(Watcher))(Yield := i64, Return := unit)))(
  coro((first : Option(Watcher)) => {
    match(
      first,
      .Some(h) => {
        yield(i64(0));
        ()
      },
      .None => ()
    );
  })
);
main :: (fn() -> unit)({
  mut(c) := watch();
  {
    w := World(load : i64(7));
    c.resume(.Some(Watcher(w : &w)));
  };
  v := World(load : i64(8));
  c.resume(.Some(Watcher(w : &v)));
});
export(main);
```

```text
==1001864==ERROR: AddressSanitizer: stack-use-after-scope on address 0x7bffb37ff100 at pc 0x5555556cde5d bp 0x7bfff3ffe890 sp 0x7bfff3ffe888
READ of size 8 at 0x7bffb37ff100 thread T1
```

`match(yield(i64(0)), .Some(h) => { yield(i64(1)); () }, .None => ())` fails the same way.

## Root cause

The taint walk (`_taint_walk`, `src/evaluator/builtins/gen.yo`) made each binding of a `match` whose scrutinee carries ρ a ρ-binding, but noted it as having no drop glue. A binding the arm owns is dropped at the arm's end (PATTERN_MATCHING: "A binding the arm still owns at its end is dropped there"), and `_drops_after_node` counts only the drops of keys in `rho_drops`, so that drop was not a use and the binding was dead at the `yield`.

## Fix

A `match` binding's drop glue is read from the binding itself, as the arm's body binds it (`_arm_binding`): a binding of a consuming `match` with drop glue is in `rho_drops`, so its arm-end drop keeps it live across a `yield` in the arm (E0942). A binding of a borrowing `match` is a reference and has none. `_collect_drop_scopes` records the binding's scope (its arm), so an exit inside the arm drops it as well.

## Tests

`tests/coroutines.test.yo`, "a binding a consuming match owns is dropped at its arm's end (C16, E0942)" (both shapes, accepted before the fix) and the positive `watch_some` (the arm drops its binding before the `yield`). The model has no `match` form, so the rows are tests here, not corpus rows.
