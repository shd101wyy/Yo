# `unsafe(f(x))` binds a copy where `f(x)` binds the reference, and a function whose tail is a wrap never drops the tail's temporaries

**Severity:** S1 — in a module with `pragma(Pragma.AllowUnsafe)`, a write through `r := unsafe(w.raw())` is lost silently, and a wrapped tail leaks on every call.

`unsafe(e)` lifts the gates on raw operations and is otherwise `e`: the same value, place, reference and temporaries. It was not. All the programs below are wrong on the published v0.2.92 and right with the wrap removed.

## Reproducer

A lost write:

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
W :: struct(n : i32);
impl(W, raw : (fn(self : &mut Self) -> &mut i32)(&mut self.n));
main :: (fn() -> unit)({
  mut(w) := W(n : i32(1));
  mut(r) := unsafe(w.raw());
  r = i32(9);
  println(&w.n);
});
export(main);
```

It compiles and prints `1`: `r` is a copy of `w.n`. Without the wrap, `r` is the reference and the assignment is E0926 (`write r.* = …`).

A leak:

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
{ String } :: import("std/string");
show :: (fn(s : &str) -> unit)(println(&s.len()));
tail_unit :: (fn(n : i32) -> unit)(unsafe(show(`value ${n} of the list`.as_str())));
main :: (fn() -> unit)(tail_unit(i32(3)));
export(main);
```

LeakSanitizer: `24 byte(s) leaked in 1 allocation(s)`, once per call.

Valid programs refused, with `raw : (fn(self : &mut Self) -> &mut i32)`:

| program | v0.2.92 |
| --- | --- |
| `r := unsafe(w.raw()); r.* = i32(9);` | E0621: `r` has type `i32`, a value |
| `(fn(w : &mut W) -> &mut i32)({ return(unsafe(w.raw())); })` | E0605: expected `*(i32)`, got `i32` |
| `(fn(w : &mut W) -> Option(&mut i32))(.Some(unsafe(w.raw())))` | the C compiler refuses the generated C |

A wrapped assignment target (`unsafe(p.*) = v`), `try(unsafe(e))` and an owned `match` scrutinee already behaved as the bare forms.

## Root cause

`evaluate_unsafe` gave the wrap its operand's `ExprInfo` and returned the wrap node. What an expression is, however, is also read off its node: `projection_call_mode_of` and codegen's `call_projection_mode` decide from a call's callee whether it returns a reference, and saw a call of `unsafe`. The drops of a function's tail are recorded under the tail node's id, here the wrap's, while codegen emits the wrap by emitting its operand, whose own info did not have them.

## Fix

One rule instead of a look-through at each reader. `evaluate_unsafe` returns the evaluated operand and records it as what the wrap names (`note_transparent_node`, src/expr.yo), so the evaluator and codegen read the operand's node. What is stored under the wrap's id is stored under the operand's too (`expr_info_table_set`), and codegen reads a wrap's info from its operand (`get_expr_info`). The written tree keeps the wrap, which `yo unsafe-report` and `yo fmt` read.

## Regression tests

`tests/unsafe-operand.test.yo`: each row holds with the wrap taken away. The leak rows are judged by the test run's leak check on Linux.
