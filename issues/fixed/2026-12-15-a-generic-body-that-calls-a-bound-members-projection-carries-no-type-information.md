# A generic body that calls a bound member returning a projection "carries no type information" under `yo verify`

**Severity:** S3 — `yo verify` cannot walk a generic body that calls a trait member returning `&mut(T, self)` through its bound; it reports a subset error that calls itself a compiler defect, so such a body is never proved (no false verdict).

**Fixed (2026-12-31):** `yo check --report` proves the generic bodies with yo-b1c (961fe83f18); the repairing commit was not identified. Pinned by the CLI case `check-report-proves-through-a-bound-projection`.

Found 2026-12-15 by lane `v90-s1-vpin` (Claude Opus 5.5) while probing the bound-member side of
`issues/fixed/2026-12-14-the-verifier-pins-a-mut-argument-whose-borrow-a-non-generator-result-carries-past-the-call.md`.
Reproduced on the stage 1 of develop `239c917dc` built by the v0.2.88 seed. `yo check` accepts the program.

## Reproducer

```yo
Tr :: trait(
  get : (fn(self : &mut Self, ensures(true)) -> &mut(i32, self)),
  bump : (fn(self : &mut Self, ensures(true)) -> i32)
);
use_bump :: (fn(generic(T : Type), t : &mut T, where(T <: Tr), ensures(true)) -> unit)({
  _ := t.bump();
});
use_get :: (fn(generic(T : Type), t : &mut T, where(T <: Tr), ensures(true)) -> unit)({
  w := t.get();
});
S :: struct(v : i32);
impl(
  S,
  Tr(
    get : (fn(self : &mut Self, ensures(true)) -> &mut(i32, self))(&mut self.v),
    bump : (fn(self : &mut Self, ensures(true)) -> i32)(i32(0))
  )
);
main :: (fn() -> unit)({
  mut(s) := S(v : i32(0));
  use_bump(&mut s);
  use_get(&mut s);
});
export(main);
```

`yo verify`:

```text
  ok       fn@d4.yo:4 [verify+] — 1 obligation(s) proved
  subset   fn@d4.yo:10 [verify+] — cannot verify: the body carries no type information: its definition-time evaluation did not reach the body node and recorded no error (a compiler defect)
           begin(w := (t.get)(), ())
```

`use_bump`, whose member returns `i32`, is walked; `use_get`, whose member returns a projection of `self`, is not, and
neither is `t.get().* = i32(1)`.

## Root cause (to confirm)

The generic body's definition-time evaluation (the abstract one the verifier walks, GENERIC_CONTRACT_MODEL GCM-4) stops
before the body node when a bound member's result is a reference whose origin names `self`, without recording an error,
so the body's `ExprInfo` is empty. Since the fix of the doc above, such a call would be a subset error anyway (its result
keeps the `&mut` receiver's borrow); a member returning `&(T, self)` from a `&self` receiver would be walkable.

## Test

`tests/internal/verifier-generics.test.yo`: a generic body calling a bound `&self` member that returns `&(i32, self)`
is walked (no "carries no type information"), and the `&mut` one above is the kept-borrow subset error.
