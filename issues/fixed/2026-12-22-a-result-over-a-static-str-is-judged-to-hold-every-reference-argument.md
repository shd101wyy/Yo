# A result whose only reference is `&(str, static)` is judged to hold every reference argument of the call

**Severity:** S3

A function returns `Result(u32, E)`, and `E` has a payload of type `&(str, static)`. The
declared origin says the result borrows no place. A caller that passes a reference to a
field, or `&mut` to a field of a local, cannot keep the result: the call's result is taken
to hold the argument, and then to violate the `static` its own type declares.

The effect in practice: an error type with a static message cannot be used by functions
that take a reference to a field, `try` included. `src/kernel/error.yo` carries a `String`
for this reason.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
E1 :: enum(Bad(what : &(str, static)), Other);
S :: struct(xs : ArrayList(u32));
impl(
  S,
  _at : (fn(self : &Self, i : usize, t : &ArrayList(u32)) -> Result(u32, E1))(
    if(i < t.len(), .Ok(t(i)), .Err(.Bad("x")))
  ),
  get : (fn(self : &Self, i : usize) -> Result(u32, E1))(self._at(i, &self.xs))
);
main :: (fn() -> unit)(());
export(main);
```

`yo check fixme.yo --test-bodies`, v0.2.91 and a build of the v0.2.92 line:

```text
error[E0923]: Cannot return a value holding `self.xs`: the result is declared over the empty origin `static`, which holds only values that borrow no place, and the value holds `self`.
```

`v := try(self._at(i, &self.xs));` fails the same way, on the hidden binding of the `try`.
With `what : String` both are accepted.

## Root cause

Not traced to a line. The body of `_at` is checked against the declared `static`, so its
result is known to hold nothing; the call site does not use that and unions the origins of
the arguments into the result because the result type contains a reference. The empty
origin of the declared type should win there.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-result-over-a-static-str-is-judged-to-hold-every-reference-argument.yo` (`scripts/origins-unsound.sh`).
