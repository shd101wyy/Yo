# A call that returns a reference, lent to a spelled `&(&U)` slot, is passed as if it were the address of that reference

**Severity:** S1 — safe code reads the wrong memory: the callee receives a `Foo*` where it takes a `Foo**`.

Found 2026-12-22 by lane `v92-ref-place-origins` while writing VERDICTS-127's rows. Accepted by v0.2.90 and v0.2.91. It is not the origin hole of `issues/2026-12-22-a-borrow-of-a-place-that-holds-a-reference-is-tracked-as-its-referents.md`: nothing escapes here, the reference is used inside its statement.

## Reproducer

```yo
{ println } :: import("std/fmt");
Foo :: struct(n : i32);
mkf :: (fn(f : &Foo) -> &Foo)(f);
rd2 :: (fn(x : &(&Foo)) -> i32)(x.*.n);
main :: (fn() -> unit)({
  a := Foo(n : i32(41));
  println(rd2(&mkf(&a)).to_string());
});
export(main);
```

`yo check`: rc 0. The emitted C casts the inner reference instead of taking the address of a local that holds it:

```text
rd2((Foo const **)(mkf((Foo*)(&a))))
```

Compiled with `--optimize 0 --sanitize address --cc clang` (v0.2.91) and run:

```text
ERROR: AddressSanitizer: stack-buffer-overflow
```

Expected: 41, from a hidden statement local that holds the `&Foo` (R-TEMP).

The same with a trait-qualified call, `(&Foo <: Rd).rd(&mkf(&a))` with `rd(self : &Self)` on `impl(&Foo, Rd)`, and with a holder-returning callee, `wrap2(&mkf(&a)).r.*.n` with `wrap2(x : &(&Foo, p)) -> W2(p)`. Right today: a generic slot, `wrap(&mkf(&a))` with `wrap(x : &(T, p))`, and a generic callee's result, `rd2(&idf(&a))` with `idf(v : T) -> T`; both spill the reference to a local.

## Root cause

Not traced to a line. The argument lowering (`_apply_ref_amp`, `src/codegen/exprs/other-fn-call.yo`) spills a value lent to a reference slot to a temporary; the output shows that a projection call's result reaches a spelled `&&Foo` slot as the pointer it already is.
