# The tree emitter passes a pointer for the number a pattern lends in a generic body

**Severity:** S1 (silent miscompile), in the tree emitter alone: the default until v0.2.97, and `YO_EMIT_VIA=tree` or a function that is left since v0.2.98.

**Found:** 2026-12-31, when the accepted programs of `tests/origins/unsound` were run with both printers (gate G-b, item 4). **Status:** open. The C
printed from the lowered body is right, and v0.2.99 deletes the tree emitter.

## Reproducer

`tests/origins/unsound/pattern-binding-in-a-generic-body-pos.yo`. In `refill :: (fn(generic(T : Type), v : T) -> T)`, called at `i32`:

```yo ignore
match(
  o,
  .Some(mut(h)) => {
    h = .Some(ys.index(usize(0)));
    match(h, .Some(v) => println(v), .None => ());
  },
  .None => ()
);
```

With `YO_EMIT_VIA=yir` it prints 8. With `YO_EMIT_VIA=tree` it prints another number at each run:

```c
int32_t* __yo_v_v_s0 = ((int32_t*)(__yo_v_h.data.__yo_v_Some.__yo_v_value));
yo_id_14948072977921246291572172_i32_id_i32_rtparam0_i32_ret_unit((int32_t)(__yo_v_v_s0));
```

`println(v)` was resolved at `i32`, and the read through the reference is missing: the pointer is converted to the number. Why the emitter does
not see the reference here was not looked into.
