# The raw-pointer gate rejects a closure parameter stored through a `&mut` capture, and a closure literal argument

**Severity:** S1 (develop is red: `std/async/stream.yo` and `std/async/mutex.yo` callers fail to type-check, so `tests/async-mutex.test.yo`, `tests/async/channel.test.yo`, `tests/async/combinators.test.yo` and `tests/fs/watch.test.yo` fail on every platform of native battery 46925946867)

**Introduced by:** #2247 (58a2d87dd), which judges every call argument whose
value carries a raw pointer against the places the callee can write
(`require_raw_ptr_arguments_outlive_written_places`,
`src/evaluator/exprs/assignment.yo`).

## Reproducers

Shape 1, `StreamTake.next`'s (std/async/stream.yo:263): an `io.async` block,
or any closure literal, storing its own parameter through a `&mut`
capture-list borrow.

```yo
_Inner :: struct(n : i32);
impl(
  _Inner,
  step : (fn(self : &mut Self, io : Io) -> i32)({
    self.n = (self.n + i32(1));
    self.n
  })
);
_Outer :: struct(inner : _Inner);
impl(_Outer, run : (fn(self : &mut Self, io : Io) -> Impl(Future(i32, Io)))(io.async({ self : &mut self.* }(io : Io) => self.inner.step(io))));
main :: (fn(using(io : Io)) -> unit)({
  mut(o) := _Outer(inner : _Inner(n : i32(3)));
  println(io.await(o.run(io), io));
});
export(main);
```

```text
error: Passing 'io' (type 'Io') to a call that can store it through '(self.inner)': the value carries a raw pointer in its representation, so it must be rooted in storage that outlives '(self.inner)'. The argument is not flowable:
  io
```

Shape 2, `Mutex.with_lock`'s (std/async/mutex.yo:323, called as
`m.with_lock(v => (v.* + i64(1)), io)`): a closure literal at a `&mut`
parameter beside a raw-pointer-carrying argument.

```yo
_Cell :: struct(v : i64);
impl(_Cell, with : (fn(generic(R : Type), self : &mut Self, body : &mut Impl(FnMut(v : &mut i64) -> R), io : Io) -> R)(body(&mut self.v)));
main :: (fn(using(io : Io)) -> unit)({
  mut(c) := _Cell(v : i64(1));
  println(c.with(v => (v.* + i64(1)), io));
});
export(main);
```

```text
error: Passing 'io' (type 'Io') to a call that can store it through 'v => ((v.(*)) + i64(1))': the value carries a raw pointer in its representation, so it must be rooted in storage that outlives 'v => ((v.(*)) + i64(1))'. The argument is not flowable:
  io
```

Both are false positives. Nothing about `Io` is special: an `Allocator` in
the same positions fails the same way.

## Root cause

1. **A `&mut` capture was judged like a borrow of the definer's place.** The
   store `self.inner.step(io)` goes through the capture `self`, whose targets
   root at the enclosing function's `self` parameter. Relative to the
   literal's body that parameter is not the body's own, so
   `allow_parameter_source` was false, and the body's parameter `io` was not
   flowable. But a `&mut` capture is the literal's reference into storage its
   definer lends it, exactly as a `&mut` parameter is a caller's reference.
   The gate already accepts a parameter stored through a reference parameter,
   because each caller's arguments are judged against that parameter's place.
2. **A temporary at a `&mut` parameter was a destination that admits
   nothing.** The closure literal `v => …` names no place:
   `store_via_mut_reference` and `local_borrow_place_of` both return `.None`,
   and `_raw_store_place_options` fell back to `_raw_store_static()`, which
   rejects every local and parameter. A temporary dies with the call's
   statement, so what a callee stores in it lands only where its `&mut` loans
   reach.
3. **No call of a closure judged its arguments against its captures.**
   Accepting (1) is sound only if every call of the literal judges its
   arguments against the captured places. The gate returned early for a call
   with fewer than two arguments, and it never looked at the callee.

## Fix

In `src/evaluator/exprs/assignment.yo`:

- A store through a `&mut` capture-list borrow whose targets are locals or
  parameters admits the body's parameters (`_via_is_local_mut_capture`). A
  capture of a module-level place, or of one inside a shared cell, is
  unchanged.
- A temporary argument at a `&mut` parameter contributes only the places its
  `&mut` loans reach (`origin_of`), as a by-value argument does
  (`_raw_store_is_temporary`, `_raw_store_push_mut_roots`). A literal that
  captures nothing contributes no destination.
- A call of a closure value (the `callee` argument, passed by
  `calls/helper.yo` for a closure-trait callee and by `calls/function.yo`) adds
  what the closure's `&mut` captures reach as destinations. A closure
  parameter of the caller adds the caller's storage
  (`_raw_store_caller_storage`, shared with the reference-parameter case).
  The early return applies to such a call only when it has no argument.

Tests: `tests/allocator-parameter.test.yo` covers both shapes with
`Allocator` and `Io` (positive), and three closure UAFs the gate must still
reject: a local closure called directly, a literal handed to a function that
calls it, and a closure parameter called with a local's handle.
