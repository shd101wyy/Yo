# The prelude's `Rc`, `Box` and `Deref` doc comments still say `.` reaches a payload member through a handle, and that `b.clone()` is E0616

**Severity:** S3 — documentation: three doc comments in `std/prelude.yo` describe the member forwarding that VERDICTS-73 F2 removed, so the prelude says the opposite of E0623, of the manual and of `.github/instructions`.

Found 2026-11-29 while gating VERDICTS-78 Q2 (lane v81-display-q2) on `wip/v0281-display-pr2` `4363e0126` (develop `5cc23fb6f`); the same lines are on develop `5eeb75136`.

## Symptom

`std/prelude.yo`, line numbers at `4363e0126`:

- the `Rc` doc, 9819–9820: "`w.*` names the payload, and `w.field` / `w.method()` reach it through auto-dereference (`Deref`)".
- the `Box` doc, 10226–10227: "`Box.clone(&b)` is a deep copy … (`b.clone()` is E0616: the payload has a `clone` of its own)", and 10229–10230: "`w.field` / `w.method()` reach it through auto-dereference (`Deref`)".
- the `Deref` doc, 11038–11041: "`w.field` and `w.method()` on a handle whose own members lack that name mean `w.*.field` and `w.*.method()`; a name both have is E0616 (decision 32)".

Since F2, `.` never reads through a handle. `b.clone()` and `r.clone()` are the handle's own `clone` and compile:

```yo
{ assert } :: import("std/assert");
{ String } :: import("std/string");
main :: (fn() -> unit)({
  b := Box.new(i32(3));
  r := Rc.new(String.from("a"));
  c := b.clone();
  r2 := r.clone();
  assert(c.* == i32(3), "a new cell holding a clone of the payload");
  assert(ref_count(r) == usize(2), "the Rc's clone shares the cell");
});
export(main);
```

and a payload member reached with `.` is E0623:

```yo ignore
  r := Rc.new(String.from("a"));
  n := r.len();
```

```text
error[E0623]: `r` has type `Rc(String)`, which has no member "len"; its payload `String` has one. `.` does not read through a handle.
help: write `r.*.len(...)`: `r.*` names the payload (`yo fix` applies this)
```

(Tree-built binary from `2ade8a8b0`, v0.2.80-71; the seed gives the same two outcomes.)

## Root cause

The three comments were last written for decision 32's ambiguity (`issues/fixed/2026-11-21-std-docs-show-b-clone-for-a-box.md` records that pass). VERDICTS-73 F2 replaced forwarding with E0623 in the evaluator, the manual and the instructions; the prelude's doc comments were not revisited.

## Suggested fix

Say what F2 made true: `w.*` is the payload and a member of the payload is reached only through it (`w.*.field`, `w.*.method()`, E0623 otherwise); `b.clone()` and `r.clone()` are the handle's own `clone`; a handle's `Display`, `Debug`, `Eq`, `Ord` and `Hash` are the handle's own impls, by payload (`docs/en-US/TRAITS.md`, "A handle is a value in its own right"; `.github/instructions/yo-design.instructions.md`, the handle section). The `Deref` doc's "owner" bullet (11042–11046: "a member only the view has forwards through `.*`") describes `Array(T, N)` and unsized owners, not the three handles, and should be checked in the same pass.

No test: nothing compiles a doc comment.
