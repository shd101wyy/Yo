# A field read of a holder over `static` is said to hold the constructor's own origin (E0923)

**Severity:** S2: a right program is refused.

- Filed: 2026-12-23, from the probes for VERDICTS-135. Status: fixed in v0.2.100; the same on develop 29e52ed805 (2026-12-25). Run on a build of develop 839773d6e6 with the S1 fix of `issues/fixed/2026-12-23-a-field-of-a-second-generic-instance-names-the-first-ones-origin.md`.

## Reproducer

```yo
{ println } :: import("std/fmt");
S :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(o : Option(&(i32, p))));
(mut(g) : Option(&(i32, static))) = .None;
stash :: (fn(s : S(static)) -> unit)({
  g = s.o;
});
main :: (fn() -> unit)({
  stash(S(static)(o : .None));
  println(`${g.is_some()}`);
});
export(main);
```

```text
error[E0923]: Cannot keep this value in `g`: its type is declared over the empty origin `static` (`Option(&(i32, static))`), which holds only values that borrow no place, and the value holds `p`.
```

`p` is the origin parameter of the constructor `S`. The instance is `S(static)`, so `s.o` holds static references only. The read `h.o` of a local `S(static)` is refused in the same way.

## Root cause

Not looked into in full. A field's type keeps its constructor's parameters (`o : Option(&(i32, p))`), and the check of a `static` slot reads the names of that type without putting in the instance's arguments, as the other readers do (`_field_read_instance_names`, `src/evaluator/utils.yo`).

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted. `main` above lends the `mut` module-level `g` to `is_some`, which is E0916 by rule; the test copies it into a local first.

Test: `tests/origins/accepted/a-field-of-a-holder-over-static-is-said-to-hold-the-constructors-own-origin.yo`, and the refused twin `tests/origins/unsound/a-field-of-a-holder-over-static-is-said-to-hold-the-constructors-own-origin-local.yo`.
