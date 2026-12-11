# A blanket impl over `&T` called at `T := str` is specialized with `self` one reference short, and its C does not compile

**Severity:** S1 — valid program, invalid C: `yo check` accepts it and `yo compile` stops in the C compiler; `tests/impl-ref.test.yo` is red on develop.

Found 2026-12-11 by the v0.2.88 lane `rf1a` re-gating on develop `db07e2db7`. Develop's own battery at
`db07e2db7` (run 48692875904, "test suite (ubuntu-latest) shard 3/4" and the hollow sweep) fails
`tests/impl-ref.test.yo` with the same C error. A stage-1 build of develop `7d20cdb7c` compiles the
reproducer and prints `104`. A build of `db07e2db7` does not. The window is #2412 (`&p` on a place of
reference type lends the place, a `&&T`), #2413 and #2414. #2412 is the likely cause.

## Reproducer

`tmp/fixme.yo`:

```yo
{ println } :: import("std/fmt");
_PoA :: trait(po_a : (fn(self : &Self) -> usize));
impl(str, _PoA(po_a : (fn(self : &Self) -> usize)(self.len())));
impl(generic(T : Type), where(T <: _PoA), &T, _PoA(po_a : (fn(self : &Self) -> usize)(T.po_a(self.*) + usize(100))));
main :: (fn() -> unit)({
  v := "read";
  n := (&str).po_a(&v);
  println(`${n}`);
});
export(main);
```

`yo compile tmp/fixme.yo` with a develop `db07e2db7` stage-1 build:

```text
t.c:2458:87: error: indirection requires pointer operand ('__yo_str' invalid)
 2458 |   size_t _file____home_temp_101999440262249763011 = yo_id_7342653041497721682000000(((*__yo_v_self)));
      |                                                                                       ^~~~~~~~~~~~
yo: error: compile: C compiler failed (exit 1) on t.c
```

Expected: it compiles and prints `104`, as a `7d20cdb7c` build does.

## Root cause (partial)

The blanket's method at `T := str` is emitted as
`yo_id_…_rtparam0__str_ret_usize(__yo_str __yo_v_self)`. Its `self : &Self` at `Self := &str` is
`&&str`, a pointer to a `__yo_str`, but the specialization takes `__yo_str` (`&str`). The body is
lowered for `&&str`, so `self.*` emits `(*__yo_v_self)` on a by-value fat pair. The argument `&v`, with
`v : &str`, is `&&str` after #2412. The specialization's parameter type is probably read from the
argument's referent, or keyed on it, one level short.

## Test

`tests/impl-ref.test.yo`, "(vii-d) a str binding: str's own method; the blanket by its qualified
name" (`(&str).po_a(&v) == usize(104)`). It fails on develop `db07e2db7` and passes on `7d20cdb7c`.
