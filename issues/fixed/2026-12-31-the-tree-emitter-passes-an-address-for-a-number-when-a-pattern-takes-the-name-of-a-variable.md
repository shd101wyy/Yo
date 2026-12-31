# The tree emitter passes an address for a number when a pattern takes the name of a variable

**Severity:** S1 (silent miscompile), in the tree emitter alone: the default until v0.2.97, and `YO_EMIT_VIA=tree` or a function that is left since v0.2.98.

**Found:** 2026-12-31, when the accepted programs of `tests/origins/unsound` were run with both printers (gate G-b, item 4,
`pattern-binding-in-a-generic-body-pos.yo`). **Status:** fixed (v0.2.99): the tree emitter is deleted. The C printed from the lowered body is right. Test:
`tests/match-names-in-lowered-bodies.test.yo`.

## Reproducer

```yo
{ println } :: import("std/fmt");
f :: (fn(v : i32, o : &Option(i32)) -> i32)({
  match(o, .Some(v) => println(v), .None => ());
  v
});
main :: (fn() -> unit)({
  println(f(i32(3), &Option(i32).Some(i32(9))));
});
export(main);
```

It has to print 9 and 3. `YO_EMIT_VIA=yir` does; `YO_EMIT_VIA=tree` prints another number for the 9 at each run:

```c
int32_t* __yo_v_v_s0 = ((int32_t*)(...));
yo_id_..._i32_ret_unit((int32_t)(__yo_v_v_s0));
```

## What it needs

- A pattern binds a reference: the `match` is over a borrowed value (`o : &Option(i32)`), or the payload is a reference (`Option(&i32)`).
- The name is also that of a parameter or a local around the `match`.
- The arm lends the name itself to a call, `println(v)` or `two(v)`. `v.* + i32(1)` is right.

The C variable of the inner name is `__yo_v_v_s0`, with the pointer; the argument is converted as if it were the outer variable, so the address
becomes the number. Another name in the pattern is right.
