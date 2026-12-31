# A `return` in the guard of a consuming `match` leaks the scrutinee

**Severity:** S2: a valid program leaks the matched value each time the guard leaves the function.

**Status: FIXED** (v0.2.99), see "Fix".

**Found:** 2026-12-24, by the YIR lane `match`, while asking which drops an exit inside a guard owes.

## Reproducer

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
pick :: (fn(o : Option(String), go : bool) -> i32)(
  match(
    o,
    (
      .Some(s) && {
        if(go, {
          return(i32(7));
        });
        s.len() > usize(3)
      }
    ) => i32(s.len()),
    .Some(_) => i32(1),
    .None => i32(0)
  )
);
main :: (fn() -> unit)({
  println(`${pick(.Some(String.from("abcdefghijklmnopqrstuvwxyz0123456789")), true)}`);
});
export(main);
```

`yo check` exits 0. Compiled with a develop build of 2026-12-23, `--optimize 0 --sanitize address`, and run:

```text
==3801129==ERROR: LeakSanitizer: detected memory leaks
Direct leak of 36 byte(s) in 1 object(s)
SUMMARY: AddressSanitizer: 36 byte(s) leaked in 1 allocation(s).
```

With `go` false nothing leaks.

## Root cause

A by-value `match` moves its scrutinee before any arm is tried (`_decide_match_mode`, `src/evaluator/exprs/match.yo`),
so `o` is on no drop list of an exit after that. The arm's bindings own their parts only once the arm is selected
(`_own_all`, after the guard), so the guard's `return` finds no owner either: between the two, nothing owns the value.
The builder of the lowered form reads the same lists, so its body has the same leak, and rule V8 reports it.

## Fix

Once a consuming arm is selected, its parts (the bindings, the cells the pattern looks through, the parts it leaves out)
are attached as drops to each exit inside its guard (`attach_guard_exit_drops`, `src/evaluator/exprs/begin.yo`):
`return`, `try`, `break` and `continue`. The lowered form binds the parts the pattern leaves out before the guard too, and gives them back
with the others when the guard fails (`_run_arm`, `src/evaluator/yir-build/match.yo`).

Tests: `tests/match-guards.test.yo`.
