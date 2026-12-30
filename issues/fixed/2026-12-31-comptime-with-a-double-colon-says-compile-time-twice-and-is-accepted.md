# `comptime(x) :: v` says compile time twice and is accepted

**Severity:** S3 — no wrong program: one spelling too many for a constant.

**Status:** FIXED in v0.2.99. Found 2026-12-30 with the released v0.2.97, in an audit of every use of `::` and `:=`; the code at the sites named is the same at `253790f0e2`.

**Program:**

```yo
{ println } :: import("std/fmt");
A :: usize(3);
comptime(B) := usize(3);
comptime(C) :: usize(3);
(comptime(D) : usize) = 3;
main :: (fn() -> unit)({
  (xs : Array(i32, A)) = [1, 2, 3];
  (ys : Array(i32, B)) = [1, 2, 3];
  (zs : Array(i32, C)) = [1, 2, 3];
  (ws : Array(i32, D)) = [1, 2, 3];
  println(`${xs.len() + ys.len() + zs.len() + ws.len()}`);
});
export(main);
```

**Output:** accepted; prints `12`.

**Expected:** three spellings, each saying "compile time" once: `A :: v`, `comptime(B) := v`, and the typed
`(comptime(D) : T) = v`. The marker of `comptime(C) :: v` adds nothing to `::`; it is E0009 with the repair `C :: v`.

**Cause:** `src/evaluator/exprs/initialization-assignment.yo:3018`: a `comptime(name)` on the left makes the
binding compile time under either operator.

**Planned repair (v0.2.99):** the E0009 above.

## Repair

`comptime(C) :: v` and `comptime(mut(C)) :: v` are E0009, with the repair `C :: v` and `mut(C) :: v`. `comptime(C) := v`
stays: the left side says that the name is compile time.

Test: `tests/typed-binding-forms.test.yo`.
