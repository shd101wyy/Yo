# A generic body that returns what a generic call gives back is E0923 for two references

**Severity:** S2: a valid program is refused.

Found 2027-01-01 while `max` of two references was repaired (`issues/fixed/2027-01-01-max-and-min-of-ord-do-not-compile-for-a-reference.md`).

```yo
{ println } :: import("std/fmt");
second :: (fn(generic(T : Type), a : T, b : T) -> T)(b);
via :: (fn(generic(T : Type), a : T, b : T) -> T)(second(a, b));
main :: (fn() -> unit)({
  a := i32(1);
  b := i32(4);
  println(via(&a, &b)); // should print 4
});
export(main);
```

```text
error[E0923]: Cannot return a value holding `b`: the result is declared `(&i32)`, whose origin does not name `b`, and a result points only into the places its origin lists.
note: in `via` with T = &i32, instantiated here
```

`second(&a, &b)` works, and so do a body with one parameter of type `T` and a body that returns `if(c, a, b)`. With `a.max(b)` in place of `second(a, b)` the error is the same one.

## Workaround

Take the references as such, `(fn(generic(T : Type), a : &T, b : &T) -> &(T, (a, b)))`, or write the choice in the body.

## Cause

Not traced to a line. The message is `return_check`'s (`src/evaluator/utils.yo`). The value of the call is rooted at the parameters of `via`, and the result type of the instance holds the elided origin of `T`'s argument, which names none of them. What a `T` holds is read from the two parameters themselves when the body returns one of them directly.
