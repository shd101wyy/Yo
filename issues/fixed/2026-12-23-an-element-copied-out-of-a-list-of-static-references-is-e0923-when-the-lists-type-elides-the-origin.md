# An element copied out of a list that holds only static references is E0923 when the list's type elides the origin

**Severity:** S3 (a sound program is refused; the rewrite is one annotation).

Found 2026-12-23 while closing
`issues/fixed/2026-12-23-a-reference-to-a-holder-over-static-accepts-a-holder-of-local-references.md`.

```yo
{ ArrayList } :: import("std/collections/array-list");
T :: struct(n : i32);
g0 := T(n : i32(7));
_run :: (fn(g : &(T, static)) -> unit)({
  (mut(h) : Option(&(T, static))) = .None;
  mut(l) := ArrayList(&T).new();
  l.push(g);
  h = l.get(usize(0)).copied();
  match(
    h,
    .Some(v) => if(v.n != i32(7), {
      __yo_panic("x");
    }),
    .None => ()
  );
});
main :: (fn() -> unit)(_run(&g0));
export(main);
```

`yo check` (v0.2.92 and the tree):

```text
error[E0923]: Cannot keep this value in `h`: its type is declared over the empty origin `static` (`Option(&(T, static))`), which holds only values that borrow no place, and the value holds `l`.
```

The lent form, `z := l.get(usize(0)).copied(); keep(&z, &mut h)` with
`keep : fn(s : &Option(&(T, static)), h : &mut Option(&(T, static)))`, is accepted,
and is accepted as well when the list holds a local's reference: that is the S1 above, whose
fix refuses both.

## Root cause

`get(self : &Self, …) -> Option(&(T, self))` borrows the list, and `copied` keeps
the origin its result was typed with, so the value's root is the place `l`. A root
does not say whether the value points into `l` or at what an element of `l` points
at, and `_static_offending_root` must assume the first.

## Rewrite

Declare the list over `static`: `ArrayList(&(T, static)).new()`. The element's
type then says that it is static, and both forms are accepted with that fix too.

## Fix

A read that copies a reference OUT of an element (`Option(&(E, l)).copied()` with
`E` itself a reference) has the origins of `E`, not `l`. That needs the result's
origin to be written per position in `copied`'s signature.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/an-element-copied-out-of-a-list-of-static-references-is-e0923-when-the-lists-type-elides-the-origin.yo` (`scripts/origins-unsound.sh`).
