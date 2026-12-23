# A call that returns a reference, lent to a spelled `&(&U)` slot, is passed as if it were the address of that reference

**Severity:** S1 — safe code reads the wrong memory: the callee receives a `Foo*` where it takes a `Foo**`.

Found 2026-12-22 by lane `v92-ref-place-origins` while writing VERDICTS-127's rows, widened by lane `v92-deref-store-root`, fixed by lane `v92-reflend-spill`. Accepted by v0.2.90 and v0.2.91. It is not the origin hole of `issues/fixed/2026-12-22-a-borrow-of-a-place-that-holds-a-reference-is-tracked-as-its-referents.md`: nothing escapes here, the reference is used inside its statement.

## Reproducer

```yo
{ println } :: import("std/fmt");
Foo :: struct(n : i32);
mkf :: (fn(f : &Foo) -> &Foo)(f);
rd2 :: (fn(x : & &Foo) -> i32)(x.*.n);
main :: (fn() -> unit)({
  a := Foo(n : i32(41));
  println(rd2(&mkf(&a)));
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

## The shapes, measured on v0.2.91 with ASan

| Operand of a `&(&Foo)` slot                                                                | v0.2.91                         |
| ------------------------------------------------------------------------------------------ | ------------------------------- |
| `&mkf(&a)`, bare `mkf(&a)`, `&mkf(&mkf(&a).*)`, `&mkf(mkf(&a))`                            | stack-buffer-overflow           |
| `(&Foo <: Rd).rd(&mkf(&a))` and its bare form, with `rd(self : &Self)` on `impl(&Foo, Rd)` | stack-buffer-overflow           |
| a second operand, two such operands, a `while` condition, a callee returning a holder      | stack-buffer-overflow           |
| `&f(a)` with `f` a function value returning `&Foo`                                         | stack-buffer-overflow           |
| `&xs.index(usize(0))` over `ArrayList(Foo)`, and `&idx(&xs)` returning it                  | SEGV                            |
| `&mut mkm(&mut a)` at `&mut(&mut Foo)`                                                     | stack-buffer-overflow           |
| `&strf("abc")`, bare `strf("abc")`, `&s.as_str()` at `&(&str)`                             | the C compiler rejects the call |
| any of them before an `io.await(...)` in a later operand                                   | SEGV                            |

Right on v0.2.91: a local (`&r`), a block, a `cond`, a `match`, a generic call's result (`&idf(&a)`), a field (`&h.r`), an element (`&xs(usize(0))` over `ArrayList(&Foo)`), the generic slot (`x : &T`), and every one of the calls at a `&Foo` slot. In a task, the block, `cond` and generic-call forms were wrong too: `issues/fixed/2026-12-22-a-temporary-with-nothing-to-drop-lent-across-an-await-is-read-from-a-dead-c-local.md`.

`&{ strf("abc") }` at `&(&str)` was also invalid C: the pair held in the block's temporary was passed as it is.

## Root cause

A projection call is emitted as the place its result refers to, `(*mkf(..))`, and `_apply_ref_amp` (`src/codegen/exprs/other-fn-call.yo`) lends a place by folding `&(*p)` to `p`. That is the lend at a `&Foo` slot. At a `&(&Foo)` slot the evaluator reads the call as the reference VALUE it returns (`_projection_result_as_reference`, `src/evaluator/exprs/dispatch.yo`), so what is lent is `p` itself, which has no storage: the fold passed the reference where its address belongs.

## Fix

`lent_operand` (`src/codegen/exprs/other-fn-call.yo`) runs on every operand passed by address, before `_apply_ref_amp`. A projection call the evaluator read as its reference (`is_reference_read`), at a slot whose pointee is that reference type, is stored in a statement local, and the local is lent. Inside a state machine the storage is the operand's slot in the frame. A call at a slot over its place's own type keeps the fold, an element that is itself a reference included. Tests: `tests/ref-of-ref.test.yo`.
