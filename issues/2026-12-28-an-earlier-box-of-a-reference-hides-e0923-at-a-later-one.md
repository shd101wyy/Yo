# A program that names `Box(&i32)` before a `Box(&(i32, x))` loses the E0923 of the second

**Severity:** S2

A slot whose origin is spelled, `Box(&(i32, x))`, may not be given a reference to another place through
`&mut` (E0923, O3-3). The check is lost when the same reference type stands in a `Box` earlier in the
program. The verdict then depends on the order of the definitions, and on which files one `yo check` names.

## Reproducer

```yo
_store :: (fn(generic(T : Type, r : Origin), dst : &mut Box(&(T, r)), v : &(T, r)) -> unit)({
  dst.* = Box.new(v);
});
_first :: (fn(b : &Box(&i32)) -> unit)({
  _ := b;
});
main :: (fn() -> unit)({
  x := i32(1);
  y := i32(2);
  (mut(slot) : Box(&(i32, x))) = Box.new(&x);
  _store(&mut slot, &y);
  _ := slot.*.*;
});
export(main);
```

`yo check` accepts it. Without `_first`, or with `_first` after `main`, it says

```
error[E0923]: `&y` carries origin `y`, outside `x`: the origin `r` is fixed to `x` by `&mut slot`, …
```

`_first` with `Box(&i64)` or `Box(i32)` does not hide the error; a body with `Box.new(x)` of an
`x : &i32` does. v0.2.92, v0.2.93 and develop 7fdc7f376c behave the same.

The same happens over two files: `yo check a.yo b.yo` with `tests/origins/unsound/b1-box-in-rc-stays-walled.yo`
before `b1-box-store-widen.yo` reports E0911 for the second, alone it is E0923 first.

## How far it goes

No use after free was found. Three programs that try to use the lost check (a write to `y` while `slot`
is read later; a function that returns the widened box with only the first origin declared, with and
without an earlier `Box(&Rc(i32))`) are still refused, by E0911 or by E0923 at the `return`.

## Root cause

Not found yet. The trigger is the type `Box(&T)` without a spelled origin, seen first; it looks as if the
later `Box(&(T, x))` takes over something kept for the first instance. That is a guess: nothing in the
evaluator was traced.

## Found by

`scripts/check-programs.sh`, which checks many programs in one process: two units of
`scripts/yir-facts-gate.sh` (`unsound/b1-box-store-widen`, `corpus/box-store-widen-mut-pointee`) had another
verdict there than alone. The gates check such a program again alone.
