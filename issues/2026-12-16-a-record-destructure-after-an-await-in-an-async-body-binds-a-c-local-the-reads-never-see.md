# A record destructure `{ a, b } := page` after an `io.await` in an async body writes C locals; its reads use the frame slots, which stay zero

**Severity:** S1 — silently wrong values (zeroed fields) in a valid program, no diagnostic.

Found by the ASYNC_GENERATORS AG-0b eval kit (2026-12-16): the reference hand-written `Stream` for the
`pages` task destructured an awaited `Page(rows, more)` with `{ rows, more } := page;` and read an empty
list and `false`. The same destructure written as a tuple `(x, y) := (page.a, page.b)` or as two
`:=` bindings from the fields works.

## Reproducer

`issues/repros/2026-12-16-a-record-destructure-after-an-await-in-an-async-body.yo` (seed v0.2.89 and the
v0.2.90 integration tree alike):

```yo
{ println } :: import("std/fmt");
{ yield_now } :: import("std/async/waker");
Pair :: struct(a : i32, b : bool);
run :: (fn(io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => {
    io.await(yield_now(io));
    page := Pair(a : i32(7), b : true);
    { a, b } := page;
    println(`a ${a} b ${b}`);
    a
  })
);
main :: (fn(io : Io) -> unit)({
  io.await(run(io));
});
export(main);
```

```bash
yo compile issues/repros/2026-12-16-a-record-destructure-after-an-await-in-an-async-body.yo --std-path ./std -o tmp/r && tmp/r
```

## Verbatim output

```text
a 0 b false
```

Expected `a 7 b true`. With the `io.await(yield_now(io));` line removed the body is no state machine and the
program prints `a 7 b true`. A move-only `Page(rows : ArrayList(i32), more : bool)` awaited from another
future shows the same (`rows 0 more false`), and the frame's `rows` slot is then dropped as if it held a value.

## Root cause

In the emitted C of the async body the destructure declares fresh locals, and the reads render the frame
slots (`--emit-c`):

```c
int32_t __yo_v_a = __yo_v_page.__yo_v_a; // Destructuring a
bool __yo_v_b = __yo_v_page.__yo_v_b; // Destructuring b
...
yo_id_...(sm->var_a_14374668760829442511 /* a */, ... sm->var_b_14374674258387583566 /* b */ ...)
```

`_emit_destructurings` (`src/codegen/exprs/init-assignment.yo`) is meant to write a name's task slot when it has
one (`_sm_binding_slot(_binding_atom_key(pattern, name), bind_env, ...)`; its comment names the tuple case
`(n, from) := got` after an await in `tests/net/udp.test.yo`). For a brace pattern `{ a, b }` that lookup
returns `.None`, so `get_variable_type_string` declares a C local. Not narrowed further: whether the
key (`_binding_atom_key` walks only `.Atom` and `.FnCall` nodes) or the scope record the slot is looked up in
differs for the record pattern.

## Regression test

The test is a `tests/` case with the reproducer's body (an async body that awaits, then destructures a
record and reads both names). It fails before the fix and is added with it; a failing case is not committed
to the suite while the issue is open.
