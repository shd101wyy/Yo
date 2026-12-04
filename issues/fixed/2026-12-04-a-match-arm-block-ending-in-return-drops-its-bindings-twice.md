# A `match` arm block that ends in `return(…)` drops its binding and its locals twice

**Severity:** S1 — a double free / heap use-after-free in ordinary code, no `unsafe`, with no diagnostic. It reaches every consuming `match` whose arm is a block ending in `return(…)` without a `;` after it, which `yo fix --errors-as-values` writes for every converted handler (`.Err(err) => { …; return(V) }`).

- Filed: 2026-12-04 by lane v84-e3bc (ERRORS_AS_VALUES E-3c), reduced from `tests/http/http-limits.test.yo` "a redirect chain over the cap throws TooManyRedirects" on the E-3c branch.
- Status: fixed on `v0284/fix-arm-return-drop` (`src/codegen/exprs/match.yo`, `generate_case_body`).

## Reproducer

```yo
{ println } :: import("std/fmt");
pick :: (fn(r : Result(i32, Box(i32))) -> bool)({
  _x := match(
    r,
    .Ok(v) => v,
    .Err(err) => {
      println(&err.*);
      return(true)
    }
  );
  false
});
main :: (fn() -> unit)({
  println(pick(.Err(Box.new(i32(7)))));
});
export(main);
```

`yo compile tmp/fixme.yo --sanitize address -o fixme && ./fixme` (v0.2.83):

```text
7
==1691790==ERROR: AddressSanitizer: attempting double-free on 0x70e3c43e0010 in thread T1:
SUMMARY: AddressSanitizer: double-free asan_malloc_linux.cpp.o in free.part.0
```

The emitted C of the `.Err` arm:

```c
    bool _file____home_temp_27475172907353271650 = true;
    // Drop local variables before early return
yo_id_4683339436075136311000046(&(__yo_v_err));
yo_id_4683339436075136311000046(&(__yo_v_err));
    return _file____home_temp_27475172907353271650;
```

The same block with `return(true);` (a `;` after it) frees `err` once; so does
a bare arm `.Err(err) => return(true)`, and a `cond` arm block ending in
`return`. A local declared in the arm block (`t := Box.new(…)`) is freed
twice the same way.

## Cause

`generate_case_body` (`src/codegen/exprs/match.yo`) puts the arm block's
deferred drops (the consuming binding's arm-end drop and the block's own
scope-end drops) on `context.pending_deferred_drops`, generates the block's
statements, generates the final expression, then flushes the block's drops.
When the final expression is `return(…)`, `generate_return_statement`
(`src/codegen/exprs/return.yo`) emits the pending drops ("Drop local
variables before early return") and hands back the text `return <value>`,
which the arm's caller emits afterwards. The final flush ran between the two,
so every drop on the arm's list was emitted a second time, before the
`return`. With a `;`, the block's final expression is the synthesized `()`:
the return is a statement, emitted at once, and the flush after it is dead
code. The pending path does not record what it emits in
`emitted_deferred_drop_ids` (the fallthrough path of a branch that returns
still needs those drops), so nothing stopped the second flush.

## Fix

`generate_case_body` skips the arm block's final flush when the block's last
expression is a `return(…)` call: the return has released the arm's drops on
the only path that leaves the block.

Regression test: `tests/shadowed-binding-early-return-drop.test.yo`, "a
consuming arm block ending in return releases its binding once" (fails with
exit code 256 under ASan before the fix).
