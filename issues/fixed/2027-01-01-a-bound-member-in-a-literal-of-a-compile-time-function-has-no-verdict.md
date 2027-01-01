# A bound's member called in a function literal of a compile-time function has no verdict

**Severity:** S2 (a right program does not compile). **Found:** 2027-01-01, by the full language suite of the v0.2.99 batch, before any release had it. **Fixed:** in the same batch.

`tests/comptime-fn-nested.test.yo`, reduced:

```yo ignore
Named :: trait(id : (fn() -> i32));
Table :: struct(id : (fn() -> i32));
_table :: (fn(comptime(T) : Type, where(T <: Named)) -> comptime(Table))(Table(id : (() -> T.id())));
```

```text
error[E1301]: internal compiler error: the borrow checker has no verdict on this body (unlowered: a member of a type variable)
```

## Cause

The lowering to YIR stopped at a call of `T.id()` when `T` is a type variable, on the ground that each instance of the body resolves the member and is judged. The instances of a literal in a compile-time function's body are made at compile time, where no body is judged: the definition is the only judgement such a body gets. Until a body without a verdict became `E1301` (`2026-12-31-a-type-in-its-own-field-has-one-origin-too-many.md`), the stop was silent and the tree checker alone decided.

## Fix

`src/evaluator/yir-build/calls.yo`: the call is lowered at the signature that the bound declares, as a method of a type variable is. The body has a verdict of its own, and a wrong one is refused by the loan-facts pass as well.

Tests: `tests/comptime-fn-nested.test.yo`, `tests/origins/unsound/comptime-function-literal-bound-member.yo` and its `-pos` twin.
