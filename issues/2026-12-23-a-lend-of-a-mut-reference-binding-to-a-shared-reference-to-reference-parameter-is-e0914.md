# A lend of a `&mut` reference binding to a shared reference-to-reference parameter is E0914

**Severity:** S2: a valid program is refused.

- Filed: 2026-12-23, by lane `v0293/mut-reborrow`, on a build of develop `2f247cc007`.
- Status: open.

## Reproducer

```yo ignore
f :: (fn(x : &(&mut ArrayList(i32))) -> usize)(x.*.len());
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  r := &mut xs;
  println(f(&r));
});
```

```text
error[E0914]: Parameter "x" takes `&mut L` by value: lend the place with `&mut r`.
```

(`L :: ArrayList(i32)` there.) The parameter takes `& &mut T`, not `&mut T` by value. `mut(r) := &mut xs` gives the same error; `f :: (fn(x : &(&ArrayList(i32))) -> usize)` called with `f(&r)` over `r := &xs` is accepted, and so is `x : &mut &mut(T)` with `f(&mut r)`.

## Root cause

Not traced.
