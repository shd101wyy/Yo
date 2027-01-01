# The repair of a call on a bare trait does not compile when the method borrows `self`

**Severity:** S3: `yo fix` writes a call that is an error, and the help shows it. `c.view()` works.

Found on 2027-01-01 in the sweep of the manual for v0.3.0, with a compiler of that base.

```yo ignore
{ assert } :: import("std/assert");
C :: struct(v : i32);
View :: trait(view : (fn(self : &Self) -> i32));
impl(C, View(view : (fn(self : &Self) -> i32)(self.v)));
main :: (fn() -> unit)({
  c := C(v : i32(4));
  n := View.view(c);
  assert(n == i32(4), "four");
});
export(main);
```

```text
error[E0628]: `View.view` names a requirement of trait `View`, not an implementation
help: name the implementing type: `(C <: View).view(c)`, or call it on the value: `c.view()`
```

`yo fix` applies the first form, and the result is the next error:

```text
error[E0914]: Parameter "self" is a `&` borrow (`self : &T`): lend `c` with `&c`. […]
```

With the argument that the method takes, `View.view(&c)`, the help names no type and there is no repair:

```text
help: name the implementing type: `(T <: View).view(&(c))`, where `T` is the implementing type
```

The help of E0616 (two traits with the same method) prints `(C <: View).view(c, ...)` in the same way.

## Cause

`reject_bare_trait_member` (`src/evaluator/calls/function.yo`) builds the text from the type and the text of the first argument. It does not read
how the trait declares `self`. For an argument `&c` it does not look at the type behind the reference.

## Direction

Read the declared `self` of the member: for `self : &Self` write `&c`, for `self : &mut Self` write `&mut c`, and take the type behind a
reference argument. A `yo fix` case for each of the three forms, whose result compiles.
