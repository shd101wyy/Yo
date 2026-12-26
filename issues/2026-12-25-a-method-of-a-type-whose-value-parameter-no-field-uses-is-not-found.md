# A method of a type whose value parameter no field uses is not found

**Severity:** S2: a legal program is refused. A field that uses the parameter makes the method visible.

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

## Root cause

Not traced. A type argument that no field uses is matched from the instance's type arguments
(`issues/fixed/method-on-a-phantom-generic-enum-is-not-found-through-a-comptime-type-param.md`); an argument that is not a type is
recorded there as `Unit`, so the impl's `N` has nothing to be read from.
