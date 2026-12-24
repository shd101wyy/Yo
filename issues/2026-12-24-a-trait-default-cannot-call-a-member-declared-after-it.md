# A trait default cannot call a member declared after it

**Severity:** S2: a valid program is rejected with a wrong message. Declaring the called member first is the workaround. v0.2.92 is affected.

Found 2026-12-24 by lane call-ref-reads, writing `tests/trait-default-own-member.test.yo`.

## Reproducer

```yo
{ println } :: import("std/fmt");
Der :: trait(
  (all : (fn(self : &Self) -> i32)) ?= (self -> (self.late() + i32(1))),
  late : (fn(self : &Self) -> i32)
);
C :: struct(n : i32);
impl(C, Der(late : (fn(self : &Self) -> i32)(i32(2))));
main :: (fn() -> unit)({
  c := C(n : i32(1));
  println(c.all());
});
export(main);
```

```text
error[E0634]: no bound of `Self` provides `late` (the bounds of `Self`: `-`)
 --> e2.yo:3:55
```

Expected: it prints `3`. With `late` declared above `all` it does.

## Root cause

`evaluate_trait_type` (`src/evaluator/types/trait.yo`) evaluates each default in the field loop, when the trait holds only the fields before it. The generic-bounds check (`gbc_member_site`, `src/evaluator/utils.yo`) judges `self.late()` against that unfinished trait and defers an E0634.

`_check_defaults_as_bounded` evaluates each function default again over the finished trait, and there `late` is found. A fix can take the verdict from that pass and drop the ones the field loop deferred (`gbc_mark`, `gbc_rollback_to`), once it is known that nothing else the loop defers gets lost.
