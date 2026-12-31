# `check` accepts a method that does not exist on `self` in a generic `impl` nothing instantiates

**Severity:** S2

A method or a `Drop` of a generic `impl` may call `self.does_not_exist(…)` and
`yo check` says nothing until some code instantiates the type. A library author,
or anyone who has not written the caller yet, is told the file is fine.

```yo ignore
S :: (fn(comptime(T) : Type) -> comptime(Type))(struct(n : usize));
impl(generic(T : Type), S(T),
  go : (fn(self : &Self) -> unit)({
    self.does_not_exist(i32(1));
  })
);
export(S);
```

With `S(i32)(n : usize(1)).go()` in a `main`, the same file is refused:

```text
error[E0610]: No method "does_not_exist" on S(i32): the type has no field or method with that name.
```

## What v0.2.97 says

Each row is one file, checked with the released v0.2.97 and its std. Nothing
instantiates the generic ones. None prints a warning.

| Error in the body | plain `fn` | generic `fn` | method of a generic `impl` | `Drop` of a generic `impl` |
| --- | --- | --- | --- | --- |
| a method that does not exist (on `x : &T` / on `self`) | E0610 | E0634 | **accepted** | **accepted** |
| an unbound name | E0401 | E0401 | E0401 | E0401 |
| a wrong number of arguments | E0603 | E0603 | E0603 | E0603 |
| a wrong argument type that does not depend on `T` | E0601 | E0601 | E0601 | E0601 |

The plain `fn` column is the control (no type variable; the receiver there is an
`i32`). In the generic `fn` the receiver is `x : &T`, so the refusal is E0634's
"no bound of `T` provides it".

Also accepted in a method of a generic `impl`, never instantiated (same
version): a field that does not exist (`_y := self.no_field;`), a missing
associated function (`Self.no_such()`), a missing method on a call's result
(`self.f().g()`, with `f` returning `i32`), and a call of a field that is no
function (`n := self.n; n(i32(1))`).

## Cause

A call whose callee has no value is not reported during a definition-time trial
(`src/evaluator/calls/function.yo`), and every other error of the trial is
dropped unless it is marked `generic_independent`
(`src/evaluator/calls/function-type.yo`).

Related: `issues/questions/2026-11-17-uninstantiated-std-generic-bodies-escape-every-std-gate.md`
is std's side of bodies that nothing instantiates.

## Repair

The trial stays closed. It records each miss on `Self`, on a value of `Self`'s
type constructor and on a concrete type reached from one, and
`judge_member_misses` (`src/evaluator/values/impl.yo`) raises those that no
`impl` of the program answers, after all of them are registered. Tests:
`tests/cli-cases/check-a-missing-member-of-self-in-a-generic-impl` and
`tests/cli-cases/check-a-member-of-self-some-impl-gives`.

Not covered: `n := self.n; n(i32(1))`, a call of a local, and a generic method
of a type that no type constructor made.
