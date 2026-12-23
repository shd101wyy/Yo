# A `match` payload bound through a `Box` freezes nothing in its arm

**Severity:** S1: safe code that `yo check` accepts reads freed memory (heap-use-after-free).

**Found:** 2026-12-23, by lane `array-origins`, while probing the neighbours of `issues/fixed/2026-12-23-a-match-payload-that-holds-references-freezes-nothing-in-its-arm.md`. v0.2.92 accepts it.

**Fixed:** 2026-12-23.

## Reproducer

```yo
{ String } :: import("std/string");
H :: struct(r : &str, n : i32);
main :: (fn() -> unit)({
  mut(s) := String.from("abc : defgh");
  o := Option(Box(H)).Some(Box(H).new(H(r : s.as_str(), n : i32(1))));
  match(
    o,
    .Some(Box(p)) => {
      s = String.from("xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx");
      if(p.r != "abc : defgh", {
        __yo_panic("dead");
      });
    },
    .None => ()
  );
});
export(main);
```

`yo check` exits 0. Compiled with `--optimize 0 --sanitize address` and run: `AddressSanitizer: heap-use-after-free`.

`.Some(Box(H(r : q, n : _)))` over the same scrutinee is E0911: that payload is a reference itself.

## Root cause

A binding below a `Box` is a view of the part (`_ArmOwnership.borrowed`), and the two places in `src/evaluator/exprs/match.yo` that register what a payload holds leave those bindings out.

## Fix

They are registered as the others are, with `local_borrow_register_match_held`. Rows: `tests/origins/unsound/match-held-payload-box*.yo`.
