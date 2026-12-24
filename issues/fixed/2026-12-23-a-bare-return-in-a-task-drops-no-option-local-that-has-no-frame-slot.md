# A bare `return` in a task does not drop an `Option` local that has no frame slot

**Severity:** S2 — the value leaks and its `Drop` never runs. No diagnostic.

**Status:** fixed (v0.2.94). **Found:** 2026-12-23 by the `ir-decisions` lane, reading `src/codegen/exprs/atom.yo` at
`177afb9393`; run on `coord-logs/v93/s1/k2-b`.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ yield_now } :: import("std/async/waker");
D :: struct(n : i32);
impl(D, Drop(drop : (fn(self : &mut Self) -> unit)(println(`drop D ${self.n}`))));
positive :: (fn(n : i32) -> bool)(n > i32(0));
b :: (fn(k : i32, io : Io) -> Impl(Future(unit)))(
  io.async((e : Io) => {
    e.await(yield_now(e));
    (d : Option(D)) = .Some(D(n : i32(2)));
    if(positive(k), {
      return;
    });
    println(`not here ${d.is_some()}`);
  })
);
main :: (fn(io : Io) -> unit)({
  io.await(b(i32(1), io));
  println("end");
});
export(main);
```

Expected `drop D 2` and then `end`. The `drop D 2` line is missing. With `return();` in place of `return;` the line
is printed. (The program above was run as `ir-decisions-probes/p22.yo`; the `return();` form as case `b2` of `p21.yo`,
under ASan.)

## Emitted C

At `return;` no statement names the local `__yo_v_d`. At `return();` there is
`__yo_venum_drop_<type>((void*)&(__yo_v_d));`.

## Cause

`src/codegen/exprs/atom.yo`, the bare `return` in a state machine. Both loops over the drops (:801 for the
`return`'s own list, :838 for the pending list) render the drop and print the returned text only when
`pc.contains("sm->")`, a test meant to say "the target lives in the frame". `d` is not live across an await, so it
is a C local and its drop's text is `__yo_venum_drop_…(…&(__yo_v_d))`. The text is thrown away.

A `Box(Dyn(T))`, a tuple, a struct, an `Rc` and a `Box` local are dropped right in the same place (`b1` and `b3` of
p20; p16 and p17): their drop generator writes its statement to the emitter itself and returns an empty string, so
the test does not see it. So which types leak depends on how each drop generator returns its text. Other types whose
generator returns text were not enumerated.

`return.yo`, which emits `return()`, has no such test.

## Fix

A bare `return` is the unit return: `src/codegen/exprs/generation.yo` sends it to `generate_return`, which emits every
drop, and the second copy of that lowering in `src/codegen/exprs/atom.yo` is deleted. Test:
`tests/async/bare-return-drops.test.yo`.
