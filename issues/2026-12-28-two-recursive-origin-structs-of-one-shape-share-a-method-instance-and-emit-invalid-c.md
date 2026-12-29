# Two recursive origin-parameterized structs of the same shape share a method instance, and the C does not compile

**Severity:** S2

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

## Root cause

Not traced. The C has one instance of `unwrap`, for `Option(&(NodeA(…), …))`, and calls it with the `Option` of `NodeB`,
which is another C type. So the key of the method instance does not tell the two recursive types apart, while the
key of the C type does.
[`an-origin-parameterized-recursive-enum-with-a-reference-payload-gets-two-c-types`](2026-12-19-an-origin-parameterized-recursive-enum-with-a-reference-payload-gets-two-c-types.md)
is a mismatch of the same two keys for one enum at two origins.

## Found by

`scripts/origins-unsound.sh`, which builds many positive controls as one program: `k1-cycle-pos` and
`k1-cycle-reset-pos` both define `Node`.
