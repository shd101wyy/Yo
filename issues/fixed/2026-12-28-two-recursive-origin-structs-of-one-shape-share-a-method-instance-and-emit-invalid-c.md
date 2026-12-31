# Two recursive origin-parameterized structs of the same shape share a method instance, and the C does not compile

**Severity:** S1 through `--backend llvm` (a wrong value), S2 through C

Two structs that differ only in their name, each with a link to itself under an origin, are both used with
`Option.unwrap`. `yo check` accepts the program; the C compiler refuses the C. The same happens when each struct
stands in a module of its own under the same name and one program imports both, so two libraries can collide.

## Reproducer

```yo
{ Cell } :: import("std/sync/cell");
NodeA :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(v : i32, link : Cell(Option(&(NodeA(p), p)))));
runa :: (fn() -> i32)({
  k := i32(0);
  a := NodeA(k)(v : i32(1), link : Cell(Option(&(NodeA(k), k))).new(.None));
  match(a.link.get(), .Some(_) => a.link.get().unwrap().v, .None => i32(0))
});
NodeB :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(v : i32, link : Cell(Option(&(NodeB(p), p)))));
runb :: (fn() -> i32)({
  k := i32(0);
  a := NodeB(k)(v : i32(2), link : Cell(Option(&(NodeB(k), k))).new(.None));
  match(a.link.get(), .Some(_) => a.link.get().unwrap().v, .None => i32(0))
});
main :: (fn() -> unit)({
  _ := runa();
  _ := runb();
});
export(main);
```

`yo compile` with the compiler of develop 35e1eb920e:

```
error: passing '__yo_t_7261520157424311103' to parameter of incompatible type '__yo_t_13234033406868792739'
error: incompatible pointer types passing '__yo_t_166690986952717570 *' to parameter of type '__yo_t_17329747537093923545 *'
```

With a different field in the second struct (`w : u8` for `v : i32`) it compiles.

## Found by

`scripts/origins-unsound.sh`, which builds many positive controls as one program: `k1-cycle-pos` and
`k1-cycle-reset-pos` both define `Node`.

## Root cause

Inside its own fields a recursive struct is a copy that was made while the constructor's body ran, and that copy does not carry the constructor's
id. `are_types_compatible` told two instances of different constructors apart only when both ids were written, so `La(i32)` and `Lb(i32)` were one type
there, and the specialization cache served the code of the first for the second. C refuses the program. `--backend llvm` compiled it
and printed a wrong value, `101 101` for `101 102` (v0.2.98).

## Fix

`_constructors_differ` (`src/types/compatibility.yo`) reads the constructor that is recorded for the struct's id where the copy does not
say it. Both the exact and the flow rule use it.

## Test

`tests/generic-instantiation-compat.test.yo`: two constructors by `Self`, one by its own call, two under an origin.
