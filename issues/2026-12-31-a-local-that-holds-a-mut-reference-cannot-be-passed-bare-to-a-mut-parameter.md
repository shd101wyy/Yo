# A local that holds a `&mut` reference cannot be passed bare to a `&mut T` parameter

**Severity:** S3 (a right program is refused; `&mut t.*` is the way round it). v0.2.97 has it too.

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

Not traced. `reference_argument_as_referent` keeps a `&mut` reference as it is, since a `&mut U` below a `&` is not `Copy`.
