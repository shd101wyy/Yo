# A `&mut self` method called through an `Arc(Dyn(…))` is accepted in safe code: a data race and a use after free

**Severity:** S1 — safe code writes the payload of an `Arc` that two threads share: lost updates, and a heap use after free.

- Filed: 2027-01-01, by the final reading of the manual for v0.3.0. The manual says that such a call is an error.
- Seen with the compiler of `v0300/docs-sweep` (v0.2.100) and with the release v0.2.96.

## Reproducer: two threads

`issues/repros/2027-01-01-a-mut-self-method-through-an-arc-of-dyn-writes-in-safe-code.yo`:

```yo
{ println } :: import("std/fmt");
{ Thread } :: import("std/thread");
Counter :: trait(bump : (fn(self : &mut Self) -> unit), read : (fn(self : &Self) -> i64));
P :: struct(n : i64);
impl(
  P,
  Counter(
    bump : (
      self -> {
        self.n = (self.n + i64(1));
      }
    ),
    read : (self -> self.n)
  )
);
SharedCounter :: Arc(Dyn(Counter, Send, Sync));
many :: (fn(h : SharedCounter) -> unit)({
  for(i32(0) .. i32(1000000), _i => h.*.bump());
});
main :: (fn() -> unit)({
  (h : SharedCounter) = dyn(Arc.new(P(n : i64(0))));
  a := Thread(unit).spawn({ h : Arc.clone(&h) }(_io : Io) => many(h));
  b := Thread(unit).spawn({ h : Arc.clone(&h) }(_io : Io) => many(h));
  a.join();
  b.join();
  println(`${h.*.read()}`);
});
export(main);
```

It compiles with no `unsafe(...)` and no message. It printed 1222944, where two million increments ran.

## Reproducer: a use after free on one thread

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
Grow :: trait(add : (fn(self : &mut Self) -> unit), read : (fn(self : &Self) -> &[i32]));
P :: struct(xs : ArrayList(i32));
impl(
  P,
  Grow(
    add : (
      self -> {
        for(i32(0) .. i32(1000), i => self.xs.push(i));
      }
    ),
    read : (self -> self.xs.as_slice())
  )
);
main :: (fn() -> unit)({
  mut(l) := ArrayList(i32).new();
  l.push(i32(7));
  (h : Arc(Dyn(Grow, Send, Sync))) = dyn(Arc.new(P(xs : l)));
  other := Arc.clone(&h);
  r := h.*.read();
  other.*.add();
  println(`${r(usize(0))}`);
});
export(main);
```

`yo compile --sanitize address`, and then the program:

```text
==1124656==ERROR: AddressSanitizer: heap-use-after-free on address 0x712c9e7e0010
READ of size 4 at 0x712c9e7e0010 thread T1
```

`r` borrows the list behind `h`, and `other.*.add()` makes the list grow.

## What is refused and what is not

`Sh :: trait(bump : (fn(self : &mut Self) -> unit))`, and `h` a handle:

| Call | `h : Arc(P)` | `h : Arc(Dyn(Sh, Send, Sync))` | `h : Rc(Dyn(Sh))` |
| --- | --- | --- | --- |
| `h.*.bump()` | error | **accepted** | E0919 |
| `w.h.*.bump()`, the handle a field of `w` | error | **accepted** | not tried |
| `f(&mut h.*)` | error | error | not tried |
| `m := &mut h.*` | error (tried with `&mut h.*.x`) | error | not tried |

## Where to look

Not proved, from reading alone. The call of a `self : &mut Self` method on a place in an `Arc` is judged after the
callee is known, by `d3_check_pending` (`src/evaluator/exprs/assignment.yo`), which asks
`function_param_mutation_mask` whether the callee writes the parameter. A callee that is no known function counts as a
write (`d3_check_pending_unresolved_callee`). A member reached through a `Dyn` names the trait's
declaration, which has no body, so the mask may say that it writes nothing. The signature is what decides there: an
implementation may write whatever its `&mut Self` allows. An `Rc` is right because `reject_write_through_rc` reads the
parameter's mode and no mask.

## Test

To be added with the fix, in `tests/`: each **accepted** row above under `comptime_expect_error`, and a `self : &Self`
method through the same handle, which stays accepted.

## The manual

Two pages name this hole, in both languages: `TRAIT_OBJECTS.md` ("Places") and the introduction of
`THREAD_SAFETY.md`. The fix takes both sentences out, and `&mut Self` through an `Arc` is an error again there.
