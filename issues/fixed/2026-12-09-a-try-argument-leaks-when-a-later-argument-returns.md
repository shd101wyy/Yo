# A `try` argument leaks when a later argument returns

**Status: FIXED** (closed 2026-12-30). Fixed in the tree of v0.2.97: the first value is dropped once in every row of the table. Checked 2026-12-30 with a type that counts its drops: "a `try` argument is dropped once when a later argument returns" in `tests/try.test.yo`.

**Severity:** S2. In `.Ok(P(a : try(f()), b : try(g())))` the first `try`'s value is evaluated into a temporary,
then the second `try` returns its `Err`: nothing drops the temporary (LeakSanitizer: one leak per exit, the size of
the first value). The same holds for a plain call, `two(try(f()), try(g()))`. A bounded leak on the error path only,
with no use-after-free or double free. Pre-existing: a develop `222ebd066`-era stage-1 leaks the same way.

Found 2026-12-09 by the RM-3 lane (`plans/reference/REMOVE_MACROS.md`): the written `FromJson` impls that replace
the JSON derive rules decoded every field inside the constructor call, and `tests/encoding/json.test.yo`'s "a
written decode of a missing field errors" failed its leak check. The test now binds each field first.

## Reproducer

`issues/repros/2026-12-09-a-try-argument-leaks-when-a-later-argument-returns.yo`:

```yo ignore
_get :: (fn(ok : bool) -> Result(String, String))(
  cond(ok => .Ok(`hello world, a heap string`), true => .Err(`no`))
);
P :: struct(a : String, b : String);
_make :: (fn(ok_b : bool) -> Result(P, String))(
  .Ok(P(a : try(_get(true)), b : try(_get(ok_b))))
);
```

```text
$ yo compile repro.yo --sanitize address --allocator system -o t && ./t
==…==ERROR: LeakSanitizer: detected memory leaks
SUMMARY: AddressSanitizer: 26 byte(s) leaked in 1 allocation(s).
```

## The family

| Shape (`_get(false)` is the `Err`) | Verdict |
| --- | --- |
| `P(a : try(_get(true)), b : try(_get(ok_b)))` | leak |
| `P(a : try(_get(true)), b : cond(ok_b => s(), true => { return(.Err(…)); }))` | leak |
| `_two(try(_get(true)), try(_get(ok_b)))` (plain call) | leak |
| `P(a : s(), b : try(_get(ok_b)))` (a call as the first argument) | clean |
| `P(a : match(_get(true), .Ok(x) => x, .Err(e) => { return(.Err(e)); }), b : try(…))` | clean |
| `a := try(_get(true)); P(a : a, b : try(_get(ok_b)))` (a named local) | clean |

Only a `try` in an earlier argument leaks; the exit in the later argument can be any `return`.

## Root cause

The fixed `issues/fixed/2026-11-11-a-temporary-argument-leaks-when-a-later-argument-returns-continues-or-unwinds.md`
mechanism, for a shape its fix does not reach. `_m3_operand_moves_variable` (`src/evaluator/exprs/begin.yo`)
recognizes the temporary an argument's value was minted into by comparing the temporary's `initialized_at_token`
with the argument's own token. `try(op)` expands (`src/evaluator/builtins/try.yo`) to a block whose every node is
re-minted at `_token_after(&_last_token_in(&op, &tok), "try")`, the position just past the operand, not at the
`try` token. The temporary holding the expansion's value (`_file____home_temp_…244` in the emitted C) is therefore
minted at a token the argument does not spell, `_m3_first_arg_after_move` finds no earlier argument that moved it,
and the later argument's `return` counts as after the move: the C returns without dropping it.

```text
{ /* first try's expansion */ … _tmp244 = _tmp243; }
{ /* second try */ …
    return _tmp172;            /* _tmp244 is never dropped */
}
size_t n = _two(_tmp244, _tmp174);
```

## Fix direction

Let `_m3_operand_moves_variable` match a temporary minted for a `try` argument's expansion: compare against the
expansion's token (try.yo records the expansion per call id in `g_try_expansions`), or compare the temporary's
minting token with the argument's token bounds when the argument is a builtin call that expands. The effect-escape
path (`_m3_note_arg_move_region`) uses `_m3_first_arg_after_move` and is covered by the same change.

## Test

With the fix, `tests/try.test.yo` gains "a `try` argument is dropped when a later
argument returns", with the struct literal and plain call forms, run under the leak check; the reproducer above
becomes its positive case.

## Update 2026-12-27: YIR's leak rule names it

The YIR validator reports this leak as V8, once for each pair of an earlier
`try` argument and a later one that can leave: three `try` arguments give three
reports. The 45 V8 reports of `src/evaluator/builtins/build.yo:1006`
(`evaluate_yo_build_functions`) are calls of this shape, such as
`_build_new_artifact(try(...), try(...), ...)`. They are true reports, not
faults of the lowering, and go when this is fixed.
