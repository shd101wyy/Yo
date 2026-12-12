# A whole module-level binding's assignment skips the static-origin check

**Severity:** S1 (safe code compiles to a use-after-return: ASan reports stack-use-after-return).

**Status:** FIXED (branch `v0289/staticorigin`, 2026-12-12). Found 2026-12-12 by VERDICTS-117 (F15, "Found while
probing" 1) on develop `73b10808a` and the released `yo 0.2.87`.

## The repro

```yo
{ println } :: import("std/fmt");
World :: struct(tick : u64, load : i64);
(mut(G) : Option(&(World, static))) = .None;
fill :: (fn() -> unit)({
  w := World(tick : u64(0), load : i64(41));
  G = .Some(&w);
});
main :: (fn() -> unit)({
  fill();
  println(`${match(G, .Some(w) => w.load, .None => i64(-1))}`);
});
export(main);
```

`yo check` accepts it, and the ASan build (`yo compile tmp/fixme.yo --sanitize address --allocator system`) reports:

```text
==4115896==ERROR: AddressSanitizer: stack-use-after-return on address 0x770dc8aff028 at pc 0x57557b8b0934 bp 0x770e095fecf0 sp 0x770e095fece8
READ of size 8 at 0x770dc8aff028 thread T1
```

The same hole takes every value that holds a place: `G = .Some(first)` of a reference parameter,
`G = cond(c => .Some(&w), true => .None)`, `G = o` for a local `o := Option(&World).Some(&w)`, and
`HH = Holder(r : .Some(&w))` for a module-level struct whose field is spelled over `static`. The declaration form
`(s : Option(&(World, static))) = .Some(first)`, a field write `HH.r = .Some(first)` and a call argument at a
`&(World, static)` parameter were already E0923.

## Root cause

`evaluate_assignment` (`src/evaluator/exprs/assignment.yo`) checks a whole-variable `=` against the target's
origins in one place: O-1's `=` join, `bind_join`, whose static arm (`_static_join_subset_check`) runs VERDICTS-74
rule 2. That block is guarded by `!variable.*.is_module_level()`: no frame owns a module-level place, so the
binding has no loan set to join. Nothing replaced the static arm for a module-level target. The field and element
path checks `_static_value_offense` ahead of its own join (VERDICTS-74 rule 2 "at a field or element write"),
which is why `HH.r = …` was rejected and `HH = …` was not.

A module-level binding's type carries no origin but `static` (E0909 rejects `Option(&World)` at module level), so
the missing check is exactly the static subset check.

## The fix

The whole-variable path checks a module-level, non-comptime target whose type spells `static` at a checked
position with `_static_value_offense`, as the field path does, and rejects an offending value with E0923
(`_static_origin_reject`): "Cannot keep this value in `G`: its type is declared over the empty origin `static`
… and the value holds `w`."

Sibling paths, probed on 0.2.87: a field or element write (`HH.r = …`) and a local over `static`
(`(mut(o) : Option(&(World, static))) = .None; o = .Some(&w)`) were already E0923; a store through `&mut G` is
E0911 or E0916 (a mutable module-level binding has no run-time borrow flag); a `&mut` parameter over `static`
is E0923 at the store. A module-level bare reference binding (`(mut(H) : &(World, static)) = &K`) is not
declarable, so it has no `H = first` case.

## Tests

- `tests/origins/unsound/static-module-level-assign.yo` (the repro), `-param.yo`, `-cond.yo`, `-ctor.yo`,
  `-via-local.yo` (each `// expect: E0923`; each passed `check` before the fix), and the positive control
  `static-module-level-assign-pos.yo` (`G = .Some(&K)` and `HH = Holder(r : .Some(&K))` of an immutable
  module-level `K`, run under ASan).
- `tests/borrow-spelling.test.yo`: `bs_static_global_local` and `bs_static_global_param` (`comptime_expect_error`)
  and "a whole module-level binding over static takes a static value". The batch failed to compile before the fix.
