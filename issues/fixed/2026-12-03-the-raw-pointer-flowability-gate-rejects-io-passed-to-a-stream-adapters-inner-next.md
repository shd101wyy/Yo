# The raw-pointer flowability gate rejects `io` passed to a stream adapter's inner `next`

**Severity:** S1. Valid programs are rejected, and `std/async/stream.yo`'s
own `StreamTake.next` fails to check once it is instantiated.
`tests/async/combinators.test.yo` fails to compile as a whole (0 of 77 tests
run). The same gate, through both shapes below, also fails
`tests/async-mutex.test.yo`, `tests/async/channel.test.yo`,
`tests/fs/watch.test.yo`, `tests/net/tcp.test.yo` and
`tests/move-only-collections.test.yo` (develop batteries 46925946867 and
46978630185). The last one is not about `Io`: there the closure literal is
`HashMapEntry.and_modify`'s, with the entry as the source.
Seed v0.2.82 and the AFA-2 compiler before #2247 accept both shapes.

**Introduced by:** #2247 (the raw-pointer flowability gate judges the place a
write lands in), develop `58a2d87dd`.

**Fixed by:** `fix/develop-flowability-io`.

## Reproducers

Shape 1, `tmp/fixme.yo`: an `io.async` body (or any closure literal) passing
its own parameter to a `&mut self` method on a field of its `&mut` capture.

```yo
{ println } :: import("std/fmt");
{ Stream } :: import("std/async/stream");

Countdown :: struct(_n : i32);
impl(
  Countdown,
  Stream(
    Item : i32,
    next : (fn(self : &mut Self, io : Io) -> Impl(Future(Option(i32), Io)))(
      io.async({ self : &mut self.* }(io : Io) =>
        cond(
          (self._n <= i32(0)) => Option(i32).None,
          true => {
            v := self._n;
            self._n = (self._n - i32(1));
            Option(i32).Some(v)
          }
        ))
    )
  )
);
main :: (fn(io : Io) -> unit)({
  mut(s) := Countdown(_n : i32(5)).take(usize(2));
  a := io.await(s.next(io), io);
  println(`${a.is_some()}`);
});
export(main);
```

`yo check tmp/fixme.yo` with a develop `58a2d87dd` build:

```text
error: Passing 'io' (type 'Io') to a call that can store it through '(self._inner)': the value carries a raw pointer in its representation, so it must be rooted in storage that outlives '(self._inner)'. The argument is not flowable:
  io
...
note: raised here, inside the standard library
    --> std/async/stream.yo:269:43
    |
269 |           nx := io.await(self._inner.next(io), io);
```

Shape 2: `Mutex.with_lock`'s signature (std/async/mutex.yo:323), called as
`m.with_lock(v => (v.* + i64(1)), io)`. A closure literal is passed at a
`&mut` parameter, next to a raw-pointer-carrying argument.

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

`Io` is not special: an `Allocator` in the same positions fails the same way.

## Root cause

1. **A `&mut` capture was not judged as the place it captured.** The store
   `self._inner.next(io)` goes through the capture `self`.
   `local_borrow_place_of` reads that place as the captured one, rooted at
   the enclosing function's `self` parameter. Relative to the literal's body,
   that parameter is not the body's own, so the destination admitted none of
   the body's parameters, and the body's `io` was not flowable.

   Yet a `&mut` capture is the literal's reference into storage its definer
   lends it, just as a `&mut` parameter is the caller's reference. The gate
   already accepts a parameter stored through a reference parameter, because
   each caller's arguments are judged against that parameter's place.
2. **A temporary at a `&mut` parameter was a destination that admits
   nothing.** The closure literal `v => …` names no place:
   `store_via_mut_reference` and `local_borrow_place_of` both return `.None`.
   `_raw_store_place_options` then fell back to `_raw_store_static()`, which
   rejects every local and parameter. A temporary dies with the call's
   statement, so anything a callee stores in it lands only where its `&mut`
   loans reach.
3. **A closure literal's parameters were not parameters.** A literal binds
   its parameters unflagged, in its marked parameter frame
   (`is_body_parameter`). `_flowable_binding` read only the flag. A literal's
   parameter was therefore never a flowable source, even when stored through
   another of its own `&mut` parameters.
4. **No call of a closure judged its arguments against its captures.**
   Accepting (1) and (3) is sound only if every call of the literal checks its
   arguments against the captured places. The gate returned early for a call
   with fewer than two arguments, never looked at the callee, and never read
   the capture borrows a closure argument's type records.

## Fix

The changes are in `src/evaluator/exprs/assignment.yo`.

- **Closure literal parameters.** `_flowable_binding`
  (`src/types/flowability.yo`) and the gate's reference-parameter case count
  a literal's parameters as body parameters. A literal's `&mut` parameter
  refers to storage of whoever calls it, so it admits the literal's
  parameters and no local: below its frame are the definer's bindings and
  the literal's captures (`_raw_store_caller_storage`).
- **`&mut` capture as destination.** A store through a `&mut` capture-list
  borrow is judged as the binding it captured (`BorrowCaptureOuter.outer`),
  and it admits the literal body's parameters (`_raw_store_reference_options`).
  A capture of a module-level place, or of a place inside a shared cell, stays
  static.
- **Temporary at a `&mut` parameter.** It is no destination of its own
  (`_raw_store_is_temporary`).
- **What every argument's `&mut` loans reach.** For a by-value argument, a
  `&mut` argument and a called closure value alike, the destinations are the
  argument's `&mut` origin roots plus the `&mut` capture borrows its type
  records (`collect_type_borrows`), each judged as its root binding
  (`_raw_store_push_mut_roots`). This covers:
  - a closure handed to a callee that may call it;
  - a closure the call invokes.

  A literal that captures nothing contributes no destination.
- **Call of a closure value.** The `callee` argument is passed by
  `calls/helper.yo` for a closure-trait callee and by `calls/function.yo`.
  - A closure that is a parameter of the caller adds the caller's storage
    (`_raw_store_caller_storage`, shared with the reference-parameter case).
  - The early return now applies to such a call only when it has no argument.

## Tests

- `tests/async/combinators.test.yo` ("Test a consumer generic over Stream", and
  the whole file through its one batch).
- `tests/allocator-parameter.test.yo`:
  - Both shapes pass with `Allocator` and with `Io`.
  - A literal stores one of its parameters through another.
  - The gate still rejects four closure use-after-frees:
    - a local closure called directly;
    - a literal handed to a function that calls it;
    - a closure parameter called with a local's handle;
    - a literal storing a captured local's handle through its `&mut`
      parameter.
- `tests/async-mutex.test.yo`, `tests/async/channel.test.yo`,
  `tests/fs/watch.test.yo`, `tests/net/tcp.test.yo`,
  `tests/move-only-collections.test.yo`.
