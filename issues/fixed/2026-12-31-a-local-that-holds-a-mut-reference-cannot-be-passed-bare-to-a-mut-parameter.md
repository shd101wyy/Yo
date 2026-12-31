# A local that holds a `&mut` reference cannot be passed bare to a `&mut T` parameter

**Severity:** S3 (a right program is refused; `&mut t.*` is the way round it). v0.2.97 has it too.

**Status:** fixed (v0.2.99). A `&T` parameter refused the local the same way.

## Reproducer

```yo ignore
W :: struct(a : i64);
ident :: (fn(generic(T : Type), x : T) -> T)(x);
set :: (fn(r : &mut W) -> unit)(r.a = i64(2));
main :: (fn() -> unit)({
  mut(w) := W(a : i64(1));
  t := ident(&mut w);
  set(t);
});
export(main);
```

```text
error[E0914]: Parameter "r" is a `&mut` borrow (`r : &mut T`): lend `t` with `&mut t`.
```

`yo explain E0914` says that a binding which already holds a borrow is passed bare, and the advice `&mut t` lends the reference itself.

## Root cause

The call-site marker rule took the local for a place that owns a value (`_marker_place_of_syntax`), so a bare argument read as a pass by value.
A reference binding is a borrow there. The rewrite of a bare reference into its referent (`reference_argument_as_referent`) left every `&mut`
reference as it was.

## Fix

Such a local is a borrow passed whole, and the argument is rewritten to `t.*`: the call borrows the referent for as long as it holds it, as
`&mut t.*` does, and `t` keeps the reference (`src/evaluator/calls/helper.yo`). By value the reference still moves.

Test: `tests/borrow-spelling.test.yo`.
