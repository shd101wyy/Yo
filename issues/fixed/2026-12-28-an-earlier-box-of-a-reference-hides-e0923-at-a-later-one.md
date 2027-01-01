# A program that names `Box(&i32)` before a `Box(&(i32, x))` loses the E0923 of the second

**Severity:** S2
**Status:** closed in v0.2.99: v0.2.96 already gives the E0923, whatever stands before; which change did it was not looked for. The reproducer is `tests/origins/unsound/b1-box-store-after-another-box.yo`.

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
error[E0923]: Cannot let `_store` keep a value that holds a reference to `y`: its type is declared over `x`, …
```

`_first` with `Box(&i64)` or `Box(i32)` does not hide the error; a body with `Box.new(x)` of an
`x : &i32` does. v0.2.92, v0.2.93, develop 7fdc7f376c and develop 35e1eb920e, where the
loans pass gives the verdict (#2857), behave the same.

The same happens over two files: `yo check a.yo b.yo` with `tests/origins/unsound/b1-box-in-rc-stays-walled.yo`
before `b1-box-store-widen.yo` loses the E0923 of the second (develop 7fdc7f376c; since #2857 that program's
first error is E0911 in both cases).

## How far it goes

No use after free was found, with either checker. Three programs that try to use the lost check (a write to `y` while `slot`
is read later; a function that returns the widened box with only the first origin declared, with and
without an earlier `Box(&Rc(i32))`) are still refused, by E0911 or by E0923 at the `return`.

## Root cause

Not found yet. The trigger is the type `Box(&T)` without a spelled origin, seen first; it looks as if the
later `Box(&(T, x))` takes over something kept for the first instance. That is a guess: nothing in the
evaluator was traced. The old checker and the loans pass lose the error alike, so the cause is likely in
what both read, the types.

## Found by

`scripts/check-programs.sh`, which checks many programs in one process: two units of
`scripts/yir-facts-gate.sh` (`unsound/b1-box-store-widen`, `corpus/box-store-widen-mut-pointee`) had another
verdict there than alone. The gates check such a program again alone.

## The other direction, in v0.2.93

The published v0.2.93 accepts `tests/origins/unsound/given-back-by-a-spelled-list-popped.yo` alone, which is a hole. When the
same process has checked `given-back-by-a-by-value-list-pos.yo` before, it refuses the program with E0912, as it should. So a
corpus that ran many programs in one process reported no hole. How the first program changes the verdict was not traced.

The compiler of batch 12 (ab5225d384) gives all 1,811 programs of the corpora the verdict each has alone, in the sorted order
and in the reverse one.
