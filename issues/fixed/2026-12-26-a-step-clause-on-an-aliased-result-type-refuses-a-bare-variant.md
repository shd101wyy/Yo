# A `yields` or `completes` clause on an aliased result type refuses a bare variant

**Severity:** S2 (a valid program does not compile; adding a contract breaks its body)
**Status:** FIXED 2026-12-26 on `v0295/coro-alias-result`
**Found:** 2026-12-26, by the CLI case `contracts-runtime-coro-completes-fails-at-each-exit` on the joined branch

## Reproducer

```yo
E :: enum(Bad);
Steps :: Iterator(Item := Result(i64, E));
f :: (fn(n : i64, ensures(yields(g, r => match(&r, .Ok(v) => (v.* >= i64(0)), .Err(_) => true)))) -> (g : Impl(Steps)))(
  gen({ n }() => {
    yield(.Ok(n));
  })
);
export(f);
```

```
error: Failed to infer enum variant type.
  --> g1.yo:5:11
```

With `Impl(Iterator(Item := Result(i64, E)))` written out, or without the
clause, the same body compiles. v0.2.94 refuses it too.

## Cause

The check binds the yielded value (or the result) before it reads it, at the
type the declared result spells: `_step_type_expr` looked for `Item := T` in the
result type as written. An alias does not show it, so the binding had no type
and a `.Ok(x)` in it had none to take.

A coroutine's result had escaped that, because `x := .Err(e); …; return(x)`
takes its type from the `return(x)`. Since the checks of an exit moved into the
`return`'s value (`2026-12-24-an-ensures-at-a-return-is-checked-before-the-bodys-drops-run.md`)
there is no such `return(x)` any more.

## Fix

Where the written result type does not show the type, it is the one the slot of
the `gen` or `coro` gives (`__yo_step_type`), as it already was for an arrow
function.

## Test

`tests/contracts-aliased-step-types.test.yo`; the CLI case above.
