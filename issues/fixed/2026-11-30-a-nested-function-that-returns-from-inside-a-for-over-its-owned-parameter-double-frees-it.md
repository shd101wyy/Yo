# A nested function that returns from inside a `for` over its owned parameter double-frees it

**Severity:** S1 — memory corruption in safe code: a function defined inside another function's body, which iterates its owned `ArrayList` parameter with `for` and returns from inside the loop, frees the list twice.

- Filed: 2026-11-30, found by lane e0b (ERRORS_AS_VALUES E-0b) while writing `tests/contracts-every-return.test.yo` (a test body is such an enclosing function). Independent of contracts: no `ensures` is involved.
- Status: fixed (lane s1-forret, 2026-11-30).

## Reproducer

`issues/repros/2026-11-30-a-nested-function-that-returns-from-inside-a-for-over-its-owned-parameter-double-frees-it.yo`:

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections");
main :: (fn() -> unit)({
  first_small :: (fn(xs : ArrayList(i32)) -> (r : i32))({
    for(xs, x => {
      if(x <= i32(10), {
        return(x);
      });
    });
    i32(0)
  });
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(50));
  xs.push(i32(7));
  println(`first_small = ${first_small(xs)}`);
});
export(main);
```

`yo compile … --sanitize address --allocator system` (v0.2.81, its bundled std, 2026-11-30), run:

```text
SUMMARY: AddressSanitizer: double-free
```

The same `first_small` at module level prints `first_small = 7` with no ASan report, and so does the nested one without the `return(x)` inside the loop.

## Root cause

Not the `for` and not the parameter's own drop plan: the enclosing function's. A block's scope-end drop of an owned local that is moved later (here `main`'s `xs`, moved by `first_small(xs)`) is also attached to every `return`/`unwind` that lies before the move, by the early-return-only drop walk in `src/evaluator/exprs/begin.yo` (`_m3_attach_to_returns`). The walk must stop at a nested function, whose `return` leaves a different C function; `_is_function_boundary_for_early_drop` recognized a definition only when its callee was the `fn(...)` call itself. A definition with a result type, `(fn(xs : ArrayList(i32)) -> (r : i32))(body)`, parses with an `->` infix call as its callee (`fn(...)` is that call's left operand), so the walk entered `first_small`'s body and attached `main`'s `___drop(xs)` to the `return(x)` there.

At that `return` the evaluator's gate looks the name up in the nested body's environment and finds `first_small`'s parameter `xs` (a parameter, so initialized; `main`'s move comes later in the source, so "before the move"), and codegen resolves the C name to the parameter too: the early return emitted `drop(&xs)` on the parameter, which the `for` had already moved into its iterator, and then dropped the iterator, which owns the same buffer. Renaming either `xs` made the program pass. With an enclosing local of another name the attached drop is filtered out later (the name is not in the nested C function's scope), so only a nested function with a parameter or local named like an enclosing local moved after the definition was hit, whether the enclosing local is declared before or after the definition.

## Fix

`_is_function_boundary_for_early_drop` also stops at a callee that is `fn(...) -> R` (an `->` call whose left operand is a signature head: `fn`, `ctl`, `unsafe_fn`, `Fn`, `FnOnce`, `FnMut`), through two small predicates `_is_fn_signature_head` and `_is_fn_signature_with_result`. The predicate is shared by the loop-exit walk (`_m3_attach_to_loop_exits`) and the argument-move-region walk, which had the same blind spot.

## Test

`tests/nested-fn-early-return-drop.test.yo`: a `Drop` counter over an `ArrayList` of three items, for a nested function returning from an `if` inside the `for` (the enclosing `xs` declared after the definition, and declared before it), returning from a `match` arm inside the `for`, the module-level function, and a nested function that never returns early. Before the fix the three nested early-return cases abort under ASan with `AddressSanitizer: attempting double-free` (v0.2.81 seed); after it all five pass. The `for` case of `tests/contracts-every-return.test.yo` is back in its test body.
