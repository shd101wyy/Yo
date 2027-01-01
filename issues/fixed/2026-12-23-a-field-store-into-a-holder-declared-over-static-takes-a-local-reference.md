# A field store into a holder declared over `static` takes a reference to a local

**Severity:** S2: a program is accepted that puts a local's reference in a holder whose type says it holds only static values. No unsound program was found.

- Filed: 2026-12-23, from the probes for VERDICTS-135. Status: fixed in v0.2.100; the same on develop 29e52ed805 (2026-12-25). Run on a build of develop 839773d6e6 with the S1 fix of `issues/fixed/2026-12-23-a-field-of-a-second-generic-instance-names-the-first-ones-origin.md`.

## Reproducer

```yo
{ println } :: import("std/fmt");
S :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(o : Option(&(i32, p))));
main :: (fn() -> unit)({
  mut(h) := S(static)(o : .None);
  y := i32(1);
  h.o = .Some(&y);
  match(h.o, .Some(r) => println(r), .None => ());
});
export(main);
```

The same store of the whole value, `h = S(static)(o : .Some(&y))`, is E0923, and so is the field store into a holder over another local, `S(x)`.

What was tried to carry `y` out of its block, with the holder made and filled inside it:

| Use of `h` after `h.o = .Some(&y)` | Result |
| --- | --- |
| returned as `S(static)` | E0912 |
| passed by value to a parameter `S(static)` | E0923, holds `y` |
| assigned to an outer local `S(static)` | E0923, holds `y` |
| read in the block | accepted, and right |
| `g = h.o` into a global over `static`, or in a callee that takes `&S(static)` | refused, but for the wrong reason: `issues/fixed/2026-12-23-a-field-of-a-holder-over-static-is-said-to-hold-the-constructors-own-origin.md` |

The last row is the one to try again when that false refusal is fixed.

## Root cause

Not looked into. By the message of the refused forms, the store of a whole value is compared with the declared type of the binding, and the store of a field is not when the origin there is `static`.

## Fix

The loan-facts pass compares the value with the declared origin and refuses it. The tree borrow checker, which accepted it, is deleted in v0.2.100.

Test: `tests/origins/unsound/static-holder-field-store-of-a-local.yo` (E0912).
