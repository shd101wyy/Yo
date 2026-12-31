# A module evaluated again in one process reports a false E0911 at a `&mut` borrow

**Severity:** S2 — `yo fix` stops after its first repair in a file that holds a live-range-checked `&mut` borrow: the next pass rejects the correct program with E0911, prints "no machine-applicable repair was available" and exits 1.

**Still there** (2026-12-31, yo-b1d): `yo fix r.yo` applies one repair, then reports no machine-applicable repair and exits 1.

Filed 2026-12-22 by the `v93-p5` lane, with the v0.2.91 compiler (the lane's stage 1 does the same). `yo lsp` re-evaluates an
edited document through the same `mm_invalidate_document`; not tried there.

## Reproducer

`r.yo`:

```yo
{ String } :: import("std/string");
takes :: (fn(s : &str) -> usize)(s.len());
main :: (fn() -> unit)({
  mut(seen) := i32(0);
  s := String.from("x");
  p := &mut seen;
  p.* = i32(3);
  p.* = i32(4);
  n := takes(&s);
  consume(n + usize(seen));
});
export(main);
```

`yo fix r.yo`:

```text
fix: r.yo:9:14: lend the text as a `&str`: s.as_str()
fix: r.yo has errors, but no machine-applicable repair was available — run `yo check r.yo` for the diagnostics
fix: applied 1 repair(s) in 2 pass(es)
```

`yo check r.yo` accepts the repaired file. The second pass's diagnostic (`YO_DEBUG_FIX=1`, on the twin whose `&mut` borrow is
the capture `{ &mut seen }` of a closure `note`):

```text
Cannot read `seen` here: `note` borrows `seen` with `&mut` and is still live, and a `&mut` borrow is exclusive: while it is live, `seen`, the places inside it and the places containing it are reached only through `note`.
```

A `&` capture in the same place repairs in two passes with rc=0.

## Likely cause

Not confirmed. `mm_invalidate_document` (`src/module-manager.yo`) purges the registries by owner before a changed module is
read again, and none of its purges names the local-borrow loan records (`src/evaluator/utils.yo`). A `&mut` record of the
first pass that survives would meet the second pass's accesses at the same source positions.
