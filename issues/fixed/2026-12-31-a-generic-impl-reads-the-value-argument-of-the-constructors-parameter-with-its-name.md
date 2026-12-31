# A generic impl reads the value argument that the constructor's parameter of the same name has, not the one at its position

**Severity:** S1: a wrong number, without a word.

- Filed: 2026-12-31. Status: fixed. In v0.2.97 too.

## Reproducer

```yo
{ println } :: import("std/fmt");
Grid :: (fn(comptime(N) : usize, comptime(M) : usize) -> comptime(Type))(struct(rows : Array(u8, N), columns : Array(u8, M)));
impl(generic(M : usize, N : usize), Grid(M, N), first : (fn(self : &Self) -> usize)(M));
main :: (fn() -> unit)({
  g := Grid(usize(5), usize(2))(rows : Array(u8, usize(5)).fill(u8(1)), columns : Array(u8, usize(2)).fill(u8(1)));
  println(g.first());
});
export(main);
```

`M` is the first argument, 5. The program prints 2, the argument of the constructor's `M`.

With `impl(generic(N : usize), Grid(N, N), …)` the member exists for `Grid(5, 2)` too, and reads 5. With a name that is not the constructor's (`impl(generic(K : usize), …)`) the member does not exist: `E0610`, no method on `Grid(5, 2)`.

## Root cause

The receiver `Grid(M, N)` is evaluated with the impl's variables as the constructor's arguments. The type of the field, `Array(u8, N)`, recorded the name that is written for its length, `N`, which is the constructor's parameter. It stands for the impl's `M` there. The match of the receiver then bound the impl's variable by that name.

## Repair

`src/evaluator/types/array.yo`: the length that a name gives is the variable that the name stands for.

`src/evaluator/types/synthesizer.yo`: a variable that has a number already takes no other one (the second length won before, so `Grid(N, N)` fitted `Grid(5, 2)`).

A number that no field holds (`struct(v : i32)` with a parameter `N`) is still found by no impl; that is an error at the call.

Test: `tests/value-argument-position.test.yo`.
