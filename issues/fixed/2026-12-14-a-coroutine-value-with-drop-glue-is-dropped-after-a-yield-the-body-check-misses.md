# A coroutine value with drop glue that carries the resume argument's origin is dropped after a `yield`, and C16 does not see the drop

**Severity:** S1 — memory unsafety in a program `yo check` accepts: a `Drop` that reads through the resume argument runs after the consumer's borrow ended and reads freed stack memory (ASan `stack-use-after-scope`).

**Status: FIXED** on `v0289/coro` (the review fixes of 2026-12-14), before C-1 merged.

Found by the second reader's review of `v0289/coro` at `824cfc4e3` (finding F1; question Q2), before C-1 merged.

## Symptom

COROUTINES §3: "Drop is a use. A ρ-value with drop glue still owned at a `yield` is live there", and "an old `x` with drop glue is a crossing local" of `x = yield(e)`. C-1's liveness walk modelled the drop only for a binding a block of the body declares. Three other owners of such a value were missed.

`tmp/fixme.yo` (the parameter):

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
watch :: (fn() -> Impl(Coroutine(Watcher)(Yield := i64, Return := unit)))(
  coro((first : Watcher) => {
    yield(i64(0));
    yield(i64(1));
  })
);
main :: (fn() -> unit)({
  mut(c) := watch();
  {
    w := World(load : i64(7));
    c.resume(Watcher(w : &w));
  };
  v := World(load : i64(8));
  c.resume(Watcher(w : &v));
  c.resume(Watcher(w : &v));
});
export(main);
```

```text
$ yo check tmp/fixme.yo        # 824cfc4e3's stage 1: evaluator OK
$ yo compile tmp/fixme.yo --sanitize address --allocator system -o fixme && ./fixme
==3172466==ERROR: AddressSanitizer: stack-use-after-scope on address 0x7bffb37ff150 at pc 0x5555556ce19d bp 0x7bfff3ffe810 sp 0x7bfff3ffe808
READ of size 8 at 0x7bffb37ff150 thread T1
```

The same with the body `mut(h) := first; h = yield(i64(0)); h = yield(i64(1));` (the old value of `h` is dropped after each `yield` resumes): accepted, and the same ASan report.

A temporary (Q2): `cond((k > i64(0)) => yield(i64(10)), true => yield(i64(11))); yield(i64(12));` at a resume type with a `Drop` keeps the received argument in a temporary to the end of the body's block, across the later `yield`. Measured with `R = Tr :: struct(id : i64)` whose `Drop` prints its id: `drop 201` prints after `after 12`, so with `R = Watcher` that drop reads a world the consumer already freed. (A `yield(e);` statement, and the `yield(e);` in a `for` body, drop it where they resume: `drop 101` before `after yield 0`.)

The opposite input was wrong too: a binding the body moves before the `yield` was still called live, so the repair the diagnostic's own help names was rejected:

```yo ignore
coro((first : Watcher) => {
  h := first;
  drop(h);
  yield(i64(0)); // error[E0942]: `h` is live across this `yield` … (its drop at the end of its scope reads it)
})
```

## Root cause

`_live_before` (`src/evaluator/builtins/gen.yo`) added, at the end of each `begin` block, every ρ-binding with drop glue the block declares (`_declaration … if(c.rho_drops.contains(k) …) drops_here.push(k)`), whether or not the value was still owned there. Nothing else counted as a drop:

- the coroutine's parameter is declared by no statement of the body; codegen keeps it in the frame and drops it at the body's end and at each `return` (`issues/fixed/2026-12-13-a-coroutine-parameter-read-last-in-a-nested-block-is-a-step-local.md`);
- `x = v` was walked as a definition of `x` only (`_set_without(&after, x)`), so the old value's drop after `v` resumes was not a use;
- a temporary the evaluator holds a value in (a statement's call result, a non-discarded `yield`'s received argument) is no binding of the body at all;
- an exit (`return`, `break`, `continue`) drops what is in scope, and the walk ignored it.

## Fix

The walk reads the drops the evaluator scheduled, which are the drops codegen emits, instead of guessing them from declarations:

- each node's `deferred_drop_expressions` (a block's scope-end drops, an arm's drop of a value a sibling arm moves, a statement's temporaries) make their targets live after the node; a value moved before its scope ends has no such drop;
- the parameter is live at the body's end unless it was moved (its `consumed_at_token`);
- `x = v` with `x` a ρ-binding with drop glue makes `x`'s old value live through `v` when the evaluator drops it (`lookup_immediate_old_value_drop`, or the old value's temporary dropped later); the diagnostic names "the old value of `x`" (§2's draft text);
- a temporary that holds a ρ-value is a ρ-value from its expression to its drop (`_taint_walk` notes it, `_rho_temp_key` births it);
- an exit adds the ρ-values with drop glue in scope there and not moved before it (`_drops_at_exit`, over the spans `_collect_drop_scopes` records).

## Tests

`tests/coroutines.test.yo`: "a resume argument with drop glue is live until its drop (C16, E0942)" (the parameter, the assigned binding, the temporary in a `cond` arm; each accepted before the fix) and "a resume argument with drop glue moved before the yield" (rejected before the fix; runs, and each argument's drop reads a live world: 5 + 7 + 7). Corpus rows `coro-arg-param-holder-dropped-after-yield`, `coro-arg-holder-reassigned-at-yield` (neg) and `coro-arg-moved-before-yield` (pos), `scripts/generators-corpus.sh target`.
