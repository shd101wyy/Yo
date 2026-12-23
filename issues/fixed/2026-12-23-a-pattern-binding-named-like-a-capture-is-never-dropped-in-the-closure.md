# A pattern binding named like one of the closure's captures is never dropped

**Severity:** S2 — the value leaks and its `Drop` never runs. No diagnostic.

**Status:** fixed (v0.2.94). **Found:** 2026-12-23 by the `ir-decisions` lane, reading `is_deferred_drop_for_closure_capture`
(`src/codegen/utils/index.yo` :2580) at `177afb9393`; run on `coord-logs/v93/s1/k2-b`.

## Reproducer

```yo
{ println } :: import("std/fmt");
D :: struct(n : i32);
impl(D, Drop(drop : (fn(self : &mut Self) -> unit)(println(`drop ${self.n}`))));
app :: (fn(f : &Impl(Fn(o : Option(D)) -> unit)) -> unit)(f(Option(D).Some(D(n : i32(4)))));
main :: (fn() -> unit)({
  y := D(n : i32(3));
  app(
    &(
      o => {
        k := y.n;
        match(o, .Some(y) => println(`in ${y.n}`), .None => println(`none ${k}`));
      }
    )
  );
  println("after");
});
export(main);
```

Prints `in 4`, `after`, `drop 3`. `drop 4` is missing; with the binding named `z` it is printed after `in 4`.

## Cause

In a closure body every scheduled drop whose target's **name** is in `current_closure_captures` is skipped as the
closure's own. A pattern binding may shadow a captured name (a `:=` local may not), and its drop is skipped with it.

## Fix

`is_deferred_drop_for_closure_capture` also asks where the drop's target is declared: a variable declared inside the
closure's body (a frame level above the closure's own) is not the capture, whatever its name. Test:
`tests/pattern-binding-capture-name.test.yo`.
