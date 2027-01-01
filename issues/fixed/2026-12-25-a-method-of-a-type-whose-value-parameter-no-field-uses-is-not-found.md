# A value argument that no field holds is not compared, and its methods are not found

**Severity:** S1: two instances over different numbers are accepted for one parameter without a word. As filed, S2: a legal
program is refused.

**Fixed:** v0.2.100, with `tests/value-argument-without-a-field.test.yo`.

- Filed: 2026-12-25, found while writing `tests/argument-at-a-solved-parameter-type.test.yo`. The compiler before that change
  gives the same error.

## Reproducer

```yo
Num :: (fn(comptime(T) : Type, comptime(N) : usize) -> comptime(Type))(struct(v : T));
impl(generic(T : Type, N : usize), Num(T, N), one : (fn(self : &Self) -> usize)(usize(1)));
main :: (fn() -> unit)({
  n := Num(i32, usize(3))(v : i32(1)).one();
  n;
});
export(main);
```

```text
error[E0610]: No method "one" on Num(i32, 3): the type has no field or method with that name.
```

Expected: the method is found, as it is when a field uses `N` (`cells : Array(T, N)`). The same holds for a `bool` and an
enum parameter (`Flag(i32, true)`, `Run(i32, Mode.Fast)`).

The method is not found either when the impl gives the parameter another name than the type does, whether or not a field uses
it: with `Grid(T, N)` = `struct(cells : Array(T, N))`, `impl(generic(A : Type, N : usize), Grid(A, N), size : …)` is found and
`impl(generic(A : Type, B : usize), Grid(A, B), size : …)` is E0610 `No method "size" on Grid(u8, 3)`.

The impl whose parameter has another name than the type's was repaired before this one
(`issues/fixed/2026-12-31-a-generic-impl-reads-the-value-argument-of-the-constructors-parameter-with-its-name.md`).

## The silent half (found 2026-12-31)

```yo
{ println } :: import("std/fmt");
Quantity :: (fn(comptime(M) : usize) -> comptime(Type))(struct(value : i32));
add :: (fn(generic(M : usize), a : Quantity(M), b : Quantity(M)) -> i32)(a.value + b.value);
main :: (fn() -> unit)({
  println(add(Quantity(usize(1))(value : i32(2)), Quantity(usize(2))(value : i32(3))));
});
export(main);
```

v0.2.97 prints `5`. `M` is 1 and 2 at once, so the call is wrong. `Quantity(usize(1))` for a parameter of the type
`Quantity(usize(2))`, without a variable, was refused.

A function over such a number took a value of any type, with a field or without one. v0.2.97 prints `1`:

```yo ignore
f :: (fn(generic(M : usize), _a : &Quantity(M)) -> i32)(i32(1));
v := i32(3);
println(`${f(&v)}`);
```

## Root cause

Two causes.

A type constructor does not run while one of its arguments is unknown, and `M` is unknown in the signature of a function. The
type of the parameter was a type variable then, which every type fits. A bare name of such a parameter is a type variable of that
name for the constructor's call now, as it is in the header of a generic impl. A constructor that computes with the number
(`N * usize(2)`) still does not run.

The arguments of an instance are recorded as types, and one that is not a type as `Unit`. A number was read back from the
fields alone: from the length of an `Array(T, N)`. Without such a field nothing gave the parameter a value and nothing compared
two of them.

An instance also records the text of each value argument. An argument that is still a variable is recorded there by its name,
and the unification of two instances of one constructor compares these texts position by position: a variable takes the number
or the `bool` on the other side, and two values that differ do not unify.
