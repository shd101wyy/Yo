# An unused import is not reported, while an unused local is

**Severity:** S3 — a quality gap: dead imports accumulate silently, and an agent that deletes the code that used an import has no signal that the import is now dead.

**Status:** OPEN. Found 2026-12-17 (`plans/backlog/SILK_ADOPTION_CANDIDATES.md` §8, F4 and SK13, probe `p2`). Silk warns on an unused import; Yo warns on unused locals only.

## Reproducer

`issues/repros/2026-12-17-an-unused-import-is-not-reported.yo`:

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
{ HashMap } :: import("std/collections/hash-map");

count :: (fn(xs : &mut ArrayList(i32)) -> usize)(xs.len());

main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(1));
  unused := i32(5);
  println(`${count(&mut xs)}`);
});
export(main);
```

```
$ yo check tmp/fixme.yo --std-path ./std
warning: unused variable `unused`
   --> fixme.yo:10:3
   |
10 |   unused := i32(5);
   |   ^^^^^^
help: prefix the name with `_` to silence this warning
...
check: fixme.yo — evaluator OK
```

rc 0. Expected: a second warning for `HashMap` on line 3, silenced the same way or repaired by deleting the name from the destructuring.

## Root cause

The `unused variable` warning is the D15 walk at the end of a block's evaluation (`src/evaluator/exprs/begin.yo:3092`: "its initialized locals that no identifier expression ever evaluated THROUGH"): it looks at the block frame's locals. A top-level `{ HashMap } :: import(...)` binds in the module environment, not in a block frame, so the walk never sees it, and nothing else records whether a module-level name was read. (Read from the code, not instrumented.)

## Fix direction

Record the use of each imported name where an identifier resolves to it, and warn per unused name at the end of the module's evaluation through `emit_warning` (`src/diagnostics.yo:78`). Three cases need a rule before it ships: a name used only in a type position, a name re-exported with `export(...)`, and a name used only through a `derive` or a trait impl found by lookup. A census of how many imports in `std/` and `src/` the warning would fire on comes first, because each one is then a warning in the tree's own build.

## Test

Lands with the fix: a CLI case on the repro with the warning golden, and a `tests/` case for each of the three rules above. The repro under `issues/repros/` is the failing case until then.
