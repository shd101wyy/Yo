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

## Cause

Not traced to a line. The definition-time evaluation of a generic body swallows
what a call may still resolve (`src/evaluator/calls/function-type.yo`), and the
lookup of a method on `Self`, a type with a type variable, ends there.

Related: `issues/questions/2026-11-17-uninstantiated-std-generic-bodies-escape-every-std-gate.md`
is std's side of bodies that nothing instantiates.

## Open

Where the line is: what does not depend on a type variable should be refused at
the definition. No repair yet.
