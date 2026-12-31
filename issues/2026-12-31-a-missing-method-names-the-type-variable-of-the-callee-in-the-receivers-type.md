# E0610 prints the type variable of the callee in the type of a receiver that a call returned

**Severity:** S3 — the message for a method that does not exist says `Result(T, bool)` where the receiver is a `Result(i32, bool)`, so the reader cannot see which type is meant.

**Found**: 2026-12-31, running the examples of `docs/en-US/PARALLELISM.md` with a wrong method on the result of `Channel(i32).recv()`.

## Reproducer

```yo
Bx :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : Option(T)));
impl(generic(T : Type), Bx(T), get : (fn(self : &Self) -> Result(T, bool))(.Err(true)));
main :: (fn() -> unit)({
  b := Bx(i32)(v : .None);
  _ := b.get().no_such();
});
export(main);
```

`yo check` (built from the tree of 2026-12-31):

```text
error[E0610]: No method "no_such" on Result(T, bool): the type has no field or method with that name.
Receiver slot types probed: Result(T, bool), &Result(T, bool), &mut Result(T, bool), &&Result(T, bool).
```

With a bound on `T` the text has it too: `Result(T : (Send + Send), RecvError)` for the result of `Channel(i32).recv()`.
A name between the call and the method, `val := b.get(); val.no_such()`, gives the same text. A right
program is not affected: `match(val, .Ok(v) => (v + i32(1)), …)` compiles and gives the right number.

## Root cause

Not followed to the line. The message (`src/evaluator/calls/function.yo`, `No method "…" on …`) prints the
receiver's type as recorded, in which `T` is a type variable that the call has solved, and does not put the
solution in its place.

## Fix

Not written. Substitute the solved variables before the type is printed, in the first line and in the list
of the types probed.
